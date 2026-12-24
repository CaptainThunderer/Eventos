import 'dart:convert';
import 'package:test/test.dart';
import 'test_tools/serverpod_test_tools.dart';

void main() {
  withServerpod('Membership', (sessions, endpoints) {
    TestSessionBuilder asUser(String id) => sessions.copyWith(
      authentication: AuthenticationOverride.authenticationInfo(id, {}),
    );
    final owner = asUser('host'),
        staff = asUser('staff'),
        other = asUser('other');
    final api = endpoints.recovery;
    final start = DateTime.now().toUtc().add(const Duration(days: 1));
    Future<int> host(TestSessionBuilder actor) => api.host(
      actor,
      'Studio',
      'Finals',
      ['One', 'Two'],
      ['Employee', 'Judge'],
      start,
    );
    late int id;
    Future<String> act(
      TestSessionBuilder who,
      String action, [
      int seat = 0,
      String detail = '',
    ]) => api.update(who, id, action, 0, seat, detail);
    Future<dynamic> read() async => jsonDecode(await act(owner, 'read'));
    test(
      'owners cannot list another workspace even with matching names',
      () async {
        expect(
          await api.createOrganization(owner, '  College    Sports '),
          'College Sports',
        );
        expect(
          await api.createOrganization(owner, 'college sports'),
          'College Sports',
        );
        expect(
          (await api.organizations(
            owner,
          )).where((name) => name == 'College Sports'),
          hasLength(1),
        );
        expect(await api.organizations(staff), isEmpty);
        expect(
          await api.createOrganization(staff, 'college sports'),
          'college sports',
        );
        expect(await api.organizations(staff), ['college sports']);
      },
    );
    setUp(() async {
      id = await host(owner);
    });
    test(
      'pending code requests reveal nothing and approvals are event scoped',
      () async {
        final code = (await read())['joinCode'] as String;
        final second = await host(owner);
        final third = await host(other);
        expect(
          jsonDecode(
            await api.update(owner, second, 'read', 0, 0, ''),
          )['joinCode'],
          isNot(code),
        );
        expect(await api.update(owner, third, 'read', 0, 0, ''), 'denied');
        expect(await api.requestSeat(staff, 'bad'), 'invalid');
        expect(
          await Future.wait([
            api.requestSeat(staff, code.toLowerCase()),
            api.requestSeat(staff, code),
          ]),
          ['pending', 'pending'],
        );
        expect((await read())['applicants'], hasLength(1));
        expect(await act(staff, 'read'), 'denied');
        expect(await act(other, 'assignSeat', 0, 'staff'), 'denied');
        final result = jsonDecode(await act(owner, 'assignSeat', 0, 'staff'));
        expect(result['applicants'], isEmpty);
        expect(await api.requestSeat(staff, code), 'member');
        expect(await act(staff, 'role', 0, 'Coordinator'), 'denied');
        expect(await act(staff, 'rotateCode', 0, code), 'denied');
        expect(await act(staff, 'read'), isNot(contains(code)));
        expect(jsonDecode(await api.overview(staff)), hasLength(1));
        final next = jsonDecode(
          await act(owner, 'rotateCode', 0, code),
        )['joinCode'];
        expect(await api.requestSeat(other, code), 'invalid');
        await act(owner, 'revokeCode', 0, next);
        expect(await api.requestSeat(other, next), 'invalid');
        for (var i = 0; i < 11; i++) {
          await api.requestSeat(other, 'invalid');
        }
        expect(await api.requestSeat(other, code), 'limited');
      },
    );
    test(
      'edits retain identity history and unavailable slots create drafts',
      () async {
        for (final role in [
          'Judge',
          'Employee',
          'Coordinator',
          'Speaker',
          'Participant',
        ]) {
          await act(owner, 'role', 0, role);
          await act(owner, 'rename', 0, 'New $role');
          expect((await read())['people'][0]['name'], 'New $role');
        }
        expect(await act(owner, 'rename', 0, ' TWO '), 'invalid');
        expect(await act(owner, 'deactivate', 0), 'invalid');
        final d = jsonDecode(await act(owner, 'availability', 0, '0'));
        expect(d['phase'], 'draft');
        expect(d['people'][0]['live'], 0);
        expect(d['people'][0]['offer'], isNot(0));
        expect(d['audit'].toString(), contains('New Coordinator'));
      },
    );
    test(
      'completion preserves the report and prevents subsequent edits',
      () async {
        expect(await act(owner, 'finishEvent'), 'invalid');
        for (var i = 0; i < 2; i++) {
          await act(owner, 'join', 0, (await read())['people'][i]['invite']);
          await act(owner, 'startTask', i, '{"revision":0}');
          await act(owner, 'finishTask', i, '{"revision":1}');
        }
        final done = jsonDecode(await act(owner, 'finishEvent'));
        expect(done['performance']['completed'], 2);
        expect(done['joinCode'], isNull);
        expect(await act(owner, 'rename', 0, 'Changed'), 'denied');
        expect(await act(owner, 'performance'), 'denied');
        final events = jsonDecode(await api.overview(owner)) as List;
        expect(events.firstWhere((e) => e['id'] == id)['status'], 'Completed');
        expect((await read())['performance'], done['performance']);
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
