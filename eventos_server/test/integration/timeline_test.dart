import 'dart:convert';
import 'package:test/test.dart';
import 'test_tools/serverpod_test_tools.dart';

void main() {
  withServerpod('BGMI', (sessions, endpoints) {
    test(
      'independent activities, authority, blocked windows, revalidation and completion',
      () async {
        TestSessionBuilder signed(String s) => sessions.copyWith(
          authentication: AuthenticationOverride.authenticationInfo(s, {}),
        );
        final api = endpoints.recovery,
            owner = signed('org'),
            staff = signed('ref');
        final time = DateTime.now().toUtc().add(const Duration(hours: 1));
        final start = time.millisecondsSinceEpoch;
        final id = await api.host(
          owner,
          'League',
          'BGMI',
          ['Kai', 'Zoe'],
          ['label:Referee', 'label:Network technician'],
          time,
        );
        Future<Map<String, dynamic>> read() async =>
            jsonDecode(await api.update(owner, id, 'read', 0, 0, ''));
        Future<String> run(
          String op,
          int i,
          Map data, {
          TestSessionBuilder? actor,
          int? version,
        }) async {
          final result = await api.update(
            actor ?? owner,
            id,
            'timeline',
            version ?? (await read())['version'],
            i,
            jsonEncode({'op': op, ...data}),
          );
          return result.startsWith('{') ? 'ok' : result;
        }

        final initial = await read();
        expect(initial['activities'], isEmpty);
        expect(
          await api.update(signed('stranger'), id, 'read', 0, 0, ''),
          'denied',
        );
        await api.update(
          staff,
          id,
          'join',
          0,
          0,
          initial['people'][0]['invite'],
        );
        Map job(int offset, {bool fixed = false}) => {
          'title': 'Match $offset',
          'venue': 'East',
          'equipment': 'Router',
          'minutes': 23,
          'start': start + offset * 60000,
          'fixed': fixed,
          'staff': [0, 1],
          'requires': [],
        };
        expect(await run('activity', 0, job(0), actor: staff), 'denied');
        expect(await run('activity', 0, job(0)), 'ok');
        expect(await run('activity', 1, job(17)), 'invalid');
        expect(await run('activity', 1, job(60, fixed: true)), 'ok');
        expect(await run('remove', 0, {}), 'invalid');
        expect(
          await run('outage', 0, {
            'scope': 'Event',
            'preset': -15,
            'note': 'earlier outage',
          }, actor: staff),
          'ok',
        );
        expect(await run('authorize', 0, {}, actor: staff), 'denied');
        expect(await run('authorize', 0, {}), 'ok');
        expect(
          await run('outage', 0, {
            'scope': 'Equipment',
            'target': 'Router',
            'preset': 'custom',
            'from': start + 30000,
            'until': start + 330001,
            'note': 'Packets dropping',
          }),
          'ok',
        );
        expect(await run('plan', 0, {}), 'ok');
        final draft = await read();
        expect(draft['proposal']['moves'].single['start'], start + 330001);
        expect(await run('activity', 2, {...job(120), 'staff': []}), 'ok');
        expect(
          await run('publish', 0, {
            'reason': 'override',
          }, version: draft['version']),
          'stale',
        );
        expect(await run('plan', 0, {}), 'ok');
        expect(await run('publish', 0, {}), 'invalid');
        expect(await run('publish', 0, {'reason': 'approved exception'}), 'ok');
        expect((await read())['activities'][1]['start'], start + 3600000);
        expect(
          await run('outage', 0, {
            'scope': 'Event',
            'preset': 'open',
            'note': 'network down',
          }),
          'ok',
        );
        expect(await run('plan', 0, {}), 'ok');
        expect((await read())['phase'], 'intervention');
        expect(await run('publish', 0, {'reason': 'override'}), 'stale');
        expect(await run('resolve', 2, {}), 'ok');
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
