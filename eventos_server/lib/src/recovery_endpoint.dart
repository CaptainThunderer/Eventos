import 'dart:async';
import 'dart:math';
import 'dart:io';
import 'dart:convert';
import 'package:serverpod/serverpod.dart';
import 'generated/protocol.dart';
import 'limits.dart';
import 'recovery.dart';
import 'workflow.dart';
import 'adviser.dart';
import 'lifecycle.dart';

int _now() => DateTime.now().millisecondsSinceEpoch;

// A transaction-level lock serializes only potential collisions. The unique
// database index remains authoritative across processes.
Future<String> _freshCode(Session session, Transaction tx) async {
  const alphabet = '23456789ABCDEFGHJKLMNPQRSTUVWXYZ';
  final random = Random.secure();
  for (var i = 0; i < 5; i++) {
    final candidate =
        'EV-${List.generate(
          16,
          (_) => alphabet[random.nextInt(alphabet.length)],
        ).join()}';
    await session.db.unsafeQuery(
      'SELECT pg_advisory_xact_lock(hashtext(@code))',
      parameters: QueryParameters.named({'code': candidate}),
      transaction: tx,
    );
    if (await RecoveryEvent.db.findFirstRow(
          session,
          where: (t) => t.joinCode.equals(candidate),
          transaction: tx,
        ) ==
        null) {
      return candidate;
    }
  }
  throw StateError('No available code');
}

/// The same display name in another owner's workspace is a distinct organization.
Future<Organization> _organization(
  Session session,
  Transaction tx,
  String input,
) async {
  final owner = session.authenticated!.userIdentifier;
  final display = input.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (display.isEmpty ||
      display.length > 80 ||
      normalized(display) == 'all organizations') {
    throw ArgumentError('Choose another organization name');
  }
  final key = normalized(display);
  await session.db.unsafeQuery(
    """
    INSERT INTO event_organization (owner,name,canonical)
    VALUES (@actor,@display,@key) ON CONFLICT (owner,canonical) DO NOTHING
  """,
    parameters: QueryParameters.named({
      'actor': owner,
      'display': display,
      'key': key,
    }),
    transaction: tx,
  );
  return (await Organization.db.findFirstRow(
    session,
    transaction: tx,
    where: (o) => o.owner.equals(owner) & o.canonical.equals(key),
  ))!;
}

class RecoveryEndpoint extends Endpoint {
  @override
  bool get requireLogin => true;

  Future<List<String>> organizations(Session session) async {
    final owner = session.authenticated!.userIdentifier;
    final rows = await Organization.db.find(
      session,
      where: (o) => o.owner.equals(owner),
      orderBy: (o) => o.canonical,
    );
    return rows.map((o) => o.name).toList();
  }

  Future<String> createOrganization(Session session, String name) => session.db
      .transaction((tx) async => (await _organization(session, tx, name)).name);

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
      final flex = r.state['activities'] != null;
      final board = Timeline(r, _now());
      final tasks = flex
          ? [
              for (final j in board.jobs)
                if (j['status'] != 'cancelled' &&
                    (owner ||
                        (j['staff'] as List).any(
                          (i) => r.people[i]['user'] == user,
                        )))
                  j,
            ]
          : [
              for (final (i, p) in r.people.indexed)
                if (owner || r.assigned(i, user)) taskOf(p),
            ];
      events.add({
        'id': row[0],
        'owner': owner,
        'name': r.state['name'],
        'start': r.state['start'],
        'status': r.status,
        'end':
            r.state['finishedAt'] ??
            (flex
                ? board.jobs.map(board.end).fold<int>(r.state['start'], max)
                : r.people
                      .map(
                        (p) =>
                            r.startAt(p['live']) +
                            (taskOf(p)['minutes'] as int) * 60000,
                      )
                      .reduce(max)),
        if (owner) ...{
          'organization': r.state['organization'] ?? 'Personal',
          'staff': [
            for (final p in r.people)
              if (p['inactive'] != true)
                {
                  'name': p['name'],
                  'role': p['label'] ?? p['role'],
                  'claimed': p['user'] != null,
                },
          ],
          'incidentCount': flex ? board.issues.length : r.incidents.length,
          'requests': r.applicants.length,
          'reviews': r.pending.length,
          'outcome': r.state['official'],
          'reported': r.state['performance'] != null,
        },
        'phase': owner ? r.phase : null,
        'tasks': tasks.length,
        'completed': tasks.where((t) => t['status'] == 'completed').length,
        if (owner)
          'open': flex
              ? board.issues
                    .where(
                      (w) =>
                          !w['approved'] ||
                          w['until'] == null ||
                          w['until'] > _now(),
                    )
                    .length
              : r.incidents.where((i) => i['outcome'] == 'review').length,
      });
    }
    return jsonEncode(events);
  }

  Future<int> create(
    Session session,
    String name,
    List<String> names,
    DateTime start,
  ) => host(
    session,
    'Personal',
    name,
    names,
    List.filled(names.length, 'Participant'),
    start,
  );

  Future<int> host(
    Session session,
    String organization,
    String name,
    List<String> names,
    List<String> assignments,
    DateTime start,
  ) async {
    final org = organization.trim().replaceAll(RegExp(r'\s+'), ' ');
    final flexible =
        assignments.isNotEmpty &&
        assignments.every(
          (a) =>
              a.startsWith('label:') &&
              a.substring(6).trim().isNotEmpty &&
              a.length <= 46,
        );
    if (!start.isAfter(DateTime.now()) ||
        org.isEmpty ||
        org.length > 80 ||
        names.length != assignments.length ||
        !flexible && !assignments.every(roles.contains)) {
      throw ArgumentError('Check event details');
    }
    final plan = Recovery.setup(
      name.trim(),
      names.map((n) => n.trim()).toList(),
      start.millisecondsSinceEpoch,
      flexible: flexible,
    );
    for (final (i, p) in plan.people.indexed) {
      if (flexible) {
        p['label'] = assignments[i].substring(6);
      } else {
        p['role'] = assignments[i];
      }
    }
    final owner = session.authenticated!.userIdentifier;
    return session.db.transaction((tx) async {
      final workspace = await _organization(session, tx, org);
      plan.state['organization'] = workspace.name;
      plan.state['organizationId'] = workspace.id;
      final code = await _freshCode(session, tx);
      final row = await RecoveryEvent.db.insertRow(
        session,
        RecoveryEvent(
          owner: owner,
          joinCode: code,
          data: jsonEncode(plan.state),
        ),
        transaction: tx,
      );
      return row.id!;
    });
  }

  Future<String> requestSeat(Session session, String code) async {
    final user = session.authenticated!.userIdentifier;
    if (!await permit(session, 'code/$user', 10)) return 'limited';
    final key = code.trim().toUpperCase();
    if (key.length != 19) return 'invalid';
    return session.db.transaction((tx) async {
      final row = await RecoveryEvent.db.findFirstRow(
        session,
        where: (t) => t.joinCode.equals(key),
        transaction: tx,
        lockMode: LockMode.forUpdate,
      );
      if (row == null || row.joinCode != key) return 'invalid';
      final plan = Recovery(jsonDecode(row.data));
      if (plan.finished) return 'invalid';
      if (row.owner == user || plan.people.any((p) => p['user'] == user)) {
        return 'member';
      }
      if (plan.applicants.any((a) => a['account'] == user)) return 'pending';
      if (plan.applicants.length >= 30) return 'full';
      final handle = await Handle.db.findFirstRow(
        session,
        where: (t) => t.account.equals(user),
        transaction: tx,
      );
      plan.applicants.add({
        'account': user,
        'name': handle == null
            ? user
            : '${handle.fullName} (@${handle.username})',
      });
      plan.record('membership_requested', _now(), detail: user);
      row.data = jsonEncode(plan.state);
      await RecoveryEvent.db.updateRow(session, row, transaction: tx);
      return 'pending';
    });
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
  Data? planNotice;
  final out = <Data>[];
  final operations = <Data>[];
  final hooks = WorkflowHooks.fromPasswords((name) => session.passwords[name]);
  final operationsEnabled = hooks.operationsEnabled;
  final apiKey =
      session.passwords['geminiApiKey'] ??
      session.passwords['GEMINIAPIKEY'] ??
      Platform.environment['SERVERPOD_PASSWORD_geminiApiKey'];
  final aiState = geminiStatus(apiKey);
  final aiEnabled = ['Verified', 'Unverified'].contains(aiState);
  Data? suggestion;
  if (action == 'join' &&
      user != null &&
      !await permit(session, 'invite/$id/$user', 10)) {
    return 'limited';
  }
  if (action == 'intelligence') {
    if (user == null) return 'denied';
    final snapshot = await RecoveryEvent.db.findFirstRow(
      session,
      where: (e) => e.id.equals(id) & e.owner.equals(user),
    );
    if (snapshot == null) return 'denied';
    final old = Recovery(jsonDecode(snapshot.data));
    final b = Timeline(old, _now());
    if (old.version != version ||
        old.state['activities'] == null ||
        value < 0 ||
        value >= b.issues.length) {
      return 'stale';
    }
    if (!await permit(session, 'insight/$user', 10)) return 'limited';
    final facts = intelligenceFacts(b, value);
    final started = _now(), trace = ticket();
    final watch = Stopwatch()..start();
    var reason = geminiStatus(apiKey);
    final answer = await interpret(
      facts,
      apiKey: apiKey,
      failure: (v) => reason = v,
    );
    final outcome = answer != null ? 'Validated' : 'Fallback · $reason';
    suggestion = {
      'provider': 'Google Gemini',
      'model': geminiModel,
      'id': trace,
      'at': started,
      'latencyMs': watch.elapsedMilliseconds,
      'report': value,
      'summary':
          '${facts["completed"]}/${facts["total"]} completed · affected ${facts["affected"]} · eligible ${facts["eligible"]}',
      'validation': outcome,
      'result': answer,
    };
    session.log(
      'Gemini $geminiModel trace $trace event $id ${watch.elapsedMilliseconds} ms $outcome',
    );
  }
  if (action == 'prioritize') {
    final snapshot = await RecoveryEvent.db.findFirstRow(
      session,
      where: (r) => r.id.equals(id) & r.owner.equals(user!),
    );
    if (snapshot == null || snapshot.owner != user) return 'denied';
    final old = Recovery(jsonDecode(snapshot.data));
    if (old.finished) return 'denied';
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
    final snapshot = await RecoveryEvent.db.findFirstRow(
      session,
      where: (r) => r.id.equals(id) & r.owner.equals(user!),
    );
    if (snapshot == null || snapshot.owner != user) return 'denied';
    final old = Recovery(jsonDecode(snapshot.data));
    if (old.finished) return 'denied';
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
    // Scope the database read before fetching any event payload. Recheck the
    // exact seat, revision and permissions below under this same row lock.
    if (user != null || callback) {
      final capability = callback
          ? 'token'
          : action == 'join'
          ? 'invite'
          : 'user';
      final proof = callback || action == 'join' ? detail : user!;
      final allowed = await session.db.unsafeQuery(
        """
        SELECT id FROM recovery_event WHERE id=@id AND (
          owner=@actor OR EXISTS (
            SELECT 1 FROM jsonb_array_elements(CAST(data AS jsonb)->'people') seat
            WHERE seat->>CAST(@field AS text)=@proof
          )
        ) FOR UPDATE
      """,
        transaction: tx,
        parameters: QueryParameters.named({
          'id': id,
          'actor': user ?? '',
          'field': capability,
          'proof': proof,
        }),
      );
      if (allowed.isEmpty) {
        return callback
            ? 'stale'
            : action == 'join'
            ? 'invalid'
            : 'denied';
      }
    }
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

    if (plan.finished && action != 'read' && action != 'intelligence') {
      return refuse('denied');
    }
    if (callback) {
      if (person == null ||
          person['token'] != detail ||
          plan.version != version) {
        return refuse('stale');
      }
    } else if (action == 'join') {
      if (detail.length != 24) return refuse('invalid');
      final seat = people
          .where((p) => p['inactive'] != true && p['invite'] == detail)
          .firstOrNull;
      if (seat == null || seat['user'] != null && seat['user'] != user) {
        return refuse('invalid');
      }
      if (seat['user'] == null) {
        if (plan.state['activities'] != null &&
            plan.state['proposal'] != null) {
          return refuse('stale');
        }
        if (user != row.owner && people.any((p) => p['user'] == user)) {
          return refuse('duplicate');
        }
        seat['user'] = user;
        plan.applicants.removeWhere((a) => a['account'] == user);
        plan.record(
          'private_invitation_claimed',
          now,
          person: seat,
          detail: user,
        );
      }
    } else if (!internal && !owner && !people.any((p) => p['user'] == user)) {
      return refuse('denied');
    }
    final flex = plan.state['activities'] != null;
    final board = Timeline(plan, now);
    if (flex &&
        ![
          'read',
          'join',
          'rotateCode',
          'revokeCode',
          'assignSeat',
          'declineSeat',
          'clientPreference',
          'email',
          'timeline',
          'intelligence',
        ].contains(action)) {
      return refuse('invalid');
    }
    plan.expire(now);
    final command = callback && action.startsWith('report:')
        ? 'report'
        : action;
    var status = 'ok';
    int? requestedStart;
    switch (command) {
      case 'intelligence':
        if (!owner || !flex || suggestion == null || plan.version != version) {
          return refuse('stale');
        }
        final traces = (plan.state['traces'] ??= []) as List;
        traces.add(suggestion);
        if (traces.length > 100) traces.removeAt(0);
        plan.record('intelligence_reviewed', now, detail: suggestion['id']);
      case 'timeline':
        if (!flex || user == null || plan.version != version) {
          return refuse('stale');
        }
        final input = objectInput(detail);
        if (input == null || detail.length > 5000 || input['op'] is! String) {
          return refuse('invalid');
        }
        final String op = input['op'];
        try {
          status = board.apply(op, value, input, user, owner);
        } on TypeError {
          return refuse('invalid');
        } on NoSuchMethodError {
          return refuse('invalid');
        }
        if (status != 'ok') return refuse(status);
        if (op == 'close') row.joinCode = null;
        final impacted = op == 'outage' || op == 'link'
            ? [
                for (final a in board.jobs)
                  if (board.overlaps(
                    op == 'link' ? board.issues[value] : board.issues.last,
                    a,
                  ))
                    a['id'],
              ]
            : [];
        final index = op == 'link' ? impacted.firstOrNull : null;
        final kind = switch (op) {
          'outage' => 'incident_reported',
          'link' when index != null => 'related_report',
          'plan' =>
            plan.phase == 'draft' ? 'proposed' : 'replanning_infeasible',
          'publish' => 'committed',
          'close' => 'report_generated',
          _ => null,
        };
        if (kind != null && operationsEnabled) {
          final done = board.jobs
              .where((a) => a['status'] == 'completed')
              .length;
          final total = board.jobs
              .where((a) => a['status'] != 'cancelled')
              .length;
          operations.add({
            'eventId': id,
            'version': plan.version,
            'kind': kind,
            'index': index,
            'at': now,
            'operationId': '$id-${plan.version}-$kind-$now-$index',
            if (op == 'outage') 'impact': impacted,
            if (op == 'link')
              'score': board.priority(board.issues[value])['score'],
            if (op == 'plan')
              'feasibility': plan.phase == 'draft'
                  ? 'complete'
                  : plan.state['proposal']['moves'].isEmpty
                  ? 'infeasible'
                  : 'partial',
            if (op == 'close')
              'metrics': {
                'activities': total,
                'completed': done,
                'unresolved': total - done,
                'openIssues': 0,
              },
          });
        }
        if (op == 'plan' && hooks.recoveryEnabled) {
          planNotice = {
            'eventId': id,
            'version': plan.version,
            'kind': plan.phase == 'draft'
                ? 'replanning_required'
                : 'human_intervention_required',
          };
        }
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
                clientCopy(plan).isEmpty ||
                preview?['text'] != clientCopy(plan)) {
              return refuse('invalid');
            }
            final mail = plan.state['communications'] as List;
            final previous = mail
                .where((m) => m['version'] == version)
                .firstOrNull;
            if (previous != null) {
              if (preview?['retry'] != true ||
                  previous['status'] != 'failed' ||
                  previous['recipient'] != plan.state['clientEmail'] ||
                  previous['text'] != clientCopy(plan) ||
                  now - previous['at'] >= 23 * 3600000) {
                return refuse('duplicate');
              }
              previous['status'] = 'pending';
            } else {
              mail.add({
                'version': version,
                'status': 'pending',
                'at': now,
                'recipient': plan.state['clientEmail'],
                'text': clientCopy(plan),
              });
            }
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
          case 'assignSeat':
          case 'declineSeat':
            status = plan.decideSeat(command, value, detail, user!, now);
          case 'rotateCode':
          case 'revokeCode':
            if (detail != (row.joinCode ?? '')) return refuse('stale');
            row.joinCode = command == 'rotateCode'
                ? await _freshCode(session, tx)
                : null;
            plan.applicants.clear();
            plan.record(
              command == 'rotateCode' ? 'code_regenerated' : 'code_revoked',
              now,
              detail: user,
            );
          case 'finishEvent':
            if (!plan.settled ||
                plan.incidents.any((i) => i['outcome'] == 'review') ||
                people.any((p) => taskOf(p)['status'] != 'completed')) {
              return refuse('invalid');
            }
            plan.state['finishedAt'] = now;
            plan.state['performance'] = plan.summarize(now);
            plan.applicants.clear();
            row.joinCode = null;
            plan.record('event_completed', now, detail: user);
            plan.record('report_generated', now, detail: user);
          case 'role':
          case 'rename':
          case 'deactivate':
          case 'availability':
            status = plan.editSeat(command, value, detail, user!, now);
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
      final decision = await hooks.recovery({
        'eventId': id,
        'version': version,
        'kind': 'authorized_constraint',
        'index': constraint['index'],
      });
      final directed = decision == 'replan';
      plan.state['engine'] = directed ? 'n8n' : 'Built-in';
      if (!directed && hooks.recoveryEnabled) {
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
    if (!flex && status == 'ok' && !plan.finished) plan.refreshPriorities(now);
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
    for (var e in plan.events) {
      if (e['kind'] == 'authorized_constraint' ||
          e['kind'] == 'stale_response') {
        continue;
      }
      if (flex && e['kind'] != 'email_approved') continue;
      if (e['kind'] == 'email_approved') {
        e = {...e, 'at': (plan.state['communications'] as List).last['at']};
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
      ...(flex ? board.view(user!, owner) : plan.view(user!, owner, now)),
      if (owner) ...{
        'joinCode': row.joinCode,
        'applicants': plan.applicants,
        'organization': plan.state['organization'] ?? 'Personal',
        'aiEnabled': aiEnabled,
        'geminiStatus': geminiStatus(apiKey),
        'operationsEnabled': operationsEnabled,
        'clientCopy': plan.phase == 'committed' ? clientCopy(plan) : null,
      },
    });
  });
  // A notification cannot authorize a plan. Release the original row lock
  // before waiting on Cloud and ignore receipts for superseded revisions.
  final notice = planNotice;
  if (notice != null) {
    final decision = await hooks.recovery(notice);
    await session.db.transaction((tx) async {
      final row = await RecoveryEvent.db.findById(
        session,
        id,
        transaction: tx,
        lockMode: LockMode.forUpdate,
      );
      if (row == null) return;
      final plan = Recovery(jsonDecode(row.data));
      if (plan.version != notice['version']) return;
      plan.record(
        decision ==
                (notice['kind'] == 'replanning_required'
                    ? 'track_recovery'
                    : 'escalate')
            ? 'workflow_confirmed'
            : 'workflow_fallback',
        _now(),
      );
      row.data = jsonEncode(plan.state);
      await RecoveryEvent.db.updateRow(session, row, transaction: tx);
    });
  }
  for (final event in operations) {
    final outcome = await orchestrate(event, send: hooks.operation);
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
        mail['failure'] = outcome == 'failed'
            ? hooks.operationFailure ?? 'No validated provider receipt'
            : null;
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
      if (current.state['activities'] == null &&
          event['kind'] == 'report_generated' &&
          current.state['performance']?['at'] == event['at']) {
        current.state['performance']['review'] = outcome;
      }
      if (outcome == 'failed' && hooks.operationFailure != null) {
        current.record(
          'operations_failure',
          _now(),
          detail: hooks.operationFailure,
        );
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
        unawaited(hooks.recovery(event));
        return;
      }
      if (!hooks.recoveryEnabled) return;
      final result = await hooks.recovery(event);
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
