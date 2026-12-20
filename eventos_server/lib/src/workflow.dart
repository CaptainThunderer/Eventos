import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'recovery.dart';

/// Bind the two destinations and their shared credential together. A legacy
/// environment override must never send a passwords.yaml key to a different URL.
class WorkflowHooks {
  final String? _recovery;
  final String? _operations;
  final String? _key;

  WorkflowHooks._(this._recovery, this._operations, this._key);

  factory WorkflowHooks.fromPasswords(
    String? Function(String) lookup, {
    Map<String, String>? environment,
  }) {
    const recovery = 'EVENTOS_N8N_URL';
    const operations = 'EVENTOS_OPERATIONS_URL';
    const key = 'EVENTOS_N8N_KEY';
    final env = environment ?? Platform.environment;
    final legacy = [recovery, operations, key].any(env.containsKey);
    String? setting(String name) => (legacy ? env[name] : lookup(name))?.trim();
    return WorkflowHooks._(
      setting(recovery),
      setting(operations),
      setting(key),
    );
  }

  bool get recoveryEnabled =>
      _key?.isNotEmpty == true && _destination(_recovery) != null;
  bool get operationsEnabled =>
      _key?.isNotEmpty == true && _destination(_operations) != null;

  Future<String?> recovery(Data event) =>
      dispatch(event, url: _recovery, secret: _key);
  String? operationFailure;
  Future<String?> operation(Data event) async {
    operationFailure = null;
    try {
      final reply = await _post(
        event,
        _operations,
        _key,
        onFailure: (reason) => operationFailure = reason,
      );
      if (reply == 'permanent_failure') {
        operationFailure = 'Email provider declined the request';
      }
      return reply;
    } on _Rejected {
      operationFailure ??= 'Response rejected · invalid or mismatched decision';
      // A non-null failure stops the operations retry loop.
      return 'failed';
    }
  }
}

Uri? _destination(String? url) {
  final uri = Uri.tryParse(url ?? '');
  if (uri == null ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      uri.hasFragment) {
    return null;
  }
  if (uri.scheme == 'https') return uri;
  if (uri.scheme == 'http' &&
      ['localhost', '127.0.0.1', '::1'].contains(uri.host)) {
    return uri;
  }
  return null;
}

class _Rejected implements Exception {}

/// Recovery has one attempt. Only a matching decision can direct a local replan.
Future<String?> dispatch(
  Data event, {
  required String? url,
  required String? secret,
}) async {
  try {
    return await _post(event, url, secret);
  } on _Rejected {
    return null;
  }
}

Future<String?> _post(
  Data event,
  String? url,
  String? secret, {
  void Function(String)? onFailure,
}) async {
  final uri = _destination(url);
  if (uri == null || secret == null || secret.isEmpty) throw _Rejected();
  final client = HttpClient();
  Future<String?> send() async {
    final request = await client.postUrl(uri);
    request.followRedirects = false;
    request.headers.contentType = ContentType.json;
    request.headers.set('X-Eventos-Key', secret);
    request.add(utf8.encode(jsonEncode(event)));
    final response = await request.close();
    final status = response.statusCode;
    if (status != 200) {
      onFailure?.call(
        'Operations HTTP $status${status == 401 || status == 403
            ? " · verify webhook authentication"
            : status == 404
            ? " · verify workflow publication"
            : ""}',
      );
    }
    if (status == 408 || status == 429 || status >= 500) return null;
    if (status != 200) throw _Rejected();
    final bytes = <int>[];
    await for (final chunk in response) {
      if (bytes.length + chunk.length > 16384) throw _Rejected();
      bytes.addAll(chunk);
    }
    final result = jsonDecode(utf8.decode(bytes));
    if (result is! Data ||
        result['eventId'] is! int ||
        result['version'] is! int ||
        result['eventId'] != event['eventId'] ||
        result['version'] != event['version'] ||
        result['operationId'] != event['operationId'] ||
        (event['operationId'] == null &&
            (result['index'] != event['index'] ||
                result['reportId'] != event['reportId']))) {
      throw _Rejected();
    }
    final action = result['action'];
    if (action == null &&
        event['kind'] == 'email_approved' &&
        result.containsKey('action')) {
      return null;
    }
    if (action is! String || action.isEmpty) throw _Rejected();
    return action;
  }

  try {
    return await send().timeout(
      Duration(
        seconds: switch (event['kind']) {
          'email_approved' => 10,
          'replanning_required' || 'human_intervention_required' => 5,
          _ => 2,
        },
      ),
    );
  } on TimeoutException {
    onFailure?.call('Operations timed out');
    return null;
  } on IOException {
    onFailure?.call('Operations network unavailable');
    return null;
  } on FormatException {
    throw _Rejected();
  } on ArgumentError {
    throw _Rejected();
  } finally {
    client.close(force: true);
  }
}
