import 'package:eventos_server/src/recovery.dart';
import 'package:eventos_server/src/generated/incident_cooldown.dart';
import 'package:test/test.dart';

void main() {
  late Recovery r;
  setUp(() {
    r = Recovery.setup('Show', ['A', 'B', 'C'], 10000000);
    for (final (i, p) in r.people.indexed) {
      p['user'] = 'staff$i';
    }
  });
  String config(int i, Data changes) =>
      r.configure(i, {...taskOf(r.people[i]), ...changes}, 'owner', 1);
  test('correlation requires matching subject, place, activity and time', () {
    final input = <String, dynamic>{
      'revision': 0,
      'resource': 'East hall',
      'subject': 'Audio loss',
      'note': 'Private technical detail',
      'delay': 2,
      'severity': 3,
    };
    expect(r.execute(0, 'blockTask', input, 'staff0', 0), 'ok');
    final issue = r.incidents.single;
    final score = r.priority(issue, 0)['score'];
    expect(issue['severity'], isNull);
    final observation = {
      ...input,
      'kind': 'Blocker',
      'revision': 1,
      'incident': 1,
      'note': 'Second detail',
      'resource': ' east   HALL ',
    };
    for (final mismatch in [
      {'subject': 'different'},
      {'resource': 'West'},
    ]) {
      expect(
        r.execute(0, 'observe', {...observation, ...mismatch}, 'staff1', 2),
        'invalid',
      );
    }
    expect(r.execute(0, 'observe', observation, 'staff1', 3), 'ok');
    expect(r.priority(issue, 3)['score'], greaterThan(score));
    expect(
      r.view('staff1', false, 3).toString(),
      isNot(contains('Private technical detail')),
    );
    final more = {...observation, 'note': 'Additional detail'};
    expect(
      () => r.execute(0, 'observe', more, 'staff1', 4),
      throwsA(
        isA<IncidentCooldown>().having(
          (e) => e.remainingSeconds,
          'remaining',
          120,
        ),
      ),
    );
    expect(r.execute(0, 'observe', more, 'staff1', 120003), 'ok');
    final rank = r.priority(issue, 120003);
    expect(rank['total'], 3);
    expect(rank['unique'], 2);
    expect(rank['score'], r.priority(issue, 3)['score']);
    expect(r.execute(0, 'observe', observation, 'staff2', 600001), 'invalid');
    expect(r.execute(1, 'startTask', {'revision': 0}, 'staff1', 120004), 'ok');
    expect(r.execute(1, 'finishTask', {'revision': 1}, 'staff1', 120005), 'ok');
    expect(r.incidents, hasLength(1));
  });
  test('priority is bounded, policy verified, protected tasks first', () {
    config(1, {'fixed': true});
    config(2, {
      'requires': [0],
    });
    for (final i in [0, 1]) {
      expect(
        r.execute(
          i,
          'blockTask',
          {'revision': i, 'note': 'Outage', 'delay': 1},
          'staff$i',
          0,
        ),
        'ok',
      );
    }
    expect(
      r.setIncidentPolicy({...defaultPolicy, 'threshold': 10}, 'owner', 1),
      'ok',
    );
    expect(r.triage(1, 'verifySeverity', '3', 'owner', 2), 'ok');
    final q = r.queue('owner', true, 11000000);
    expect(q.first['index'], 1);
    expect(q.last['impact'], [2]);
    expect(q.last['score'], inInclusiveRange(0, 100));
    expect(
      (q.last['factors'] as Map).values,
      everyElement(inInclusiveRange(0, 1)),
    );
    expect(
      r.events.where((e) => e['kind'] == 'incident_escalated'),
      hasLength(2),
    );
    expect(r.triage(1, 'emergency', 'Safety', 'owner', 3), 'ok');
    expect(r.queue('owner', true, 4).first['index'], 0);
  });
  test(
    'new bookings require a fresh count and staff recommendations respect availability',
    () {
      expect(r.appendActivity('D', 3, 'owner', 0), 'ok');
      expect(r.appendActivity('D', 3, 'owner', 1), 'stale');
      expect(r.people.last['live'], 3);
      expect(config(1, {'staff': 0}), 'ok');
      expect(r.recommendedStaff(1, [30, 0, 15, 0]), 1);
      r.people[1]['blocked'].add(1);
      expect(r.recommendedStaff(1, [30, 0, 15, 0]), 0);
      expect(config(2, {'minutes': 5}), 'ok');
      expect(r.recommendedStaff(1, [30, 0, 5, 0]), 2);
      expect(r.assigned(1, 'staff0'), true);
    },
  );
  test(
    'dependencies prevent cycles, unauthorized edits and premature execution',
    () {
      expect(
        config(1, {
          'requires': [0],
        }),
        'ok',
      );
      expect(
        config(0, {
          'requires': [1],
        }),
        'invalid',
      );
      expect(
        r.execute(1, 'startTask', {'revision': 2}, 'staff1', 3),
        'invalid',
      );
      expect(r.execute(0, 'startTask', {'revision': 0}, 'staff1', 3), 'denied');
      expect(r.execute(0, 'startTask', {'revision': 0}, 'staff0', 3), 'ok');
      expect(r.execute(0, 'finishTask', {'revision': 1}, 'staff0', 4), 'ok');
      expect(r.execute(0, 'finishTask', {'revision': 1}, 'staff0', 4), 'stale');
      expect(taskOf(r.people[1])['status'], 'ready');
      expect(config(0, {'fixed': false}), 'invalid');
      expect(r.summarize(6)['completed'], 1);
      expect(r.summarize(6)['actualMinutes'], isNull);
    },
  );
  test(
    'fixed bookings, windows, approved alternatives and partial feasibility',
    () {
      expect(config(0, {'fixed': true}), 'ok');
      r.disrupt(2, 10);
      expect(r.phase, 'intervention');
      expect(r.state['partial'][0], -1);
      expect(r.state['partial'][1], greaterThan(2));
      expect(r.propose(0, 3, 'owner', 20), 'infeasible');
      expect(config(0, {'fixed': false, 'last': 3}), 'ok');
      expect(r.propose(0, 4, 'owner', 20), 'infeasible');
      expect(r.propose(0, 3, 'owner', 20), 'ok');
      expect(r.phase, 'draft');
      expect(r.people[0]['live'], 0);
    },
  );
  test('blocked task needs review and downstream order survives commit', () {
    expect(
      config(1, {
        'requires': [0],
      }),
      'ok',
    );
    expect(
      r.execute(
        0,
        'blockTask',
        {'revision': 0, 'note': 'Room unavailable for 15 minutes', 'delay': 1},
        'staff0',
        3,
      ),
      'ok',
    );
    expect(r.version, 0);
    expect(r.incidents.single['impact'], [1]);
    expect(r.resolveIncident(1, 'recoverTask', 'Confirmed', 'host', 4), 'ok');
    r.plan(5);
    expect(r.people[0]['offer'], lessThan(r.people[1]['offer']));
    r.approve(1, 6, 'host');
    for (final p in r.affected) {
      r.respond(p, 1, 'accept', 7);
    }
    r.commit(8, actor: 'host');
    expect(taskOf(r.people[0])['status'], 'ready');
    expect(taskOf(r.people[1])['status'], 'pending');
    expect(r.summarize(10)['changes'], 2);
    expect(
      r.execute(
        0,
        'startTask',
        {'revision': taskOf(r.people[0])['revision']},
        'staff0',
        10000010,
      ),
      'ok',
    );
    expect(
      r.execute(
        0,
        'finishTask',
        {'revision': taskOf(r.people[0])['revision']},
        'staff0',
        11000000,
      ),
      'ok',
    );
    expect(r.summarize(11000000)['openIssues'], 0);
  });
  test('preferred timing is soft and protected window is hard', () {
    expect(config(0, {'preferred': 3, 'last': 0}), 'ok');
    r.disrupt(1, 1);
    expect(r.phase, 'intervention');
    expect(r.view('staff0', false, 1).containsKey('performance'), false);
  });
}
