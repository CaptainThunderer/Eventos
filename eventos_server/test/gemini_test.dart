import 'dart:convert';
import 'package:eventos_server/src/adviser.dart';
import 'package:test/test.dart';

void main() {
  test('Gemini accepts only complete, validated structured results', () async {
    final facts = {
      'activity': 0,
      'resources': ['room'],
      'from': 1,
      'until': 2,
      'choices': [2],
    };
    final output = {
      'activity': 0,
      'resource': 'room',
      'from': 1,
      'until': 2,
      'candidate': 2,
      'explanation': 'Later',
      'recommendation': 'Buffer',
    };
    final config = geminiRequest(facts)['generationConfig'];
    expect(config['responseJsonSchema']['additionalProperties'], false);
    expect(config['responseMimeType'], 'application/json');
    dynamic result(String finish) => geminiResult({
      'candidates': [
        {
          'finishReason': finish,
          'content': {
            'parts': [
              {'text': jsonEncode(output)},
            ],
          },
        },
      ],
    }, facts);
    expect(result('STOP'), output);
    expect(result('MAX_TOKENS'), isNull);
    output['candidate'] = 0;
    expect(result('STOP'), isNull);
    expect(await interpret(facts, apiKey: null), isNull);
    expect(
      geminiRequest(
        facts,
        review: true,
      )['generationConfig']['responseJsonSchema']['required'],
      ['focus', 'recommendation', 'style'],
    );
  });
}
