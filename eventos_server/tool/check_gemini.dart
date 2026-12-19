import 'dart:io';
import 'package:eventos_server/src/adviser.dart';

/// Opt-in live probe using invented activities only. Never print the response.
Future<void> main() async {
  final key = Platform.environment['SERVERPOD_PASSWORD_geminiApiKey'];
  if (key == null || key.isEmpty) {
    throw StateError('Missing server-side Gemini key');
  }
  final result = await interpret({
    'activity': 0,
    'from': 1,
    'until': 2,
    'description': 'Room unavailable during slot 1.',
    'resources': ['room', 'unknown'],
    'choices': [2],
  }, apiKey: key);
  if (result == null) {
    throw StateError('No validated Gemini candidate');
  }
  stdout.writeln(
    '$geminiModel returned a validated slot ${result["candidate"]}.',
  );
}
