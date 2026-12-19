import 'package:serverpod/serverpod.dart';
import 'package:serverpod_auth_idp_server/core.dart';
import 'package:serverpod_auth_idp_server/providers/email.dart';
import '../generated/handle.dart';
import '../limits.dart';
import 'policy.dart';

/// Only the identity provider handles passwords and issues sessions.
/// Reserved addresses never receive mail. Contact addresses are unverified.
class AccountEndpoint extends Endpoint {
  EmailIdp get _provider => AuthServices.instance.emailIdp;

  Future<bool> _allow(Session session, String kind, int limit) => permit(
    session,
    '$kind/${session.request?.connectionInfo.remote.address}',
    limit,
  );

  Future<AuthSuccess?> login(
    Session session,
    String username,
    String password,
  ) async {
    if (username.length > 254 ||
        password.length > 1024 ||
        !await _allow(session, 'login', 30)) {
      return null;
    }
    final key = username.trim().toLowerCase();
    final handle = await Handle.db.findFirstRow(
      session,
      where: (t) => t.username.equals(key),
    );
    final address =
        handle?.loginAddress ??
        (key.contains('@') && !key.endsWith('.invalid')
            ? key
            : 'unknown@eventos.invalid');
    try {
      return await _provider.login(session, email: address, password: password);
    } on EmailAccountLoginException {
      return null;
    }
  }

  Future<UuidValue?> startLink(Session session, String email) async {
    final address = email.trim().toLowerCase();
    if (address.endsWith('.invalid') ||
        address.length > 254 ||
        !await _allow(session, 'link', 5)) {
      return null;
    }
    return _provider.startOtpLogin(session, email: address);
  }

  Future<bool> register(
    Session session,
    String fullName,
    String username,
    String email,
    String password,
    String confirmation,
    UuidValue? linkRequest,
    String code,
  ) async {
    if (invalidRegistration(
              fullName,
              username,
              email,
              password,
              confirmation,
            ) !=
            null ||
        !await _allow(session, 'register', 8)) {
      return false;
    }
    final key = username.trim().toLowerCase();
    final contact = email.trim().toLowerCase();
    final services = AuthServices.instance;
    try {
      AuthSuccess? proof;
      if (linkRequest != null) {
        final verified = await _provider.verifyOtpLoginCode(
          session,
          otpLoginRequestId: linkRequest,
          verificationCode: code,
        );
        if (!verified.accountExists) return false;
        proof = await _provider.finishOtpLogin(
          session,
          otpLoginToken: verified.token,
        );
      }
      return await session.db.transaction((tx) async {
        final id =
            proof?.authUserId ??
            (await services.authUsers.create(session, transaction: tx)).id;
        final address = proof == null ? '$id@eventos.invalid' : contact;
        if (proof != null) {
          final account = await _provider.admin.findAccount(
            session,
            email: address,
            transaction: tx,
          );
          if (account == null ||
              account.authUserId != id ||
              account.hasPassword) {
            return false;
          }
        }
        await Handle.db.insertRow(
          session,
          Handle(
            username: key,
            account: id.toString(),
            loginAddress: address,
            fullName: fullName.trim(),
            contact: contact.isEmpty ? null : contact,
          ),
          transaction: tx,
        );
        if (proof == null) {
          await _provider.admin.createEmailAuthentication(
            session,
            authUserId: id,
            email: address,
            password: password,
            transaction: tx,
          );
        } else {
          await _provider.admin.setPassword(
            session,
            email: address,
            password: password,
            transaction: tx,
          );
        }
        return true;
      });
    } on Exception {
      // Keep conflicts, failed proofs and collisions indistinguishable.
      return false;
    }
  }

  Future<bool> requestReset(Session session, String identifier) async {
    // No verified delivery provider. Never send to Handle.contact.
    await _allow(session, 'reset', 4);
    return false;
  }
}
