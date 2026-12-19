import 'dart:async';
import 'dart:io';
import 'dart:convert';
import 'package:serverpod/serverpod.dart';
import 'generated/protocol.dart';
import 'recovery.dart';
import 'workflow.dart';
import 'adviser.dart';
import 'lifecycle.dart';

int _now() => DateTime.now().millisecondsSinceEpoch;

class RecoveryEndpoint extends Endpoint {
  @override
  bool get requireLogin => true;

  /// Each organizer owns a workspace. Claimed seats grant event-only membership.
  Future<String> overview(Session session) async {
    final user = session.authenticated!.userIdentifier;
    final rows = await session.db.unsafeQuery(
      '''SELECT id, owner, data FROM recovery_event
         WHERE owner = @actor OR EXISTS (
           SELECT 1 FROM jsonb_array_elements(CAST(data AS jsonb)->'people') member
           WHERE member->>'user' = @actor
         ) ORDER BY id DESC''',
      parameters: QueryParameters.named({'actor': user}),
    );
    final events = <Data>[];
    for (final row in rows) {
      final r = Recovery(jsonDecode(row[2] as String));
      final owner = row[1] == user;
      if (!owner && !r.people.any((p) => p['user'] == user)) continue;
      final tasks = [
        for (final (i, p) in r.people.indexed)
          if (owner || r.assigned(i, user)) taskOf(p),
      ];
      events.add({
        'id': row[0],
        'owner': owner,
        'name': r.state['name'],
        'start': r.state['start'],
        'phase': owner ? r.phase : null,
        'tasks': tasks.length,
        'completed': tasks.where((t) => t['status'] == 'completed').length,
        if (owner)
          'open': r.incidents.where((i) => i['outcome'] == 'review').length,
      });
    }
    return jsonEncode(events);
  }

  Future<int> create(
    Session session,
    String name,
    List<String> names,
    DateTime start,
  ) async {
    if (!start.isAfter(DateTime.now())) {
      throw ArgumentError('Choose a future start');
    }
    final plan = Recovery.setup(name, names, start.millisecondsSinceEpoch);
    final row = await RecoveryEvent.db.insertRow(
      session,
      RecoveryEvent(
        owner: session.authenticated!.userIdentifier,
        data: jsonEncode(plan.state),
      ),
    );
    return row.id!;
  }

  Future<String> update(
    Session session,
    int eventId,
    String action,
    int version,
    int value,
    String detail,
  ) => _update(
    session,
    eventId,
    action,
    version,
    value,
    detail,
    user: session.authenticated!.userIdentifier,
  );
}

/// A notification-specific bearer capability permits only one assignment.
class AcknowledgmentEndpoint extends Endpoint {
  Future<String> respond(
    Session session,
    int eventId,
    int version,
    int index,
    String token,
    String action,
  ) async {
    if ((!['accept', 'reject', 'failed'].contains(action) &&
            !action.startsWith('report:')) ||
        action.length > 1007 ||
        token.length != 24) {
      return 'invalid';
    }
    return _update(
      session,
      eventId,
      action,
      version,
      index,
      token,
      callback: true,
    );
  }
}

Future<String> _update(
  Session session,
  int id,
  String action,
  int version,
  int value,
  String detail, {
  String? user,
  bool callback = false,
}) async {
  final out = <Data>[];
  final operations = <Data>[];
  final apiKey = session.passwords['geminiApiKey'];
  final aiEnabled = apiKey?.trim().isNotEmpty == true;
  Data? suggestion;
  if (action == 'prioritize') {
    final snapshot = await RecoveryEvent.db.findById(session, id);
    if (snapshot == null || snapshot.owner != user) return 'denied';
    final old = Recovery(jsonDecode(snapshot.data));
    if (old.version != version || old.state['performance']?['at'] != value) {
      return 'stale';
    }
    suggestion = await interpret(
      reviewEvidence(old.state['performance']),
      apiKey: apiKey,
      review: true,
    );
    if (suggestion == null) return 'unavailable';
  }
  if (action == 'advise') {
    final snapshot = await RecoveryEvent.db.findById(session, id);
    if (snapshot == null || snapshot.owner != user) return 'denied';
    final old = Recovery(jsonDecode(snapshot.data));
    if (value < 1 ||
        value > old.incidents.length ||
        old.version != version ||
        old.incidents[value - 1]['outcome'] != 'review') {
      return 'stale';
    }
    if (!aiEnabled) return 'unavailable';
    suggestion = await interpret(
      evidence(old, old.incidents[value - 1], _now()),
      apiKey: apiKey,
    );
    if (suggestion == null) return 'unavailable';
  }
  final result = await session.db.transaction((tx) async {
    final row = await RecoveryEvent.db.findById(
      session,
      id,
      transaction: tx,
      lockMode: LockMode.forUpdate,
    );
    if (row == null) return 'missing';
    final plan = Recovery(jsonDecode(row.data));
    final owner = user == row.owner;
    final people = plan.people;
    final now = _now();
    final person = value >= 0 && value < people.length ? people[value] : null;
    final internal = user == null && !callback;
    String refuse(String code) {
      final kind = switch (code) {
        'stale' => 'stale_response',
        'denied' => 'unauthorized_stakeholder',
        'duplicate' => 'duplicate_conflict',
        _ => 'invalid_request',
      };
      session.log('Recovery event $id revision $version: $kind');
      out.add({'eventId': id, 'version': version, 'kind': kind});
      return code;
    }

    if (callback) {
      if (person == null ||
          person['token'] != detail ||
          plan.version != version) {
        return refuse('stale');
      }
    } else if (action == 'join') {
      final seat = people.where((p) => p['invite'] == detail).firstOrNull;
      if (seat == null || seat['user'] != null && seat['user'] != user) {
        return refuse('invalid');
      }
      seat['user'] = user;
    } else if (!internal && !owner && !people.any((p) => p['user'] == user)) {
      return refuse('denied');
    }
    plan.expire(now);
    final command = callback && action.startsWith('report:')
        ? 'report'
        : action;
    var status = 'ok';
    int? requestedStart;
    switch (command) {
      case 'read':
      case 'join':
        break;
      case 'observe':
      case 'startTask':
      case 'finishTask':
      case 'blockTask':
      case 'delayTask':
        if (plan.version != version) return refuse('stale');
        final input = objectInput(detail);
        if (person == null || input == null) return refuse('invalid');
        status = plan.execute(value, command, input, user!, now);
      case 'ackOfficial':
        if (person == null || person['user'] != user) return refuse('denied');
        if (plan.version != version ||
            !['scheduled', 'committed'].contains(plan.phase) ||
            person['live'].toString() != detail ||
            person['disrupted']) {
          return refuse('stale');
        }
        if (person['status'] != 'accepted') {
          person['status'] = 'accepted';
          plan.record(
            'official_acknowledged',
            now,
            person: person,
            detail: user,
          );
        }
      case 'accept':
      case 'reject':
      case 'report':
      case 'failed':
        if (person == null ||
            !callback && (person['user'] != user || command == 'failed')) {
          return refuse('denied');
        }
        if (command == 'report') {
          status = plan.report(
            person,
            version,
            callback ? action.substring(7) : detail,
            now,
            user ?? 'notification seat $value',
            external: callback,
          );
        } else if (command == 'reject') {
          status = version == plan.version ? 'invalid' : 'stale';
        } else if (!plan.respond(person, version, command, now)) {
          status = 'stale';
        }
      case 'escalate':
      case 'approveConflict':
      case 'denyConflict':
        if (!owner && !(command == 'escalate' && plan.coordinator(user!))) {
          return refuse('denied');
        }
        status = plan.decide(value, version, command, detail, user!, now);
      default:
        if (!owner) return refuse('denied');
        if (version != plan.version) return refuse('stale');
        switch (command) {
          case 'incidentPolicy':
            status = plan.setIncidentPolicy(objectInput(detail), user!, now);
          case 'verifySeverity':
          case 'emergency':
            status = plan.triage(value, command, detail, user!, now);
          case 'appendActivity':
            status = plan.appendActivity(detail, value, user!, now);
          case 'confirmCause':
            if (value < 1 ||
                value > plan.incidents.length ||
                detail.trim().isEmpty ||
                detail.length > 200) {
              return refuse('invalid');
            }
            final incident = plan.incidents[value - 1];
            if (incident['cause'] != null) return refuse('duplicate');
            incident['cause'] = detail.trim();
            incident['confirmedAt'] = now;
            plan.record(
              'cause_confirmed',
              now,
              person: people[incident['index']],
              detail: user,
            );
          case 'advise':
            if (value < 1 || value > plan.incidents.length) {
              return refuse('invalid');
            }
            final issue = plan.incidents[value - 1];
            if (issue['outcome'] != 'review' ||
                validateAdvice(suggestion, evidence(plan, issue, now)) ==
                    null) {
              return refuse('stale');
            }
            issue['advice'] = suggestion;
            plan.record(
              'ai_candidate',
              now,
              person: people[issue['index']],
              detail: user,
            );
          case 'clientPreference':
            if (detail.isNotEmpty &&
                (!RegExp(
                      r'^[^\s@,;<>]+@[^\s@,;<>]+\.[^\s@,;<>]+$',
                    ).hasMatch(detail) ||
                    detail.length > 200)) {
              return refuse('invalid');
            }
            plan.state['clientEmail'] = detail.isEmpty ? null : detail;
            plan.record('communication_preference', now, detail: user);
          case 'prioritize':
            if (plan.state['performance']?['at'] != value) {
              return refuse('stale');
            }
            plan.state['performance']['editorial'] = {
              ...suggestion!,
              'version': version,
            };
            plan.record('report_prioritized', now, detail: user);
          case 'email':
            if (!operationsEnabled) return 'unavailable';
            final preview = objectInput(detail);
            if (plan.phase != 'committed' ||
                plan.state['clientEmail'] == null ||
                preview?['recipient'] != plan.state['clientEmail'] ||
                preview?['text'] != clientCopy(plan)) {
              return refuse('invalid');
            }
            final mail = plan.state['communications'] as List;
            if (mail.any((m) => m['version'] == version)) {
              return refuse('duplicate');
            }
            mail.add({'version': version, 'status': 'pending', 'at': now});
            plan.record('email_approved', now, detail: user);
          case 'configureTask':
            final input = objectInput(detail);
            if (person == null || input == null) return refuse('invalid');
            status = plan.configure(value, input, user!, now);
          case 'resumeTask':
          case 'recoverTask':
          case 'useCandidate':
            if (command == 'useCandidate') {
              if (value < 1 || value > plan.incidents.length) {
                return refuse('invalid');
              }
              final issue = plan.incidents[value - 1];
              if (issue['version'] != version ||
                  issue['outcome'] != 'review' ||
                  validateAdvice(issue['advice'], evidence(plan, issue, now)) ==
                      null ||
                  issue['advice']['candidate'] < 0) {
                return refuse('stale');
              }
              requestedStart = issue['advice']['candidate'];
            }
            status = plan.resolveIncident(value, command, detail, user!, now);
          case 'alternative':
            status = plan.propose(
              value,
              int.tryParse(detail) ?? -1,
              user!,
              now,
            );
          case 'performance':
            plan.state['performance'] = plan.summarize(now);
            plan.record('report_generated', now, detail: user);
          case 'role':
            if (person == null || !roles.contains(detail)) {
              return refuse('invalid');
            }
            person['role'] = detail;
            plan.record(
              'role_assigned',
              now,
              person: person,
              detail: '$user · $detail',
            );
          case 'policy':
            if (value != 0 && value != 1) return refuse('invalid');
            plan.state['expertPolicy'] = value == 1;
            plan.record('expert_policy', now, detail: '$user · ${value == 1}');
          case 'disrupt':
            if (plan.phase != 'scheduled' ||
                value < 1 ||
                value > people.length ||
                people
                    .take(value)
                    .any((p) => taskOf(p)['status'] == 'completed')) {
              return refuse('invalid');
            }
            plan.disrupt(value, now);
          case 'approve':
            if (plan.phase != 'draft' || value < 1 || value > 60) {
              return refuse('invalid');
            }
            plan.approve(value, now, user!);
          case 'commit':
          case 'override':
            final override = command == 'override';
            if (plan.view(user!, true, now)[override
                        ? 'canOverride'
                        : 'ready'] !=
                    true ||
                override && (detail.trim().isEmpty || detail.length > 250)) {
              return refuse('invalid');
            }
            plan.commit(now, reason: override ? detail : null, actor: user);
          default:
            return refuse('invalid');
        }
    }
    if (status != 'ok') refuse(status);
    if (plan.phase == 'replanning') {
      final constraint = plan.events.lastWhere(
        (e) => e['kind'] == 'authorized_constraint',
      );
      final decision = await dispatch({
        'eventId': id,
        'version': version,
        'kind': 'authorized_constraint',
        'index': constraint['index'],
      });
      final directed = decision == 'replan';
      plan.state['engine'] = directed ? 'n8n' : 'Built-in';
      if (!directed && Platform.environment.containsKey('EVENTOS_N8N_URL')) {
        plan.record(
          'workflow_fallback',
          _now(),
          detail: 'No matching decision. Using local recovery.',
        );
      }
      plan.record('replanning_required', _now());
      plan.includeDependents();
      final at = _now();
      final selected = requestedStart == null
          ? null
          : plan.alternative(constraint['index'], requestedStart, at);
      if (requestedStart != null) {
        if (selected == null) return refuse('stale');
        plan.record('candidate_selected', at, detail: user);
      }
      plan.plan(
        at,
        repair: directed ? constraint['index'] : null,
        selected: selected,
      );
    }
    if (status == 'ok') plan.refreshPriorities(now);
    final encoded = jsonEncode(plan.state);
    if (encoded != row.data) {
      row.data = encoded;
      row.expires = plan.nextExpiry != null
          ? DateTime.fromMillisecondsSinceEpoch(
              plan.nextExpiry!,
              isUtc: true,
            )
          : null;
      await RecoveryEvent.db.updateRow(session, row, transaction: tx);
    }
    for (final e in plan.events) {
      if (e['kind'] == 'authorized_constraint' ||
          e['kind'] == 'stale_response') {
        continue;
      }
      final operational = operationEvent(plan, id, e);
      if (operational != null && operationsEnabled) operations.add(operational);
      final p = e['kind'] == 'notify' ? people[e['index']] : null;
      final report = plan.reports
          .where(
            (r) => r['index'] == e['index'] && r['revision'] == e['version'],
          )
          .lastOrNull;
      out.add({
        'eventId': id,
        'version': e['version'],
        'kind': e['kind'],
        'index': e['index'],
        if (report != null) 'reportId': report['id'],
        if (p != null) ...{
          'token': p['token'],
          'name': p['name'],
          'slot': p['offer'],
          'horizon': plan.horizon,
          'start': plan.state['start'] + p['offer'] * 900000,
          'deadline': plan.state['deadline'],
        },
      });
    }
    if (callback || internal || status != 'ok') return status;
    return jsonEncode({
      ...plan.view(user!, owner, now),
      if (owner) ...{
        'aiEnabled': aiEnabled,
        'operationsEnabled': operationsEnabled,
        'clientCopy': plan.phase == 'committed' ? clientCopy(plan) : null,
      },
    });
  });
  for (final event in operations) {
    final outcome = await orchestrate(event);
    await session.db.transaction((tx) async {
      final row = await RecoveryEvent.db.findById(
        session,
        id,
        transaction: tx,
        lockMode: LockMode.forUpdate,
      );
      if (row == null) return;
      final current = Recovery(jsonDecode(row.data));
      if (event['kind'] == 'email_approved') {
        final mail = (current.state['communications'] as List).firstWhere(
          (m) => m['version'] == event['version'],
        );
        mail['status'] = outcome;
      } else if (current.version != event['version']) {
        return;
      }
      if (outcome == 'release_ready') {
        for (final j in event['ready']) {
          if (current.prerequisites(j) &&
              taskOf(current.people[j])['status'] == 'ready') {
            taskOf(current.people[j])['notice'] =
                'Prerequisites completed. Ready to start.';
          }
        }
      }
      if (event['kind'] == 'report_generated' &&
          current.state['performance']?['at'] == event['at']) {
        current.state['performance']['review'] = outcome;
      }
      current.record(
        outcome == 'failed' ? 'manual_escalation' : 'workflow_result',
        _now(),
        detail: '${event["kind"]} · $outcome',
      );
      row.data = jsonEncode(current.state);
      await RecoveryEvent.db.updateRow(session, row, transaction: tx);
    });
  }
  await Future.wait(
    out.map((event) async {
      if (event['kind'] != 'notify') {
        unawaited(dispatch(event));
        return;
      }
      if (!Platform.environment.containsKey('EVENTOS_N8N_URL')) return;
      final result = await dispatch(event);
      if (result != 'queued') {
        await _update(
          session,
          id,
          'failed',
          event['version'],
          event['index'],
          event['token'],
          callback: true,
        );
      }
    }),
  );
  return result;
}

void startExpirySweep(Serverpod pod) {
  var running = false;
  Timer.periodic(const Duration(seconds: 10), (_) async {
    if (running) return;
    running = true;
    try {
      final session = await pod.createSession();
      try {
        final due = await RecoveryEvent.db.find(
          session,
          where: (t) => t.expires <= DateTime.now().toUtc(),
          limit: 100,
        );
        for (final row in due) {
          await _update(session, row.id!, 'read', 0, 0, '');
        }
      } finally {
        await session.close();
      }
    } catch (e) {
      stderr.writeln('Reservation expiry check failed: $e');
    } finally {
      running = false;
    }
  });
}
