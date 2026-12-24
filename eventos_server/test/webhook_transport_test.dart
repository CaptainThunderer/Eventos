import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:eventos_server/src/lifecycle.dart';
import 'package:eventos_server/src/recovery.dart';
import 'package:eventos_server/src/workflow.dart';
import 'package:test/test.dart';

void main() {
  const operation = <String, dynamic>{
    'eventId': 19,
    'version': 1,
    'kind': 'incident_reported',
    'index': 0,
    'at': 123,
    'operationId': '19-1-incident_reported-123-0',
    'impact': [1],
  };
  const constraint = <String, dynamic>{
    'eventId': 19,
    'version': 1,
    'kind': 'authorized_constraint',
    'index': 1,
  };
  late HttpServer server;
  late WorkflowHooks hooks;
  late Map<String, String> settings;
  late FutureOr<void> Function(HttpRequest, Data) respond;
  final requests = <Data>[];
  setUp(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final base = 'http://127.0.0.1:${server.port}';
    settings = {
      'EVENTOS_N8N_URL': '$base/recovery',
      'EVENTOS_OPERATIONS_URL': '$base/operations',
      'EVENTOS_N8N_KEY': 'test-only',
    };
    hooks = WorkflowHooks.fromPasswords((k) => settings[k], environment: {});
    requests.clear();
    server.listen((req) async {
      expect(req.method, 'POST');
      expect(req.headers.value('X-Eventos-Key'), 'test-only');
      expect(req.headers.contentType?.mimeType, 'application/json');
      final payload = jsonDecode(await utf8.decoder.bind(req).join()) as Data;
      expect(
        req.uri.path,
        payload.containsKey('operationId') ? '/operations' : '/recovery',
      );
      requests.add(payload);
      await respond(req, payload);
      await req.response.close();
    });
  });
  tearDown(() async {
    await server.close(force: true);
  });
  Future<String> run() => orchestrate(operation, send: hooks.operation);
  test(
    'configuration never mixes a partial environment override with stored credentials',
    () {
      final incomplete = WorkflowHooks.fromPasswords(
        (k) => settings[k],
        environment: {'EVENTOS_N8N_URL': 'https://other.invalid'},
      );
      expect(incomplete.recoveryEnabled, isFalse);
      expect(incomplete.operationsEnabled, isFalse);
      for (final url in [
        'http://example.org',
        'file:///tmp/data',
        'https://user@example.org',
        'https://',
      ]) {
        settings['EVENTOS_N8N_URL'] = url;
        expect(
          WorkflowHooks.fromPasswords(
            (k) => settings[k],
            environment: {},
          ).recoveryEnabled,
          isFalse,
        );
      }
    },
  );
  test(
    'transient errors retry once with the same operation ID and payload',
    () async {
      respond = (req, payload) {
        if (requests.length == 1) {
          req.response.statusCode = 503;
          return;
        }
        req.response.write(
          jsonEncode({...payload, 'action': 'request_review'}),
        );
      };
      expect(await run(), 'request_review');
      expect(requests, [operation, operation]);
      requests.clear();
      respond = (req, _) {
        req.response.statusCode = 429;
      };
      expect(await run(), 'failed');
      expect(requests, [operation, operation]);
    },
  );
  test(
    'auth errors, missing routes and redirects are not retried or followed',
    () async {
      for (final status in [401, 403, 404, 307]) {
        requests.clear();
        respond = (req, _) {
          req.response.statusCode = status;
          req.response.headers.set('location', '/wrong');
        };
        expect(await run(), 'failed');
        expect(requests, hasLength(1));
      }
    },
  );
  test(
    'reject stale, malformed, oversized and unexpected operations replies',
    () async {
      final ok = {...operation, 'action': 'request_review'};
      for (final reply in [
        'bad json',
        '{}',
        'x' * 17000,
        for (final mismatch in [
          {'eventId': 21},
          {'version': 2},
          {'operationId': 'different'},
          {'action': 'commit'},
          {'action': null},
        ])
          jsonEncode({...ok, ...mismatch}),
      ]) {
        requests.clear();
        respond = (req, _) => req.response.write(reply);
        expect(await run(), 'failed');
        expect(requests, hasLength(1));
      }
    },
  );
  test('require the exact recovery assignment and revision', () async {
    for (final index in [0, 1]) {
      respond = (req, payload) => req.response.write(
        jsonEncode({...payload, 'index': index, 'action': 'replan'}),
      );
      expect(await hooks.recovery(constraint), index == 1 ? 'replan' : null);
    }
  });
  test('a different report cannot authorize recovery', () async {
    respond = (req, payload) => req.response.write(
      jsonEncode({...payload, 'reportId': 4, 'action': 'replan'}),
    );
    expect(await hooks.recovery({...constraint, 'reportId': 3}), isNull);
  });
  test('a stalled operation retries once with the same payload', () async {
    final release = Completer<void>();
    respond = (req, payload) async {
      if (requests.length == 1) {
        await release.future;
        return;
      }
      req.response.write(jsonEncode({...payload, 'action': 'request_review'}));
    };
    try {
      expect(await run(), 'request_review');
      expect(requests, [operation, operation]);
    } finally {
      release.complete();
    }
  });
  test(
    'a stalled recovery request ends after two seconds without retry',
    () async {
      final release = Completer<void>();
      respond = (_, _) => release.future;
      final elapsed = Stopwatch()..start();
      try {
        expect(await hooks.recovery(constraint), isNull);
        expect(elapsed.elapsedMilliseconds, inInclusiveRange(1850, 4500));
        expect(requests, hasLength(1));
      } finally {
        release.complete();
      }
    },
  );
}
