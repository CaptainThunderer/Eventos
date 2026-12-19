import 'dart:convert';
import 'dart:io';
import 'recovery.dart';

/// The workflow may request a replan, never supply slots or authorize a commit.
Future<String?> dispatch(Data event, {String? url, String? secret}) async {
  url ??= Platform.environment['EVENTOS_N8N_URL'];
  secret ??= Platform.environment['EVENTOS_N8N_KEY'];
  if (url == null || secret == null || secret.isEmpty) return null;
  final client = HttpClient();
  Future<String?> send() async {
    final uri = Uri.parse(url!);
    if (uri.scheme != 'https' &&
        !['localhost', '127.0.0.1', '::1'].contains(uri.host)) {
      return null;
    }
    final request = await client.postUrl(uri);
    request.followRedirects = false;
    request.headers.contentType = ContentType.json;
    request.headers.set('X-Eventos-Key', secret!);
    request.add(utf8.encode(jsonEncode(event)));
    final response = await request.close();
    if (response.statusCode != 200) return null;
    final result = jsonDecode(await utf8.decoder.bind(response).join());
    if (result['eventId'] != event['eventId'] ||
        result['version'] != event['version']) {
      return null;
    }
    if (event['operationId'] != null &&
        result['operationId'] != event['operationId']) {
      return null;
    }
    return result['action'] as String?;
  }

  try {
    return await send().timeout(
      Duration(seconds: event['kind'] == 'email_approved' ? 10 : 2),
    );
  } catch (_) {
    return null;
  } finally {
    client.close(force: true);
  }
}
