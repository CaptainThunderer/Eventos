import 'dart:convert';
import 'package:eventos/client.dart';
import 'package:eventos/main.dart';
import 'package:eventos/print_theme.dart';
import 'package:eventos_client/eventos_client.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Client extends Fake implements Client {
  @override
  final _Api recovery = _Api();
}

class _Api extends Fake implements EndpointRecovery {
  @override
  Future<String> overview() async => '[]';
  @override
  Future<List<String>> organizations() async => [];
  bool flexible = false;
  bool owner = false;
  bool operations = false;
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
      if (flexible) ...{'activities': [], 'traces': [], 'applicants': []},
      'phase': operations ? 'scheduled' : 'open',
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
      'owner': owner,
      'incidents': [],
      'audit': [],
      'workload': [15, 15],
      'operationsEnabled': false,
      'communications': [],
      if (operations)
        'tasks': [
          for (int i = 0; i < 2; i++)
            {
              'index': i,
              'revision': 0,
              'title': 'Task $i',
              'minutes': 15,
              'staff': i,
              'staffName': 'Staff $i',
              'assigned': i == 0,
              'priority': 1,
              'first': 0,
              'last': 99,
              'fixed': i == 1,
              'requires': [],
              'dependencies': [],
              'options': [],
              'planned': 1900000000000,
              'due': 1900000900000,
              'status': 'ready',
            },
        ],
      'start': 1900000000000,
      'deadline': 1899999999999,
      'people': [
        {
          'name': 'Asha',
          'mine': true,
          'live': 0,
          'disrupted': !operations,
          'status': 'pending',
          'role': 'Participant',
          if (!operations) 'offer': 2,
        },
        if (operations)
          {
            'name': 'Bo',
            'role': 'Participant',
            'mine': false,
            'live': 1,
            'disrupted': false,
            'status': 'scheduled',
          },
      ],
    });
  }
}

void main() {
  final app = _Client();
  setUpAll(() {
    client = app;
  });
  setUp(() {
    app.recovery.flexible = false;
    app.recovery.owner = false;
    app.recovery.operations = false;
    app.recovery.calls.clear();
  });
  testWidgets(
    'organizer can discover scheduling, reporting and email without a recipient',
    (tester) async {
      app.recovery
        ..owner = true
        ..operations = true
        ..flexible = true;
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          theme: printTheme(),
          home: const Scaffold(body: Desk()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Join an event'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '17/private');
      await tester.tap(find.text('Join event'));
      await tester.pumpAndSettle();
      expect(find.text('Report Disruption'), findsOneWidget);
      await tester.tap(find.text('Add activity'));
      await tester.pumpAndSettle();
      expect(find.text('Duration in minutes'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Report Disruption'));
      await tester.pumpAndSettle();
      expect(find.text('Next 15 minutes'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Report'));
      await tester.pumpAndSettle();
      expect(find.text('Edit preference'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('INCIDENT INTELLIGENCE'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('INCIDENT INTELLIGENCE'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );
  for (final size in [
    const Size(390, 844),
    const Size(768, 1024),
    const Size(1280, 800),
    const Size(1440, 900),
    const Size(1920, 1080),
  ]) {
    testWidgets('Host, scroll, navigate, open tasks at $size', (tester) async {
      app.recovery
        ..owner = true
        ..operations = true;
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          theme: printTheme(),
          home: const Scaffold(body: Desk()),
        ),
      );
      await tester.pumpAndSettle();
      Finder nav(String text) =>
          size.width == 768 ? find.byTooltip(text) : find.text(text);
      await tester.tap(nav('Host an event'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller!.text,
        isEmpty,
      );
      await tester.ensureVisible(find.text('Create schedule'));
      await tester.pumpAndSettle();
      expect(find.text('Create schedule').hitTestable(), findsOneWidget);
      await tester.tap(nav('Join an event'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '17/private');
      await tester.tap(find.text('Join event'));
      await tester.pumpAndSettle();
      expect(find.text('Task 0'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
  for (final owner in [true, false]) {
    testWidgets(
      owner
          ? 'organizer edits protected activity and opens reporting'
          : 'staff phone shows only assigned actions',
      (tester) async {
        app.recovery
          ..owner = owner
          ..operations = true;

        await tester.binding.setSurfaceSize(
          owner ? const Size(1200, 850) : const Size(360, 740),
        );
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(
          MaterialApp(
            theme: printTheme(),
            home: const Scaffold(body: Desk()),
          ),
        );
        await tester.tap(find.text('Join an event'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).first, '17/private');
        await tester.tap(find.text('Join event'));
        await tester.pumpAndSettle();
        expect(find.text('Task 0'), findsOneWidget);
        if (owner) {
          expect(find.text('Task 1'), findsOneWidget);
          await tester.tap(find.byTooltip('Edit task').last);
          await tester.pumpAndSettle();
          expect(find.text('Lock official time'), findsOneWidget);
          await tester.tap(find.text('Cancel'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Report'));
          await tester.pumpAndSettle();
          expect(find.text('Generate report'), findsOneWidget);
        } else {
          expect(find.text('Task 1'), findsNothing);
          expect(find.byTooltip('Edit task'), findsNothing);
          await tester.ensureVisible(find.text('Start task'));
          await tester.tap(find.text('Start task'));
          await tester.pumpAndSettle();
          expect(app.recovery.calls.last, (17, 'startTask', 1, 0));
        }
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'report preserves the proposed slot and shows organizer review',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 740));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Desk())));
      await tester.tap(find.text('Join an event'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '17/private');
      await tester.tap(find.text('Join event'));
      await tester.pumpAndSettle();
      expect(find.text('Approve & circulate'), findsNothing);
      expect(find.text('Acknowledge assignment'), findsOneWidget);
      await tester.ensureVisible(find.text('Report scheduling conflict'));
      await tester.pumpAndSettle();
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
