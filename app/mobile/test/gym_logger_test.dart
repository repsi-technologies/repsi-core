import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/personal/views/activity_logger_view.dart';

import 'support/fake_personal.dart';

Map<String, dynamic> _prev() => {
      'found': true, 'performed_on': '2026-12-20', 'best_weight_kg': 62.5, 'best_reps': 8, 'total_volume_kg': 1000,
      'sets': [
        {'weight_kg': 40, 'reps': 12, 'set_type': 'warmup'},
        {'weight_kg': 60, 'reps': 8, 'set_type': 'working'},
        {'weight_kg': 60, 'reps': 8, 'set_type': 'working'},
        {'weight_kg': 62.5, 'reps': 6, 'set_type': 'working'},
      ],
    };

void main() {
  // The Save button spins behind the "complete" dialog, so step time instead of settling.
  Future<void> step(WidgetTester t) async {
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
  }

  Future<void> save(WidgetTester t) async {
    await t.scrollUntilVisible(find.text('Finish & Save Workout'), 300, scrollable: find.byType(Scrollable).first);
    await t.tap(find.text('Finish & Save Workout'));
    await step(t);
  }

  testWidgets('sets start unticked with last time filled in, and only ticked sets are saved', (tester) async {
    final repo = FakePersonalRepo()..previous['barbell squat'] = _prev();
    await pumpPersonal(tester, const ActivityLoggerView(), repo);
    await tester.pumpAndSettle();
    expect(find.text('Last time (20 Dec): 40 kg × 12, 60 kg × 8, 60 kg × 8, 62.5 kg × 6'), findsOneWidget);
    expect(find.byTooltip('Set done'), findsNothing);
    expect(find.widgetWithText(TextField, '62.5'), findsOneWidget);
    await tester.ensureVisible(find.byTooltip('Tick set 2 as done'));
    await tester.tap(find.byTooltip('Tick set 2 as done'));
    await tester.pump();
    await save(tester);
    final sets = repo.activities.single['sets'] as List;
    expect(sets, hasLength(1));
    expect(sets.single, containsPair('weight_kg', 60.0));
    expect(sets.single, containsPair('completed', true));
  });

  testWidgets('saving with nothing ticked asks first', (tester) async {
    final repo = FakePersonalRepo()..previous['barbell squat'] = _prev();
    await pumpPersonal(tester, const ActivityLoggerView(), repo);
    await tester.pumpAndSettle();
    await save(tester);
    expect(find.text('No sets ticked'), findsOneWidget);
    await tester.tap(find.text('Go back'));
    await tester.pumpAndSettle();
    expect(repo.activities, isEmpty);
    await save(tester);
    await tester.tap(find.text('Yes, tick all'));
    await step(tester);
    expect(repo.activities.single['sets'], hasLength(4));
  });

  testWidgets('a set needs reps before it can be ticked, and typed numbers are never replaced', (tester) async {
    final repo = FakePersonalRepo();
    await pumpPersonal(tester, const ActivityLoggerView(), repo);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('Tick set 1 as done'));
    await tester.tap(find.byTooltip('Tick set 1 as done'));
    await tester.pump();
    expect(find.textContaining('Enter the reps first'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'kg').first, '77');
    repo.previous['bench press'] = _prev();
    await tester.enterText(find.widgetWithText(TextField, 'Barbell Squat'), 'Bench Press');
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, '77'), findsOneWidget);
    expect(find.widgetWithText(TextField, '12'), findsOneWidget); // empty reps still got last time's
  });

  testWidgets('a plan keeps its own sets and target weight', (tester) async {
    final repo = FakePersonalRepo()..previous['bench'] = _prev();
    await pumpPersonal(
        tester,
        const ActivityLoggerView(initialExercises: [
          {'name': 'Bench', 'sets': 2, 'reps': '8-12', 'target_weight_kg': 70}
        ]),
        repo);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, '70'), findsNWidgets(2));
    expect(find.widgetWithText(TextField, '8'), findsNWidgets(2));
    expect(find.byTooltip('Tick set 3 as done'), findsNothing);
  });
}
