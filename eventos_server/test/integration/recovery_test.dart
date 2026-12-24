import 'dart:convert';
import 'dart:io';
import 'package:eventos_server/src/generated/protocol.dart';
import 'package:test/test.dart';
import 'test_tools/serverpod_test_tools.dart';

void main() {
  withServerpod('Event recovery', (sessions, endpoints) {
    final api = endpoints.recovery;
    final owner = sessions.copyWith(
      authentication: AuthenticationOverride.authenticationInfo('owner', {}),
    );
    final a = sessions.copyWith(
      authentication: AuthenticationOverride.authenticationInfo('A', {}),
    );
    final b = sessions.copyWith(
      authentication: AuthenticationOverride.authenticationInfo('B', {}),
    );

    final c = sessions.copyWith(
      authentication: AuthenticationOverride.authenticationInfo('C', {}),
    );
    late int id;
    Future<String> act(
      TestSessionBuilder user,
      String action, [
      int v = 0,
      int value = 0,
      String detail = '',
    ]) => api.update(user, id, action, v, value, detail);
    Future<Map<String, dynamic>> read() =>
        act(owner, 'read').then((s) => jsonDecode(s) as Map<String, dynamic>);
    String body(int slot, {int? to, bool official = false}) => jsonEncode({
      'slot': slot,
      'target': official ? 'official' : 'proposal',
      'from': slot,
      'to': to ?? slot + 1,
      'category': 'Existing commitment',
      'note': 'Another session',
      'role': 'Judge',
    });
    Future<void> open() async {
      await act(owner, 'disrupt', 0, 2);
      final draft = jsonDecode(await act(b, 'read'));
      expect(draft['people'][1]['offer'], isNull);
      await act(owner, 'approve', 1, 5);
    }

    setUp(() async {
      id = await api.create(owner, 'Finals', [
        'Team A',
        'Team B',
        'Judge',
      ], DateTime.now().toUtc().add(const Duration(days: 1)));
      final initial = await read();
      expect(await act(a, 'read'), 'denied');
      for (final (i, user) in [a, b, c].indexed) {
        await act(user, 'join', 0, 0, initial['people'][i]['invite']);
      }
    });
    test(
      'concurrent incident submissions serialize, retry and isolate memberships',
      () async {
        final first = id;
        String bodyFor(String request) => jsonEncode({
          'revision': 0,
          'delay': 1,
          'note': 'Outage $request',
          'resource': 'Hall',
          'subject': 'Lighting',
          'request': request,
        });
        Future<String> submit(String key) async {
          try {
            final result = await act(a, 'blockTask', 0, 0, bodyFor(key));
            expect(result, startsWith('{'));
            return key;
          } on IncidentCooldown catch (error) {
            expect(error.remainingSeconds, inInclusiveRange(1, 120));
            return 'limited';
          }
        }

        final results = await Future.wait([submit('one'), submit('two')]);
        expect(results.where((x) => x == 'limited'), hasLength(1));
        final winner = results.firstWhere((x) => x != 'limited');
        expect(await submit(winner), winner);
        expect((await read())['incidents'].single['total'], 1);
        expect(await act(a, 'emergency', 0, 1, 'urgent'), 'denied');
        expect(await act(b, 'incidentPolicy', 0, 0, '{}'), 'denied');
        expect(
          await act(owner, 'emergency', 0, 1, 'safety review'),
          startsWith('{'),
        );
        final next = DateTime.now().toUtc().add(const Duration(days: 1));
        final other = await api.create(c, 'Private event', ['X', 'Y'], next);
        final second = await api.create(owner, 'Second', ['A', 'B'], next);
        List<int> ids(String response) =>
            (jsonDecode(response) as List).map((e) => e['id'] as int).toList();
        expect(ids(await api.overview(owner)), containsAll([first, second]));
        expect(ids(await api.overview(owner)), isNot(contains(other)));
        expect(ids(await api.overview(a)), isNot(contains(second)));
        expect(await api.update(owner, other, 'read', 0, 0, ''), 'denied');
        id = second;
        await act(a, 'join', 0, 0, (await read())['people'][0]['invite']);
        expect(await submit(winner), winner);
        expect((await read())['incidents'].single['emergency'], isNull);
        expect(ids(await api.overview(a)), containsAll([first, second]));
        expect((await api.overview(a)), isNot(contains('Outage')));
      },
    );
    test(
      'staff incident through authorized recovery, execution and private report',
      () async {
        final tasks = (await read())['tasks'];
        final settings = jsonEncode({
          ...tasks[1],
          'requires': [0],
          'title': 'Reception',
        });
        expect(await act(b, 'configureTask', 0, 1, settings), 'denied');
        await act(owner, 'configureTask', 0, 1, settings);
        final issue = jsonEncode({
          'revision': 0,
          'note': 'Private delay',
          'delay': 1,
        });
        expect(await act(b, 'blockTask', 0, 0, issue), 'denied');
        await act(a, 'delayTask', 0, 0, issue);
        expect((await read())['phase'], 'scheduled');
        expect(await act(a, 'recoverTask', 0, 1, 'proceed'), 'denied');
        await act(owner, 'recoverTask', 0, 1, 'Confirmed downtime');
        expect((await read())['phase'], 'draft');
        await act(owner, 'approve', 1, 5);
        await act(a, 'accept', 1, 0);
        await act(b, 'accept', 1, 1);
        await act(owner, 'commit', 1);
        expect((await read())['phase'], 'committed');
        for (final action in ['startTask', 'finishTask']) {
          final t = (await read())['tasks'][0];
          await act(a, action, 1, 0, jsonEncode({'revision': t['revision']}));
        }
        await act(owner, 'performance', 1);
        await act(owner, 'clientPreference', 1, 0, 'client@example.invalid');
        final report = await read();
        expect(report['tasks'][1]['status'], 'ready');
        expect(report['performance']['completed'], 1);
        expect(report['performance']['openIssues'], 0);
        expect(await act(b, 'read'), isNot(contains('Private delay')));
        expect(await act(b, 'read'), isNot(contains('client@example.invalid')));
        expect(await act(b, 'email', 1, 0, 'client@example.invalid'), 'denied');
        if (Platform.environment['EVENTOS_N8N_KEY'] == 'local-check') {
          expect(report['tasks'][1]['notice'], contains('Ready'));
          expect(report['performance']['review'], 'follow_up');
          final preview = jsonEncode({
            'recipient': 'client@example.invalid',
            'text': report['clientCopy'],
          });
          expect(
            await act(owner, 'email', 1, 0, 'client@example.invalid'),
            'invalid',
          );
          await act(owner, 'email', 1, 0, preview);
          expect((await read())['communications'].single['status'], 'failed');
          expect(
            await act(owner, 'email', 1, 0, preview),
            'duplicate',
          );
        }
      },
    );
    test(
      'only organizer can use a stored validated candidate and it stays a draft',
      () async {
        await act(
          a,
          'blockTask',
          0,
          0,
          jsonEncode({'revision': 0, 'delay': 1, 'note': 'Room occupied'}),
        );
        expect(await act(a, 'advise', 0, 1), 'denied');
        expect(await act(owner, 'useCandidate', 0, 1, 'not present'), 'stale');
        final session = sessions.build();
        final row = (await RecoveryEvent.db.findById(session, id))!;
        final saved = jsonDecode(row.data);
        saved['incidents'][0]['advice'] = {
          'activity': 0,
          'from': 0,
          'until': 1,
          'resource': 'room',
          'candidate': 4,
          'explanation': 'Test fixture',
          'recommendation': 'Add buffer',
        };
        row.data = jsonEncode(saved);
        await RecoveryEvent.db.updateRow(session, row);
        await session.close();
        expect(await act(a, 'useCandidate', 0, 1, 'try'), 'denied');
        await act(owner, 'useCandidate', 0, 1, 'Verified window');
        final result = await read();
        expect(result['phase'], 'draft');
        expect(result['people'][0]['offer'], 4);
        expect(result['official'], 0);
        expect(await act(owner, 'useCandidate', 1, 1, 'replay'), 'stale');
      },
    );
    test(
      '1 acknowledgment alone never changes revision or official times',
      () async {
        await act(a, 'ackOfficial', 0, 0, '0');
        expect((await read())['people'][0]['status'], 'accepted');
        expect((await read())['version'], 0);
        await open();
        expect(await act(a, 'ackOfficial', 0, 0, '0'), 'stale');
        await act(a, 'accept', 1, 0);
        await act(b, 'accept', 1, 1);
        final state = await read();
        expect(state['ready'], true);
        expect(state['version'], 1);
        expect(state['official'], 0);
        expect(state['people'][0]['live'], 0);
        expect(await act(b, 'commit', 1), 'denied');
      },
    );
    test('2 participant observation preserves a valid official slot', () async {
      await act(owner, 'policy', 0, 1);
      await act(b, 'report', 0, 1, body(1, official: true));
      final state = await read();
      expect(state['reports'].single['status'], 'review');
      expect(state['reports'].single['role'], 'Participant');
      expect(state['phase'], 'scheduled');
      expect(state['people'][1]['disrupted'], false);
      expect(state['people'][1]['live'], 1);
      expect(jsonDecode(await act(a, 'read'))['reports'], isEmpty);
    });
    test(
      '3 denial retains schedule and shows reason, coordinator can only escalate',
      () async {
        await act(owner, 'role', 0, 2, 'Coordinator');
        await act(b, 'report', 0, 1, body(1, official: true));
        expect(await act(c, 'approveConflict', 0, 1, 'yes'), 'denied');
        await act(c, 'escalate', 0, 1);
        expect((await read())['reports'].single['escalated'], true);
        await act(owner, 'denyConflict', 0, 1, 'Session is optional');
        final state = await read();
        expect(state['reports'].single['actor'], 'owner');
        expect(state['reports'].single['status'], 'denied');
        expect(
          jsonDecode(await act(b, 'read'))['reports'].single['reason'],
          'Session is optional',
        );
        expect(state['version'], 0);
        expect(state['people'][1]['live'], 1);
        expect(await act(owner, 'approveConflict', 0, 1, 'late'), 'stale');
        final session = sessions.build();
        final row = await RecoveryEvent.db.findById(session, id);
        expect(jsonDecode(row!.data)['people'][1]['blocked'], isEmpty);
        await session.close();
      },
    );
    test(
      '4 and 10 flagship approval preserves Team A through explicit commit',
      () async {
        await open();
        final first = await read();
        await act(a, 'accept', 1, 0);
        await act(b, 'report', 1, 1, body(4, to: 6));
        final review = await read();
        expect(review['deadline'], first['deadline']);
        expect(review['version'], 1);
        expect(review['people'][1]['offer'], 4);
        expect(await act(owner, 'override', 1, 0, 'skip review'), 'invalid');
        await act(owner, 'approveConflict', 1, 1, 'Verified overlap');
        final next = await read();
        expect(next['version'], 2);
        expect(next['official'], 0);
        expect(next['reports'].single['status'], 'approved');
        expect(next['people'][0]['status'], 'accepted');
        expect(next['people'][0]['offer'], first['people'][0]['offer']);
        expect(next['people'][1]['offer'], 6);
        expect(next['people'][1]['disrupted'], true);
        expect(next['preserved'], 1);
        expect(next['deadline'], isNull);
        if (Platform.environment['EVENTOS_N8N_KEY'] == 'local-check') {
          expect(next['engine'], 'n8n');
        }
        expect(await act(owner, 'commit', 2), 'invalid');
        await act(owner, 'approve', 2, 5);
        expect(await act(b, 'accept', 1, 1), 'stale');
        await act(b, 'accept', 2, 1);
        await act(owner, 'commit', 2);
        final done = await read();
        expect(done['phase'], 'committed');
        expect(done['official'], 2);
        expect(done['people'].map((p) => p['live']).toList(), [3, 6, 2]);
        expect(done['repeats'], 1);
        expect(await act(b, 'report', 2, 1, body(6)), 'stale');
        await act(b, 'report', 2, 1, body(6, official: true));
        expect((await read())['reports'].last['status'], 'review');
      },
    );
    test('5 judge delegation is organizer controlled', () async {
      await act(owner, 'role', 0, 0, 'Judge');
      await act(owner, 'policy', 0, 1);
      await act(a, 'report', 0, 0, body(0, to: 4, official: true));
      final state = await read();
      expect(state['reports'].single['actor'], 'A');
      expect(state['people'][0]['offer'], 4);
      expect(state['phase'], 'draft');
      expect(state['people'][0]['disrupted'], true);
      expect(await act(a, 'approve', 1, 5), 'denied');
    });
    test(
      '6 unauthorized or malformed reports and legacy rejection have no authority',
      () async {
        await open();
        expect(await act(a, 'role', 1, 0, 'Judge'), 'denied');
        expect(await act(a, 'policy', 1, 1), 'denied');
        expect(await act(a, 'report', 1, 1, body(4)), 'denied');
        expect(await act(b, 'report', 1, 1, '{}'), 'invalid');
        expect(await act(b, 'report', 1, 1, body(4, to: 4)), 'invalid');
        expect(await act(b, 'reject', 1, 1), 'invalid');
        expect((await read())['reports'], isEmpty);
        expect((await read())['version'], 1);
      },
    );
    test(
      '7 concurrent duplicate reports and decisions serialize once',
      () async {
        await open();
        final replies = await Future.wait([
          for (var i = 0; i < 2; i++) act(b, 'report', 1, 1, body(4)),
        ]);
        expect(replies.where((r) => r == 'duplicate'), hasLength(1));
        final decisions = await Future.wait([
          for (var i = 0; i < 2; i++)
            act(owner, 'approveConflict', 1, 1, 'verified'),
        ]);
        expect(decisions.where((r) => r == 'stale'), hasLength(1));
        final state = await read();
        expect(state['version'], 2);
        expect(state['reports'], hasLength(1));
        expect(
          state['audit']
              .where((e) => e['kind'] == 'authorized_constraint')
              .length,
          1,
        );
      },
    );
    test(
      '8 stale proposals and legacy callbacks cannot change the schedule',
      () async {
        await open();
        await act(owner, 'role', 1, 0, 'Speaker');
        await act(owner, 'policy', 1, 1);
        final session = sessions.build();
        final row = await RecoveryEvent.db.findById(session, id);
        final token = jsonDecode(row!.data)['people'][0]['token'] as String;
        await session.close();
        final cb = endpoints.acknowledgment;
        expect(await cb.respond(sessions, id, 1, 1, token, 'accept'), 'stale');
        expect(
          await cb.respond(sessions, id, 1, 0, token, 'reject'),
          'invalid',
        );
        expect(await cb.respond(sessions, id, 1, 0, token, 'failed'), 'ok');
        expect((await read())['people'][0]['status'], 'delivery failed');
        expect(
          await cb.respond(sessions, id, 1, 0, token, 'report:${body(3)}'),
          'ok',
        );
        expect((await read())['reports'].single['status'], 'review');
        await act(owner, 'approveConflict', 1, 1, 'Verified');
        expect(await cb.respond(sessions, id, 1, 0, token, 'accept'), 'stale');
        expect(await act(b, 'report', 1, 1, body(4)), 'stale');
        expect((await read())['reports'], hasLength(1));
      },
    );
    test(
      '9 impossible authorized window escalates without committing',
      () async {
        await act(a, 'report', 0, 0, body(0, to: 5, official: true));
        await act(owner, 'approveConflict', 0, 1, 'All day');
        final state = await read();
        expect(state['phase'], 'intervention');
        expect(state['problem'], contains('No distinct'));
        expect(state['people'][0]['disrupted'], true);
        expect(state['people'][1]['disrupted'], false);
        expect(await act(owner, 'override', 0, 0, 'force'), 'invalid');
      },
    );
    test(
      '10 a confirmed time inside a hard constraint needs fresh approval',
      () async {
        await open();
        await act(a, 'accept', 1, 0);
        await act(a, 'report', 1, 0, body(3));
        await act(owner, 'approveConflict', 1, 1, 'Verified');
        final state = await read();
        expect(state['phase'], 'draft');
        expect(state['people'][0]['status'], 'awaiting approval');
        expect(state['people'][0]['offer'], isNot(3));
        expect(state['audit'].toString(), contains('acknowledgment_changed'));
      },
    );
    // Explicit opt-in only. The ordinary test suite must never call n8n Cloud.
    final probe = Platform.environment['EVENTOS_N8N_PROBE'];
    final local = Platform.environment['EVENTOS_N8N_KEY'] == 'local-check';
    if (local || probe == 'live') {
      void receipt(Map<String, dynamic> state, String detail) {
        final matches = (state['audit'] as List).where(
          (e) => e['kind'] == 'workflow_result' && e['detail'] == detail,
        );
        expect(matches.length, 1, reason: 'Event $id expected $detail');
      }

      test(
        'n8n incident, duplicate, correlation, priority and escalation',
        () async {
          final issue = {
            'revision': 0,
            'resource': 'Hall',
            'subject': 'Audio',
            'delay': 1,
            'note': 'Synthetic outage',
            'request': 'first',
          };
          await act(a, 'blockTask', 0, 0, jsonEncode(issue));
          await act(a, 'blockTask', 0, 0, jsonEncode(issue));
          final before = await read();
          expect(before['incidents'].single['total'], 1);
          receipt(before, 'incident_reported · request_review');
          await act(
            b,
            'observe',
            0,
            0,
            jsonEncode({
              ...issue,
              'request': 'second',
              'revision': 1,
              'incident': 1,
              'kind': 'Blocker',
              'note': 'Synthetic corroboration',
            }),
          );
          receipt(await read(), 'priority_increased · refresh_queue');
          await act(owner, 'emergency', 0, 1, 'Synthetic escalation');
          final after = await read();
          expect(after['incidents'].single['unique'], 2);
          receipt(after, 'related_report · append_evidence');
          receipt(after, 'incident_escalated · alert_organizer');
        },
      );
      for (final blocked in [false, true]) {
        test('n8n authorized replan, infeasible=$blocked', () async {
          await act(
            a,
            'report',
            0,
            0,
            body(0, to: blocked ? 5 : 1, official: true),
          );
          expect((await read())['phase'], 'scheduled');
          await act(owner, 'approveConflict', 0, 1, 'Synthetic approval');
          final state = await read();
          expect(state['engine'], 'n8n');
          expect(state['phase'], blocked ? 'intervention' : 'draft');
          expect(state['people'][0]['live'], 0);
          expect(state['people'][0]['disrupted'], true);
          if (!blocked) expect(state['people'][0]['offer'], 3);
          receipt(
            state,
            blocked
                ? 'replanning_infeasible · manual_intervention'
                : 'proposed · seek_approval',
          );
        });
      }
      test('n8n post-event review', () async {
        for (final (i, actor) in [a, b, c].indexed) {
          await act(actor, 'startTask', 0, i, '{"revision":0}');
          await act(actor, 'finishTask', 0, i, '{"revision":1}');
        }
        await act(owner, 'finishEvent');
        final state = await read();
        expect(state['performance']['completed'], 3);
        expect(state['performance']['review'], 'final_review');
        receipt(state, 'report_generated · final_review');
      });
    }
    test('11 local recovery survives unavailable orchestration', () async {
      await act(c, 'report', 0, 2, body(2, official: true));
      await act(owner, 'approveConflict', 0, 1, 'Verified');
      final state = await read();
      expect(state['engine'], 'Built-in');
      if (local || probe == 'failure') {
        expect(state['operationsEnabled'], true);
        expect(state['audit'].toString(), contains('workflow_fallback'));
        if (probe == 'failure') {
          expect(
            (state['audit'] as List).any(
              (e) =>
                  e['kind'] == 'manual_escalation' &&
                  e['detail'] == 'proposed · failed',
            ),
            isTrue,
          );
        }
      }
      expect(state['phase'], 'draft');
      expect(state['people'][2]['live'], 2);
      expect(state['people'][2]['offer'], 3);
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
