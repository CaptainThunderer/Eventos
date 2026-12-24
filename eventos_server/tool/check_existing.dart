import 'dart:convert';
import 'dart:io';
import 'package:eventos_server/src/recovery.dart';

/// Reads one JSON event per line from a read-only export. Never echo contents.
Future<void> main() async {
  var count = 0, failed = 0;
  await for (final line
      in stdin.transform(utf8.decoder).transform(const LineSplitter())) {
    if (line.trim().isEmpty) continue;
    try {
      final r = Recovery(jsonDecode(line));
      final now = DateTime.now().millisecondsSinceEpoch;
      final view = r.state['activities'] == null
          ? r.view('read-only-check', true, now)
          : Timeline(r, now).view('read-only-check', true);
      if (view['people'].length != r.people.length ||
          view['version'] != r.version) {
        throw const FormatException();
      }
      jsonEncode(view);
      count++;
    } catch (_) {
      failed++;
    }
  }
  stdout.writeln('Readable event views $count, failed $failed');
  if (failed > 0 || count == 0) exitCode = 1;
}
