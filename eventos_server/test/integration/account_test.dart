import 'package:serverpod_auth_idp_server/core.dart';
import 'package:serverpod_auth_idp_server/providers/email.dart';
import 'package:test/test.dart';
import 'test_tools/serverpod_test_tools.dart';

void main() {
  withServerpod('Accounts', (sessions, endpoints) {
    String? delivered;
    setUpAll(() async {
      final session = sessions.build();
      session.serverpod.initializeAuthServices(
        tokenManagerBuilders: [JwtConfigFromPasswords()],
        identityProviderBuilders: [
          EmailIdpConfigFromPasswords(
            sendOtpLoginVerificationCode:
                (
                  session, {
                  required email,
                  required otpLoginRequestId,
                  required verificationCode,
                  required transaction,
                }) {
                  delivered = verificationCode;
                },
          ),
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
      'linking requires a valid one-time proof and preserves the original user',
      () async {
        final session = sessions.build();
        const email = 'existing@example.org';
        final services = AuthServices.instance;
        final user = await services.authUsers.create(session);
        await services.emailIdp.admin.createEmailAuthentication(
          session,
          authUserId: user.id,
          email: email,
          password: null,
        );
        await session.close();
        final request = await api.startLink(sessions, email);
        expect(request, isNotNull);
        expect(delivered, isNotNull);
        Future<bool> link(String code) => api.register(
          sessions,
          'Existing User',
          'legacy',
          email,
          pass,
          pass,
          request,
          code,
        );
        expect(await link('wrong'), false);
        expect(await link(delivered!), true);
        expect(await link(delivered!), false);
        expect(
          (await api.login(sessions, 'legacy', pass))?.authUserId,
          user.id,
        );
      },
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
