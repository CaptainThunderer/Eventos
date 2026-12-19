import 'dart:async';
import 'dart:io';
import 'dart:convert';
import 'package:serverpod/serverpod.dart';
import 'generated/protocol.dart';
import 'recovery.dart';
import 'workflow.dart';

int _now() => DateTime.now().millisecondsSinceEpoch;

class RecoveryEndpoint extends Endpoint {
  @override
  bool get requireLogin => true;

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
    switch (command) {
      case 'read':
      case 'join':
        break;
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
                value > people.length) {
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
      plan.plan(_now(), repair: directed ? constraint['index'] : null);
    }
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
    return jsonEncode(plan.view(user!, owner, now));
  });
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
