import 'package:test/test.dart';
import 'package:eventos_server/src/adviser.dart';
import 'package:eventos_server/src/lifecycle.dart';
import 'package:eventos_server/src/recovery.dart';

void main() {
  test(
    'review can rank observed facts without adding claims or leaking notes',
    () {
      final r = Recovery.setup('Final', ['A', 'B'], 10000000);
      final facts = reviewEvidence({...r.summarize(1), 'note': 'private'});
      expect(facts.containsKey('note'), false);
      final answer = {
        'focus': 'completion',
        'recommendation': 0,
        'style': 'brief',
      };
      expect(validateReview(answer, facts)!['finding'], contains('0 of 2'));
      expect(validateReview({...answer, 'cause': 'fiction'}, facts), isNull);
      expect(validateReview({...answer, 'recommendation': 30}, facts), isNull);
      expect(validateReview({...answer, 'style': 'secret'}, facts), isNull);
    },
  );
  test(
    'untrusted AI can only recommend validated options and known resources',
    () {
      final r = Recovery.setup('Demo', ['A', 'B'], 10000000);
      final facts = evidence(r, {
        'index': 0,
        'slot': 0,
        'until': 1,
        'note': 'Room closed for setup',
      }, 1);
      final output = {
        'activity': 0,
        'resource': 'room',
        'from': 0,
        'until': 1,
        'candidate': 2,
        'explanation': 'Wait for setup',
        'recommendation': 'Allow a buffer',
      };
      expect(validateAdvice(output, facts), isNotNull);
      for (final change in [
        {'activity': 1},
        {'resource': 'other hall'},
        {'candidate': 0},
        {'candidate': 1},
        {'execute': 'commit'},
        {'until': 99},
      ]) {
        expect(validateAdvice({...output, ...change}, facts), isNull);
      }
      expect(r.version, 0);
      expect(r.people.first['blocked'], isEmpty);
    },
  );
  test(
    'provider retry is bounded, stable and never exposes private incident notes',
    () async {
      final r = Recovery.setup('Demo', ['A', 'B'], 10000000);
      r.state['clientEmail'] = 'client@example.invalid';
      r.state['incidents'].add({'note': 'PRIVATE'});
      final payload = operationEvent(r, 1, {
        'kind': 'email_approved',
        'at': 1,
        'version': 0,
      })!;
      expect(payload.toString(), isNot(contains('PRIVATE')));
      final attempts = <String>[];
      final result = await orchestrate(
        payload,
        send: (e) async {
          attempts.add(e['operationId']);
          return null;
        },
      );
      expect(result, 'failed');
      expect(attempts, hasLength(2));
      expect(attempts.toSet(), hasLength(1));
      expect(await orchestrate(payload, send: (e) async => 'commit'), 'failed');
    },
  );
}
