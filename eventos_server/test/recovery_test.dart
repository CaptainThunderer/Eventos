import 'dart:convert';
import 'dart:io';
import 'package:eventos_server/src/recovery.dart';
import 'package:eventos_server/src/workflow.dart';
import 'package:test/test.dart';

void main() {
  Recovery open() => Recovery.setup('Final', ['A', 'B', 'C'], 9999999)
    ..disrupt(2, 0)
    ..approve(1, 10, 'host');
  test(
    'deadline releases holds and separates delivery failure from timeout',
    () {
      final r = open();
      r.respond(r.people.first, 1, 'failed', 20);
      expect(r.respond(r.people[1], 1, 'accept', 60010), isFalse);
      expect(r.people[0]['status'], 'delivery failed');
      expect(r.people[1]['status'], 'timeout');
      expect(r.state['deadline'], isNull);
      expect(r.people.every((p) => p['token'] == null), isTrue);
      expect(r.phase, 'intervention');
      expect(r.affected.length, 2);
      expect(
        () => r.commit(61000, actor: 'host', reason: ' '),
        throwsArgumentError,
      );
      r.commit(62000, actor: 'host', reason: 'Confirmed in person');
      expect(
        r.state['audit'].toString(),
        contains('host • Confirmed in person'),
      );
      expect(r.state['ended'], 62000);
      expect(r.people.map((p) => p['live']).toSet(), hasLength(3));
    },
  );
  test('three authorized revisions escalate and cannot be overridden', () {
    final r = open();
    for (var v = 1; v <= 3; v++) {
      final p = r.people.first;
      expect(p['blocked'], isNot(contains(p['offer'])));
      final slot = p['offer'] as int;
      expect(
        r.report(
          p,
          v,
          jsonEncode({
            'target': 'proposal',
            'slot': slot,
            'category': 'Other',
            'from': slot,
            'to': slot + 1,
          }),
          v * 100,
          'A',
        ),
        'ok',
      );
      expect(
        r.decide(v, v, 'approveConflict', 'verified', 'host', v * 100),
        'ok',
      );
      r.plan(v * 100 + 1);
      if (v < 3) r.approve(1, v * 100 + 2, 'host');
    }
    expect(r.phase, 'intervention');
    expect(r.version, 3);
    expect(r.state['deadline'], isNull);
    expect(
      () => r.commit(400, reason: 'force', actor: 'host'),
      throwsStateError,
    );
    expect(r.people.first['disrupted'], true);
  });
  test('review deadline escalates without granting authority', () {
    final r = open();
    final p = r.people.first;
    r.report(
      p,
      1,
      jsonEncode({
        'target': 'proposal',
        'slot': 3,
        'category': 'Other',
        'from': 3,
        'to': 4,
      }),
      11,
      'A',
    );
    r.expire(60010);
    expect(r.reports.single['status'], 'timeout');
    expect(r.decide(1, 1, 'approveConflict', 'late', 'host', 60011), 'stale');
    expect(p['blocked'], isEmpty);
    expect(r.nextExpiry, isNull);
  });
  test(
    'legacy rows retain live times, constraints and audit with conservative roles',
    () {
      final state = open().state
        ..remove('reports')
        ..remove('expertPolicy')
        ..remove('official');
      for (final p in state['people']) {
        p.remove('role');
      }
      state['people'][0]['blocked'].add(6);
      final r = Recovery(jsonDecode(jsonEncode(state)));
      expect(r.state['expertPolicy'], false);
      expect(r.people.first['role'], 'Participant');
      expect(r.people.first['live'], 0);
      expect(r.people.first['blocked'], [6]);
      expect(r.state['audit'], isNotEmpty);
    },
  );
  test('webhook accepts only a matching workflow decision', () async {
    final http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => http.close(force: true));
    http.listen((req) async {
      expect(req.headers.value('X-Eventos-Key'), 'test');
      final body = jsonDecode(await utf8.decoder.bind(req).join());
      req.response.write(
        jsonEncode({
          'eventId': body['eventId'],
          'version': 1,
          'action': 'replan',
        }),
      );
      await req.response.close();
    });
    for (final v in [1, 2]) {
      expect(
        await dispatch(
          {'eventId': 1, 'version': v},
          url: 'http://127.0.0.1:${http.port}',
          secret: 'test',
        ),
        v == 1 ? 'replan' : isNull,
      );
    }
  });
}
