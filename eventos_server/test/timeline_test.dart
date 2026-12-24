import 'dart:convert';
import 'package:eventos_server/src/recovery.dart';
import 'package:eventos_server/src/adviser.dart';
import 'package:test/test.dart';

void main() {
  test(
    'mid-match equipment outage preserves actual segments and completed matches',
    () {
      final r = Recovery.setup('Finals', ['A'], minute, flexible: true);
      final setup = Timeline(r, 0);
      for (final i in [0, 1]) {
        expect(
          setup.apply(
            'activity',
            i,
            {
              'title': 'Round $i',
              'minutes': 20,
              'staff': [0],
              'venue': 'Arena',
              'equipment': 'Network',
              'start': (1 + i * 20) * minute,
              'fixed': false,
              'requires': i == 1 ? [0] : [],
            },
            'org',
            true,
          ),
          'ok',
        );
      }
      String run(int n, String op, int i, [Data? x]) =>
          Timeline(r, n * minute).apply(op, i, x ?? {}, 'org', true);
      expect(run(1, 'begin', 0), 'ok');
      expect(run(20, 'complete', 0), 'ok');
      final historical = jsonEncode(setup.jobs.first);
      expect(run(21, 'begin', 1), 'ok');
      expect(
        run(25, 'outage', 0, {
          'scope': 'Equipment',
          'target': 'Network',
          'preset': 'open',
          'note': 'lost signal',
        }),
        'ok',
      );
      expect(run(26, 'complete', 1), 'invalid');
      expect(run(26, 'pause', 1), 'ok');
      expect(run(27, 'plan', 0), 'ok');
      expect(r.phase, 'intervention');
      expect(run(28, 'resolve', 0), 'ok');
      expect(run(28, 'plan', 0), 'ok');
      expect(run(29, 'publish', 0, {'reason': 'Contacted staff'}), 'ok');
      expect(setup.jobs.last['remainingMs'], 16 * minute);
      expect(setup.jobs.last['segments'].single['started'], 21 * minute);
      expect(jsonEncode(setup.jobs.first), historical);
      expect(run(33, 'begin', 1), 'ok');
      expect(run(49, 'complete', 1), 'ok');
      expect(run(50, 'close', 0), 'ok');
    },
  );
  test(
    'reject unrelated IDs, fabricated time and infeasible AI strategies',
    () {
      final facts = <String, dynamic>{
        'selected': 0,
        'incidentFacts': [
          {'id': 0, 'note': 'link down'},
        ],
        'eligible': [],
        'affected': [1],
        'feasible': false,
      };
      final answer = <String, dynamic>{
        'evidenceId': 0,
        'timePhrase': '',
        'activity': 1,
        'category': 'network',
        'ambiguity': 'duration',
        'severity': 3,
        'strategy': 'wait',
        'impact': 'delay',
        'related': -1,
        'prevention': 'backup link',
        'hypothesis': 'unknown',
      };
      expect(validateIntelligence(answer, facts), isNotNull);
      for (final item in [
        {'activity': 2},
        {'timePhrase': 'one hour'},
        {'related': 2},
        {'strategy': 'reschedule'},
      ]) {
        expect(validateIntelligence({...answer, ...item}, facts), isNull);
      }
    },
  );
}
