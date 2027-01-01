import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/personal/views/food_amount_sheet.dart';
import 'package:mobile/features/personal/views/personal_nutrition_view.dart';

import 'support/fake_personal.dart';

Future<void> _step(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 500));
  await t.pump(const Duration(milliseconds: 500));
}

const _idli = {
  'id': 'l1', 'food_item_id': 'f1', 'food_name': 'Idli', 'meal_slot': 'breakfast', 'quantity': 2.0, 'unit': 'idlis',
  'calories': 116.0, 'protein_g': 4.0, 'carbs_g': 24.0, 'fat_g': 0.4, 'is_estimated': true, 'emoji': '🍚',
};
const _typed = {
  'id': 'l2', 'food_name': 'Quick add', 'meal_slot': 'lunch', 'quantity': 1.0, 'unit': 'quick add',
  'calories': 450.0, 'protein_g': 20.0, 'carbs_g': 0.0, 'fat_g': 0.0,
};

FakePersonalRepo _repo() => FakePersonalRepo()
  ..recent = [Map.of(_idli)]
  ..day = {
    'calorie_goal': 2200, 'calories_consumed': 566, 'macros': {}, 'water': {}, 'activity': {},
    'meals': {
      'breakfast': [_idli],
      'lunch': [_typed],
    },
  };

void main() {
  test('nutrients follow the amount', () {
    expect(nutrientsFor(_idli, 3), {'calories': 174.0, 'protein_g': 6.0, 'carbs_g': 36.0, 'fat_g': 0.6});
    expect(nutrientsFor({..._idli, 'quantity': 0}, 3)['calories'], 116.0);
  });

  for (final (size, dark) in const [(Size(390, 1700), false), (Size(320, 2000), true)]) {
    testWidgets('order: calories, add, meals, water; no Recent (${size.width.toInt()})', (tester) async {
      await pumpPersonal(tester, const PersonalNutritionView(), _repo(), size: size, dark: dark);
      await _step(tester);
      double y(String t) => tester.getTopLeft(find.text(t).first).dy;
      expect(find.text('Recent'), findsNothing);
      expect([y('Daily goal'), y('Scan meal'), y('Breakfast'), y('Snacks'), y('Water')], orderedEquals([y('Daily goal'), y('Scan meal'), y('Breakfast'), y('Snacks'), y('Water')]..sort()));
      expect(tester.takeException(), isNull);
      await snap(tester, 'food-${size.width.toInt()}${dark ? '-dark' : ''}');
    });
  }

  testWidgets('tapping a logged food changes its amount and meal', (tester) async {
    final repo = _repo();
    await pumpPersonal(tester, const PersonalNutritionView(), repo, size: const Size(390, 1700));
    await _step(tester);
    await tester.tap(find.text('Idli'));
    await _step(tester);
    await snap(tester, 'food-edit');
    await tester.enterText(find.widgetWithText(TextField, 'How much?'), '3');
    await tester.tap(find.textContaining('Dinner').last);
    await tester.pump();
    expect(find.textContaining('174 kcal'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await _step(tester);
    final (id, sent) = repo.foodChanges.single;
    expect(id, 'l1');
    expect(sent, {'quantity': 3.0, 'calories': 174.0, 'protein_g': 6.0, 'carbs_g': 36.0, 'fat_g': 0.6, 'meal_slot': 'dinner'});
  });

  testWidgets('a bad amount cannot be saved, and a food can be removed', (tester) async {
    final repo = _repo();
    await pumpPersonal(tester, const PersonalNutritionView(), repo, size: const Size(390, 1700));
    await _step(tester);
    await tester.tap(find.text('Idli'));
    await _step(tester);
    for (final bad in ['', '0', '-2', '5000', 'x']) {
      await tester.enterText(find.widgetWithText(TextField, 'How much?'), bad);
      await tester.pump();
      await tester.tap(find.text('Save'), warnIfMissed: false);
      await tester.pump();
    }
    expect(repo.foodChanges, isEmpty);
    await tester.tap(find.text('Remove from diary'));
    await _step(tester);
    expect(repo.foodChanges.single, ('l1', null));
  });

  testWidgets('the bin beside a food removes it in one tap', (tester) async {
    final repo = _repo();
    await pumpPersonal(tester, const PersonalNutritionView(), repo, size: const Size(390, 1700));
    await _step(tester);
    await tester.tap(find.byTooltip('Remove Idli'));
    await _step(tester);
    expect(repo.foodChanges.single, ('l1', null));
  });

  testWidgets('typed-in calories are changed as numbers', (tester) async {
    final repo = _repo();
    await pumpPersonal(tester, const PersonalNutritionView(), repo, size: const Size(390, 1700));
    await _step(tester);
    await tester.tap(find.textContaining('Typed in'));
    await _step(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Calories'), '500');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await _step(tester);
    expect(repo.foodChanges.single.$2, {'calories': 500.0, 'protein_g': 20.0, 'meal_slot': 'lunch'});
  });

  testWidgets('recent foods are inside Add, and ask how much first', (tester) async {
    final repo = _repo();
    await pumpPersonal(tester, const PersonalNutritionView(), repo, size: const Size(390, 1700));
    await _step(tester);
    await tester.tap(find.byTooltip('Add to Snacks'));
    await _step(tester);
    expect(find.text('Recent'), findsOneWidget);
    await snap(tester, 'food-add');
    await tester.tap(find.text('Idli').last);
    await _step(tester);
    expect(repo.logged, isEmpty);
    await tester.tap(find.byTooltip('More'));
    await tester.pump();
    await tester.tap(find.text('Add to Snacks'));
    await _step(tester);
    final log = repo.logged.single;
    expect((log['food_name'], log['quantity'], log['unit'], log['meal_slot'], log['calories']), ('Idli', 2.5, 'idlis', 'snacks', 145.0));
    expect(tester.takeException(), isNull);
  });
}
