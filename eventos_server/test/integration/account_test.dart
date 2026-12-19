import 'package:serverpod_auth_idp_server/core.dart';
import 'package:serverpod_auth_idp_server/providers/email.dart';
import 'package:test/test.dart';
import 'test_tools/serverpod_test_tools.dart';

void main() {
  withServerpod('Accounts', (sessions, endpoints) {
    setUpAll(() async {
      final session = sessions.build();
      session.serverpod.initializeAuthServices(
        tokenManagerBuilders: [JwtConfigFromPasswords()],
        identityProviderBuilders: [
          ServerpodCloudEmailIdpConfig(appDisplayName: 'EVENTOS'),
        ],
      );
      await session.close();
    });
    const pass = 'open a spare door!';
    final api = endpoints.account;
    Future<bool> signUp(
      String name, [
      String password = pass,
      String confirmation = pass,
    ]) => api.register(
      sessions,
      'Test User',
      name,
      'test@example.org',
      password,
      confirmation,
      null,
      '',
    );
    test(
      'atomic normalized registration, password authentication and scoped access',
      () async {
        expect(await signUp('short', 'abc', 'abc'), false);
        expect(await signUp('weak', 'password1234', 'password1234'), false);
        expect(await signUp('mismatch', pass, 'other'), false);
        final outcomes = await Future.wait([
          signUp('Test_user'),
          signUp('  TEST_user '),
        ]);
        expect(outcomes.where((v) => v), hasLength(1));
        expect(await api.login(sessions, 'test_user', 'incorrect'), isNull);
        expect(await api.login(sessions, 'nobody', pass), isNull);
        expect(await api.login(sessions, 'test@example.org', pass), isNull);
        final success = await api.login(sessions, 'Test_User', pass);
        expect(success, isNotNull);
        final logged = sessions.copyWith(
          authentication: AuthenticationOverride.authenticationInfo(
            success!.authUserId.toString(),
            {},
          ),
        );
        expect(await endpoints.recovery.overview(logged), '[]');
        expect(await api.requestReset(sessions, 'test_user'), false);
        expect(await api.requestReset(sessions, 'nobody'), false);
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
