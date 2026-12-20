import 'dart:io';
import 'package:eventos_server/src/adviser.dart';

Future<void> main() async {
  final key = Platform.environment['SERVERPOD_PASSWORD_geminiApiKey'];
  for (final review in [false, true]) {
    final watch = Stopwatch()..start();
    final response = await interpret(
      {
        'review': review,
        'selected': 1,
        'incidentFacts': [
          {
            'id': 0,
            'scope': 'Equipment',
            'note': 'East switch lost uplink',
            'from': 10000,
            'until': 910000,
          },
          {
            'id': 1,
            'scope': 'Equipment',
            'note':
                'All lobby tablets lost their route through the east switch for fifteen minutes as the backup generator took over.',
            'from': 12000,
            'until': 912000,
          },
        ],
        'eligible': [0],
        'affected': [2],
        'completed': review ? 3 : 1,
        'total': 3,
        'feasible': !review,
      },
      apiKey: key,
      failure: stdout.writeln,
    );
    stdout.writeln(
      '$geminiModel review=$review ${watch.elapsedMilliseconds}ms ${geminiStatus(key)} validated=${response != null} category=${response?["category"]} related=${response?["related"]}',
    );
    if (response == null) {
      exitCode = 1;
      break;
    }
  }
}
