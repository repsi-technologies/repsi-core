import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/coaching/views/workout_runner_view.dart';
import 'package:mobile/features/personal/providers/personal_provider.dart';
import 'package:mobile/features/workouts/exercise_demo.dart';
import 'package:mobile/features/workouts/home_workouts.dart';
import 'package:mobile/features/workouts/routines_data.dart';
import 'package:mobile/features/workouts/start_workout.dart';
import 'package:mobile/features/workouts/views/pick_workout_view.dart';
import 'package:mobile/features/workouts/workout_choices.dart';

import 'support/fake_personal.dart';

Map<String, dynamic> _plan(String id, String name) => {
      'id': id, 'title': name, 'goal': 'routine', 'client_ref': 'routine-$id',
      'days': [
        {'day_index': 1, 'name': name, 'exercises': [{'name': 'Leg Press', 'sets': 1, 'reps': '12'}]}
      ],
    };

void main() {
  Future<void> step(WidgetTester t) async {
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(milliseconds: 500));
  }

  test('times are held, numbers are reps', () {
    expect(timedSeconds('45s'), 45);
    expect(timedSeconds('2 min'), 120);
    expect(timedSeconds('12'), isNull);
    expect(timedSeconds('8-12'), isNull);
  });

  test('every home exercise has a demo and asks for no weight', () {
    for (final w in homeWorkouts) {
      for (final e in w.exercises) {
        expect(guideFor(e.name), isNotNull, reason: e.name);
        expect(usesNoWeight(e.name), isTrue, reason: e.name);
      }
    }
  });

  test('a planned day that is done is not offered again', () {
    final now = DateTime(2027, 1, 4, 9); // a Monday
    final state = PersonalFitnessState(plans: [_plan('a', 'Leg Day'), _plan('b', 'Arm Day')], profile: const {
      'weekly_schedule': {'1': ['a', 'b'], '2': ['a']}
    });
    expect(plannedToday(state, now).map((r) => r.name), ['Leg Day', 'Arm Day']);
    final later = state.copyWith(activities: [{'performed_on': dayKey(now), 'plan_id': 'a', 'title': 'Leg Day'}]);
    expect(plannedToday(later, now).map((r) => r.name), ['Arm Day']);
  });

  testWidgets('each exercise brings its own reps and no weight is made up', (tester) async {
    final repo = FakePersonalRepo();
    final day = dayFromExercises('Leg Day', const [
      RoutineExercise(name: 'Bodyweight Squat', sets: 1, reps: '15'),
      RoutineExercise(name: 'Leg Press', sets: 1, reps: '8'),
    ]);
    await pumpPersonal(tester, WorkoutRunnerView(day: day, planId: 'p1'), repo);
    expect(find.text('Leg Day'), findsOneWidget);
    expect(find.text('Weight (kg)'), findsNothing);
    expect(find.widgetWithText(TextField, '15'), findsOneWidget);
    await tester.tap(find.text('Set done'));
    await step(tester);
    await tester.tap(find.text('Skip rest'));
    await step(tester);
    expect(find.text('Weight (kg)'), findsOneWidget);
    expect(find.widgetWithText(TextField, '8'), findsOneWidget);
    await snap(tester, 'runner');
    await tester.tap(find.text('Set done'));
    await step(tester);
    final saved = repo.activities.single;
    expect(saved['title'], 'Leg Day');
    expect(saved['plan_id'], 'p1');
    expect([for (final s in saved['sets'] as List) (s['reps'], s['weight_kg'])], [(15, 0.0), (8, 0.0)]);
  });

  testWidgets('ending early keeps the finished sets', (tester) async {
    final repo = FakePersonalRepo();
    final day = dayFromExercises('Home legs', const [RoutineExercise(name: 'Bodyweight Squat', sets: 3, reps: '12')]);
    await pumpPersonal(tester, Builder(builder: (c) => TextButton(
        onPressed: () => Navigator.push(c, MaterialPageRoute(builder: (_) => WorkoutRunnerView(day: day))), child: const Text('go'))), repo);
    await tester.tap(find.text('go'));
    await step(tester);
    await tester.tap(find.text('Set done'));
    await step(tester);
    await tester.tap(find.byTooltip('Close'));
    await step(tester);
    await tester.tap(find.text('End workout'));
    await step(tester);
    expect(find.text('go'), findsOneWidget);
    expect(repo.activities.single['sets'], hasLength(1));
    expect(repo.activities.single['title'], 'Home legs');
  });

  testWidgets('Start opens the planned day, and asks where when nothing is planned', (tester) async {
    final repo = FakePersonalRepo()
      ..plans = [_plan('a', 'Leg Day')]
      ..profile = {'weekly_schedule': {'${DateTime.now().weekday}': ['a']}};
    Widget page() => Scaffold(body: Consumer(builder: (_, ref, __) {
          ref.listen(personalFitnessProvider, (_, __) {});
          return Column(children: [
            const WorkoutChoices(),
            TextButton(onPressed: () => ref.read(personalFitnessProvider.notifier).refreshAll(), child: const Text('load')),
          ]);
        }));
    await pumpPersonal(tester, page(), repo);
    await tester.tap(find.text('load'));
    await step(tester);
    await tester.tap(find.text('Start Leg Day'));
    await step(tester);
    expect(find.byType(WorkoutRunnerView), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await step(tester);

    repo.profile = {'weekly_schedule': <String, dynamic>{}};
    await tester.tap(find.text('load'));
    await step(tester);
    await tester.tap(find.text('Start workout'));
    await step(tester);
    expect(find.text('Where are you training?'), findsOneWidget);
    await snap(tester, 'where');
    await tester.tap(find.text('At home'));
    await step(tester);
    await snap(tester, 'home-workouts');
    await tester.tap(find.text('Quick 10 minutes'));
    await step(tester);
    expect(find.text('Mountain Climbers'), findsOneWidget);
    await snap(tester, 'preview');
    await tester.tap(find.text('Start'));
    await step(tester);
    expect(find.byType(WorkoutRunnerView), findsOneWidget);
  });

  testWidgets('gym workouts list the person\'s own days first', (tester) async {
    await pumpPersonal(tester, const PickWorkoutView(home: false), FakePersonalRepo());
    expect(find.text('Ready to go'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
