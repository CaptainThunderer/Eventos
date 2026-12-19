import 'dart:convert';
import 'package:eventos/client.dart';
import 'package:eventos/main.dart';
import 'package:eventos_client/eventos_client.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Client extends Fake implements Client {
  @override
  final _Api recovery = _Api();
}

class _Api extends Fake implements EndpointRecovery {
  final calls = <(int, String, int, int)>[];
  @override
  Future<String> update(
    int id,
    String action,
    int version,
    int index,
    String detail,
  ) async {
    calls.add((id, action, version, index));
    final reported = action == 'report';
    return jsonEncode({
      'name': 'Finals',
      'phase': 'open',
      'horizon': 6,
      'official': 0,
      'expertPolicy': false,
      'reports': [
        if (reported)
          {
            'status': 'review',
            'revision': 1,
            'index': 0,
            'role': 'Participant',
            'target': 'proposal',
            'category': 'Other',
            'from': 2,
            'to': 3,
            'slot': 2,
            'note': '',
            'due': 1899999999999,
          },
      ],
      'version': 1,
      'owner': false,
      'start': 1900000000000,
      'deadline': 1899999999999,
      'people': [
        {
          'name': 'Asha',
          'mine': true,
          'live': 0,
          'disrupted': true,
          'status': 'pending',
          'role': 'Participant',
          'offer': 2,
        },
      ],
    });
  }
}

void main() {
  testWidgets(
    'report preserves the proposed slot and shows organizer review',
    (tester) async {
      final app = _Client();
      client = app;
      await tester.binding.setSurfaceSize(const Size(360, 740));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Desk())));
      await tester.enterText(find.byType(TextField).first, '17/private');
      await tester.tap(find.text('Open event'));
      await tester.pumpAndSettle();
      expect(find.text('Approve & circulate'), findsNothing);
      expect(find.text('Acknowledge assignment'), findsOneWidget);
      await tester.tap(find.text('Report scheduling conflict'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Submit report'));
      await tester.pumpAndSettle();
      expect(app.recovery.calls.last, (17, 'report', 1, 0));
      expect(find.textContaining('Disrupted'), findsOneWidget);
      expect(find.textContaining('CONFLICT UNDER REVIEW'), findsOneWidget);
      expect(find.textContaining('Proposed recovery'), findsOneWidget);
      expect(find.text('Reject time'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
