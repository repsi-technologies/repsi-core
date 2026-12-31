import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/api/api_error.dart';
import 'package:mobile/features/personal/providers/physique_provider.dart';
import 'package:mobile/features/personal/views/physique_today_card.dart';
import 'package:mobile/features/personal/views/physique_view.dart';

import 'support/fake_personal.dart';

final _png = File('assets/logos/app_icon.png').readAsBytesSync();

Map<String, dynamic> _overview({int? suggest = 2050, int photos = 3}) {
  final week = [
    {'weekday': 1, 'run': null, 'lift': 'upper', 'core': true},
    {'weekday': 2, 'run': 'intervals', 'lift': null, 'core': false},
    {'weekday': 3, 'run': 'easy', 'lift': 'lower', 'core': true},
    {'weekday': 4, 'run': null, 'lift': 'upper', 'core': false},
    {'weekday': 5, 'run': 'easy', 'lift': 'lower', 'core': true},
    {'weekday': 6, 'run': null, 'lift': null, 'core': false},
    {'weekday': 7, 'run': 'long', 'lift': null, 'core': false},
  ];
  return {
    'eligibility': 'ok', 'weight_kg': 73.6,
    'goal': {'started_on': '2026-10-01', 'target_date': '2027-10-01', 'weeks_left': 39, 'progress': 0.25, 'runs_per_week': 4, 'lifts_per_week': 4, 'target_weight_kg': null},
    'verdict': {
      'status': suggest == null ? 'on_track' : 'stalled', 'title': suggest == null ? 'On track' : 'Stalled',
      'detail': suggest == null ? 'You are losing 0.4 kg a week. That is fast enough to see and slow enough to keep muscle.' : 'Your weight has not moved in the last four weeks.',
      'suggested_calories': suggest,
    },
    'week': {'runs': 2, 'lifts': 3, 'protein_days': 4, 'protein_target_g': 132},
    'weights': [
      for (final (d, v) in const [('2026-10-01', 76.2), ('2026-10-20', 75.6), ('2026-11-08', 75.1), ('2026-11-30', 74.2), ('2026-12-18', 73.8), ('2026-12-30', 73.6)])
        {'date': d, 'value': v},
    ],
    'waists': <Map<String, dynamic>>[],
    'week_plan': week, 'week_warnings': ['Leg work on Monday can leave you heavy for Tuesday\'s intervals.'],
    'today': {...week[2], 'run_done': true, 'lift_done': false},
    'photos': [for (var i = 0; i < photos; i++) {'id': 'p$i', 'taken_on': '2026-1${i % 3}-0${i + 1}', 'weight_kg': 76.0 - i}],
    'photo_due': true,
  };
}

void main() {
  testWidgets('the goal screen fits phones in light and dark, and applies the suggestion', (tester) async {
    for (final (name, size, dark) in const [('physique-light', Size(390, 2100), false), ('physique-dark', Size(360, 2100), true)]) {
      final repo = FakePersonalRepo()
        ..physique = _overview()
        ..photo = _png;
      await pumpPersonal(tester, const PhysiqueView(), repo, size: size, dark: dark);
      expect(find.text('39 weeks to go'), findsOneWidget);
      expect(find.text('2 of 4'), findsOneWidget);
      expect(find.text('Easy run · Lower body · Core'), findsNWidgets(2));
      expect(find.textContaining('−2.6 since 1 Oct'), findsOneWidget);
      await snap(tester, name);
      await tester.tap(find.text('Set daily goal to 2,050 kcal'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(repo.calls.first.$1, 'apply');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(minutes: 6));
    }
  });

  testWidgets('add weight, change a day', (tester) async {
    final repo = FakePersonalRepo()
      ..physique = _overview(suggest: null, photos: 0)
      ..photo = _png;
    await pumpPersonal(tester, const PhysiqueView(), repo, size: const Size(390, 2000));
    await tester.tap(find.text('Add weight'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('measure-value')), '9');
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(find.textContaining('Enter a number'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('measure-value')), '73,4');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(repo.measurements.single, {'metric': 'weight', 'value': 73.4, 'unit': 'kg'});

    await tester.tap(find.text('Rest day'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Easy run'));
    await tester.pump();
    await tester.tap(find.text('Save day'));
    await tester.pumpAndSettle();
    final week = repo.calls.single.$2 as List;
    expect(week, hasLength(7));
    expect(week[5], {'weekday': 6, 'run': 'easy', 'lift': null, 'core': false});
  });

  testWidgets('photos: says they are private, saves the picked one, deletes after asking', (tester) async {
    final repo = FakePersonalRepo()
      ..physique = _overview(photos: 1)
      ..photo = _png;
    await pumpPersonal(tester, const PhysiqueView(), repo, size: const Size(390, 2100), overrides: [
      progressPhotoPickerProvider.overrideWithValue((_) async => _png),
    ]);
    await tester.tap(find.text('Add photo'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Only you can see these photos'), findsOneWidget);
    await tester.tap(find.text('Take a photo'));
    await tester.pumpAndSettle();
    expect(repo.calls.single, ('photo', _png));
    await tester.tap(find.text('First'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(repo.calls.last, ('delete-photo', 'p0'));
  });

  testWidgets('starting a goal asks for age only when it is missing', (tester) async {
    final repo = FakePersonalRepo()..physique = {'eligibility': 'age_missing', 'weight_kg': null, 'goal': null};
    await pumpPersonal(tester, const PhysiqueView(), repo, size: const Size(390, 1100));
    await snap(tester, 'physique-setup');
    await tester.tap(find.text('Start my goal'));
    await tester.pump();
    expect(find.text('Enter your age.'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('physique-age')), '21');
    await tester.enterText(find.byKey(const Key('physique-weight')), '72.5');
    await tester.tap(find.byTooltip('More').last);
    await tester.tap(find.text('Start my goal'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(repo.profileUpdates.single, {'age': 21});
    expect(repo.measurements.single['value'], 72.5);
    expect(repo.calls.single.$2, containsPair('lifts_per_week', 5));
    expect(repo.calls.single.$2, isNot(contains('target_weight_kg')));
  });

  testWidgets('under 18 gets no calorie or photo goal', (tester) async {
    final repo = FakePersonalRepo()..physique = {'eligibility': 'under_18', 'goal': null};
    await pumpPersonal(tester, const PhysiqueView(), repo);
    expect(find.textContaining('aged 18 and over'), findsOneWidget);
    expect(find.text('Start my goal'), findsNothing);
  });

  testWidgets('server messages are shown', (tester) async {
    final repo = _FailingRepo()..physique = {'eligibility': 'ok', 'weight_kg': 70.0, 'goal': null};
    await pumpPersonal(tester, const PhysiqueView(), repo, size: const Size(390, 1100));
    await tester.enterText(find.byKey(const Key('physique-target')), '45');
    await tester.tap(find.text('Start my goal'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('For your height, a healthy weight starts at 56.7 kg.'), findsOneWidget);
  });

  testWidgets('today card shows what is left to do', (tester) async {
    final repo = FakePersonalRepo()..physique = _overview();
    await pumpPersonal(tester, const Scaffold(body: SafeArea(child: PhysiqueTodayCard())), repo, size: const Size(360, 400));
    expect(find.text('Easy run'), findsOneWidget);
    expect(find.text('Start run'), findsNothing);
    expect(find.text('Start workout'), findsOneWidget);
    await snap(tester, 'physique-today');
    expect(tester.takeException(), isNull);
  });
}

class _FailingRepo extends FakePersonalRepo {
  @override
  Future<Map<String, dynamic>> savePhysiqueGoal(Map<String, dynamic> data) async =>
      throw ApiError(message: 'For your height, a healthy weight starts at 56.7 kg.', statusCode: 422);
}
