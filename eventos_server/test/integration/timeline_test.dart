import 'dart:convert';
import 'dart:io';
import 'package:test/test.dart';
import 'test_tools/serverpod_test_tools.dart';

void main() {
  withServerpod('BGMI', (sessions, endpoints) {
    if (Platform.environment['EVENTOS_LIVE_INTELLIGENCE'] == 'approved') {
      test('live closed-event evidence', () async {
        final owner = sessions.copyWith(
          authentication: AuthenticationOverride.authenticationInfo(
            'test-reviewer',
            {},
          ),
        );
        final time = DateTime.now().toUtc().add(const Duration(seconds: 4));
        final api = endpoints.recovery;
        final id = await api.host(
          owner,
          'League',
          'Synthetic final',
          ['A'],
          ['label:Referee'],
          time,
        );
        Future<Map<String, dynamic>> read() async =>
            jsonDecode(await api.update(owner, id, 'read', 0, 0, ''));
        Future<void> act(String op, [Map? x]) async {
          final rev = (await read())['version'];
          final reply = await api.update(
            owner,
            id,
            op == 'intelligence' ? op : 'timeline',
            rev,
            0,
            jsonEncode({'op': op, ...?x}),
          );
          expect(reply.startsWith('{'), true, reason: op);
        }

        await act('activity', {
          'title': 'Final',
          'minutes': 20,
          'staff': [0],
          'start': time.millisecondsSinceEpoch,
          'requires': [],
          'venue': 'Hall',
          'equipment': 'Switch',
          'fixed': false,
        });
        await Future<void>.delayed(
          time.difference(DateTime.now().toUtc()) +
              const Duration(milliseconds: 100),
        );
        await act('begin');
        await act('complete');
        await act('outage', {
          'scope': 'Equipment',
          'target': 'Switch',
          'preset': -15,
          'note':
              'Temporary packet loss on the uplink recovered during final checks.',
        });
        await act('close');
        await act('intelligence');
        final result = (await read())['traces'].last;
        stdout.writeln(
          'Post-event · ${result["validation"]} · ${result["summary"]} · ${result["latencyMs"]} ms',
        );
        expect(result['validation'], 'Validated');
        expect(result['result']['evidenceId'], 0);
      });
      test('live evidence on synthetic match', () async {
        final owner = sessions.copyWith(
          authentication: AuthenticationOverride.authenticationInfo(
            'test-organizer',
            {},
          ),
        );
        final staff = sessions.copyWith(
          authentication: AuthenticationOverride.authenticationInfo('tech', {}),
        );
        final time = DateTime.now().toUtc().add(const Duration(hours: 1)),
            start = time.millisecondsSinceEpoch;
        final api = endpoints.recovery;
        final id = await api.host(
          owner,
          'League',
          'Synthetic BGMI',
          ['A'],
          ['label:Network technician'],
          time,
        );
        Future<Map<String, dynamic>> read() async =>
            jsonDecode(await api.update(owner, id, 'read', 0, 0, ''));
        Future<void> act(
          String op,
          Map fields, {
          bool reporting = false,
          int i = 0,
        }) async {
          final previous = await read();
          final reply = await api.update(
            reporting ? staff : owner,
            id,
            op == 'intelligence' ? op : 'timeline',
            previous['version'],
            i,
            jsonEncode({'op': op, ...fields}),
          );
          expect(reply.startsWith('{'), true, reason: op);
        }

        await api.update(
          staff,
          id,
          'join',
          0,
          0,
          (await read())['people'][0]['invite'],
        );
        await act('activity', {
          'title': 'Finals',
          'minutes': 40,
          'venue': 'East',
          'equipment': 'Router',
          'fixed': false,
          'start': start,
          'requires': [],
          'staff': [0],
        });
        final outage = {
          'scope': 'Equipment',
          'target': 'Router',
          'preset': 'custom',
          'from': start,
          'until': start + 900000,
        };
        await act('outage', {
          ...outage,
          'note':
              'Arena tablets lost uplink through the east router for fifteen minutes.',
        });
        await act('outage', {
          ...outage,
          'note':
              'Match lobby handsets cannot route packets through the east router for fifteen minutes.',
        }, reporting: true);
        await act('authorize', {}, i: 1);
        await act('plan', {});
        final proposal = await read();
        expect(proposal['phase'], 'draft');
        final confirmed = (proposal['audit'] as List).any(
          (e) => e['kind'] == 'workflow_confirmed',
        );
        await act('intelligence', {}, i: 1);
        final trace = (await read())['traces'].last;
        stdout.writeln(
          'Live recovery confirmed=$confirmed · ${trace["model"]} · ${trace["latencyMs"]} ms · ${trace["validation"]} · related ${trace["result"]?["related"]}',
        );
        expect(trace['validation'], 'Validated');
        expect(trace['result']['related'], 0);
        await act('link', {'related': 0}, i: 1);
        expect((await read())['incidents'].last['reporters'], 2);
        await act('plan', {});
        await act('ack', {}, reporting: true);
        await act('publish', {});
        expect((await read())['activities'].first['start'], start + 900000);
        expect(
          ((await read())['audit'] as List).any(
            (e) => e['kind'] == 'workflow_confirmed',
          ),
          true,
        );
      });
    }
    final recipient = Platform.environment['EVENTOS_APPROVED_TEST_INBOX'];
    if (recipient != null &&
        Platform.environment['EVENTOS_SEND_ONE'] == 'approved') {
      test('one approved client smoke message', () async {
        final owner = sessions.copyWith(
          authentication: AuthenticationOverride.authenticationInfo(
            'test-organizer',
            {},
          ),
        );
        final time = DateTime.now().toUtc().add(const Duration(days: 1));
        final api = endpoints.recovery;
        final id = await api.host(
          owner,
          'Test workspace',
          'BGMI test',
          ['Referee'],
          ['label:Referee'],
          time,
        );
        Future<String> act(String op, int rev, String detail) =>
            api.update(owner, id, op, rev, 0, detail);
        final result = await act(
          'timeline',
          0,
          jsonEncode({
            'op': 'activity',
            'title': 'Test match',
            'staff': [0],
            'minutes': 20,
            'venue': 'Arena',
            'equipment': 'Network',
            'start': time.millisecondsSinceEpoch,
            'fixed': false,
            'requires': [],
          }),
        );
        expect(result.startsWith('{'), true);
        final state = jsonDecode(await act('clientPreference', 1, recipient));
        expect(state['clientEmail'] == recipient, true);
        expect(state['clientCopy'].startsWith('Official schedule'), true);
        final reply = await act(
          'email',
          1,
          jsonEncode({'recipient': recipient, 'text': state['clientCopy']}),
        );
        expect(reply.startsWith('{'), true);
        final current = jsonDecode(await act('read', 1, ''));
        expect(current['communications'].single['status'], 'provider_accepted');
      });
    }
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
