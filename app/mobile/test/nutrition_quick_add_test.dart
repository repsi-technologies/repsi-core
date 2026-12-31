import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/personal/views/barcode_food_view.dart';
import 'package:mobile/features/personal/views/nutrition_widgets.dart';
import 'package:mobile/features/personal/views/personal_nutrition_view.dart';

import 'support/fake_personal.dart';

/// The tip card's emoji bounces for ever, so these tests step time instead of settling.
Future<void> _step(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 500));
  await t.pump(const Duration(milliseconds: 500));
}

void main() {
  testWidgets('quick add logs typed calories with optional protein', (tester) async {
    final repo = FakePersonalRepo();
    await pumpPersonal(tester, const PersonalNutritionView(), repo);
    await tester.ensureVisible(find.text('Quick add'));
    await tester.tap(find.text('Quick add'));
    await _step(tester);
    await tester.enterText(find.byKey(const Key('quick-kcal')), '450');
    await tester.enterText(find.byKey(const Key('quick-protein')), '20');
    await tester.pump();
    await tester.tap(find.text('Add 450 kcal'));
    await _step(tester);
    final log = repo.logged.single;
    expect(log['calories'], 450);
    expect(log['protein_g'], 20);
    expect(log['unit'], 'quick add');
    expect(log['food_name'], 'Quick add');
    expect(tester.takeException(), isNull);
  });

  testWidgets('burned calories are not handed back and the training-day change is named', (tester) async {
    final repo = FakePersonalRepo()
      ..day = {
        'calorie_goal': 2500, 'base_calorie_goal': 2200, 'training_adjustment': 300, 'day_type': 'training',
        'calories_consumed': 1200,
        'macros': {'protein_g': 88, 'protein_target_g': 126, 'carbs_g': 100, 'carbs_target_g': 250, 'fat_g': 30, 'fat_target_g': 66},
        'activity': {'steps': 9000, 'walk_km': 8.0, 'calories_burned': 600},
        'water': {}, 'meals': {},
      };
    for (final size in const [Size(360, 740), Size(390, 844), Size(1000, 800)]) {
      await pumpPersonal(tester, const PersonalNutritionView(), repo, size: size);
      expect(find.text('Training day +300'), findsOneWidget);
      expect(find.text('net kcal'), findsNothing);
      expect(find.textContaining('−600'), findsNothing);
      expect(tester.takeException(), isNull, reason: '$size');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a known barcode goes back to be logged', (tester) async {
    final repo = FakePersonalRepo()..barcodes['8901058851298'] = {'name': 'Maggi Masala Noodles', 'calories': 305.9};
    Map<String, dynamic>? got;
    ValueChanged<String>? camera;
    await pumpPersonal(
      tester,
      Builder(
        builder: (ctx) => TextButton(
          onPressed: () async => got = await Navigator.of(ctx).push(MaterialPageRoute(
              builder: (_) => BarcodeFoodView(cameraBuilder: (cb) {
                    camera = cb;
                    return const SizedBox();
                  }))),
          child: const Text('open'),
        ),
      ),
      repo,
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    camera!('8901058851298');
    await tester.pumpAndSettle();
    expect(got!['name'], 'Maggi Masala Noodles');
  });

  testWidgets('an unknown pack is copied from its label once, per 100 g', (tester) async {
    final repo = FakePersonalRepo();
    await pumpPersonal(tester, BarcodeFoodView(cameraBuilder: (_) => const SizedBox()), repo);
    await tester.enterText(find.byKey(const Key('barcode-digits')), '96385074');
    await tester.tap(find.byTooltip('Find this product'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('label-name')), 'Peanut bar');
    await tester.enterText(find.byKey(const Key('label-kcal')), '2200');
    await tester.enterText(find.byKey(const Key('label-protein')), '20');
    await tester.enterText(find.byKey(const Key('label-serving')), '40');
    await tester.scrollUntilVisible(find.text('Save this product'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Save this product'));
    await tester.pumpAndSettle();
    expect(find.textContaining('kJ'), findsOneWidget);
    expect(repo.savedFoods, isEmpty);
    await tester.enterText(find.byKey(const Key('label-kcal')), '500');
    await tester.tap(find.text('Save this product'));
    await tester.pumpAndSettle();
    final food = repo.savedFoods.single;
    expect(food['calories'], 200);
    expect(food['protein_g'], 8);
    expect(food['serving_label'], '40 g');
    expect(food['barcode'], '96385074');
  });

  test('protein tip names real amounts', () {
    final tip = nutritionTipFor(
      now: DateTime(2026, 1, 1, 20), isToday: true, calories: 1500, calorieGoal: 2200, protein: 60, proteinTarget: 126,
      fat: 30, fatTarget: 66, waterMl: 2500, waterGoal: 2500,
      proteinIdeas: const [{'name': 'Boiled eggs', 'amount': '4 eggs', 'protein_g': 25}],
    )!;
    expect(tip.title, 'Protein: 66 g left');
    expect(tip.body, contains('Boiled eggs, 4 eggs (25 g)'));
  });
}
