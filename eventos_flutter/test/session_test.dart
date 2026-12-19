import 'dart:io';
import 'package:eventos_client/eventos_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:serverpod_auth_idp_flutter/serverpod_auth_idp_flutter.dart';

class _Storage implements ClientAuthSuccessStorage {
  AuthSuccess? current;
  @override
  Future<AuthSuccess?> get() async => current;
  @override
  Future<void> set(AuthSuccess? data) async {
    current = data;
  }
}

void main() {
  test(
    'session manager restores a session and clears storage on device logout',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      final calls = <String>[];
      server.listen((request) async {
        calls.add(request.uri.path);
        await request.drain<void>();
        request.response.headers.contentType = ContentType.json;
        request.response.write(
          request.uri.path.endsWith('isSignedIn') ? 'true' : 'null',
        );
        await request.response.close();
      });
      final store = _Storage();
      Client newClient() =>
          Client('http://127.0.0.1:${server.port}/')
            ..authSessionManager = FlutterAuthSessionManager(storage: store);
      final first = newClient();
      await first.auth.updateSignedInUser(
        AuthSuccess(
          authStrategy: 'session',
          token: 'local-test',
          authUserId: UuidValue.fromString(
            'fe734936-95de-4e5f-980c-206343ec09aa',
          ),
          scopeNames: {},
        ),
      );
      final restored = newClient();
      await restored.auth.initialize();
      expect(restored.auth.isAuthenticated, isTrue);
      expect(await restored.auth.signOutDevice(), isTrue);
      expect(restored.auth.isAuthenticated, isFalse);
      expect(store.current, isNull);
      expect(calls.last, endsWith('signOutDevice'));
      first.close();
      restored.close();
    },
  );
}
