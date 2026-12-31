import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/ai/widgets/ai_age.dart';
import 'package:mobile/features/personal/views/nutrition_widgets.dart';
import 'package:mobile/features/personal/views/personal_nutrition_view.dart';
import 'package:mobile/features/personal/views/portion_picker.dart';

import 'support/fake_personal.dart';

/// Foods exactly as the API sends them (written from food_portions.py).
List<Map<String, dynamic>> _foods() =>
    [for (final f in jsonDecode(File('test/support/foods.json').readAsStringSync()) as List) Map<String, dynamic>.from(f as Map)];

Map<String, dynamic> _food(String name) => _foods().firstWhere((f) => (f['name'] as String).startsWith(name));

Future<void> _step(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 500));
  await t.pump(const Duration(milliseconds: 500));
}

Future<FakePersonalRepo> _openFood(WidgetTester tester, Map<String, dynamic> food, {bool dark = false, Size size = const Size(390, 844)}) async {
  final repo = FakePersonalRepo()..foods = [food];
  await pumpPersonal(tester, const PersonalNutritionView(), repo, dark: dark, size: size);
  await tester.tap(find.text('Search foods'));
  await _step(tester);
  await tester.ensureVisible(find.text(food['name'] as String));
  await _step(tester);
  await tester.tap(find.text(food['name'] as String));
  await _step(tester);
  return repo;
}

void main() {
  testWidgets('choosing "3 idlis" logs three idlis', (tester) async {
    final repo = await _openFood(tester, _food('Idli'));
    await snap(tester, 'portion_idli');
    await tester.tap(find.text('3 idlis'));
    await _step(tester);
    await tester.tap(find.textContaining('Add to ').last);
    await _step(tester);
    final log = repo.logged.single;
    expect(log['quantity'], 3);
    expect(log['unit'], 'idlis');
    expect(log['calories'], 234);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a food had before opens at last time\'s amount', (tester) async {
    final repo = await _openFood(tester, {
      ..._food('Sambar'),
      'usual': {'servings': 1.25, 'quantity': 1, 'unit': 'large katori'},
    });
    expect(find.text('Last time: 1 large katori'), findsOneWidget);
    await tester.tap(find.textContaining('Add to ').last);
    await _step(tester);
    expect(repo.logged.single['unit'], 'large katori');
    expect(repo.logged.single['calories'], closeTo(147.5, 1));
  });

  testWidgets('grams stay available, and in-between amounts log as servings', (tester) async {
    final repo = await _openFood(tester, _food('Idli'));
    await tester.tap(find.byTooltip('More'));
    await _step(tester);
    await tester.tap(find.textContaining('Add to ').last);
    await _step(tester);
    expect(repo.logged.single['quantity'], 1.25);
    expect(repo.logged.single['unit'], 'serving');
  });

  testWidgets('a photo that cannot load leaves a working sheet', (tester) async {
    await _openFood(tester, {
      ..._food('Idli'),
      'image_url': 'https://thumb.wikimedia.org/x/500px-Idli.jpg',
      'image_credit': 'Someone, CC BY 4.0, Wikimedia Commons',
      'image_source': 'https://commons.wikimedia.org/wiki/File:Idli.jpg',
    });
    await _step(tester);
    expect(find.text('2 idlis'), findsOneWidget);
    expect(tester.takeException(), isNull);
    expect(FoodThumb.small('https://thumb.wikimedia.org/a/500px-Idli.jpg'), 'https://thumb.wikimedia.org/a/250px-Idli.jpg');
  });

  testWidgets('every portion drawing fits small phones, large text and dark mode', (tester) async {
    for (final (size, scale, dark) in const [(Size(390, 1500), 1.0, false), (Size(320, 2600), 1.6, true)]) {
      await pumpPersonal(
        tester,
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
            child: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(children: [
                  for (final f in _foods()) Padding(padding: const EdgeInsets.only(bottom: 10), child: PortionPicker(food: f, servings: 1, onChanged: (_) {})),
                ]),
              ),
            ),
          ),
        ),
        FakePersonalRepo(),
        size: size,
        dark: dark,
      );
      await snap(tester, 'portions_${dark ? 'dark' : 'light'}');
      expect(tester.takeException(), isNull, reason: '$size');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a scanned meal asks about oil and logs it on its own', (tester) async {
    final repo = FakePersonalRepo();
    final bytes = File('assets/logos/app_icon.png').readAsBytesSync();
    await pumpPersonal(tester, const PersonalNutritionView(), repo, overrides: [
      aiAgeProvider.overrideWith((_) async => 'adult'), // photo scan is for 18 and over
      mealPhotoPickerProvider.overrideWithValue((_, __) async => PickedPhoto(bytes, 'image/png')),
      mealPhotoReaderProvider.overrideWithValue((_) async => {
            'items': [
              {'name': 'Dosa', 'grams': 180, 'confidence': 'high', 'food': _food('Masala Dosa'), 'alternatives': []},
            ],
          }),
    ]);
    await tester.ensureVisible(find.text('Scan meal'));
    await tester.tap(find.text('Scan meal'));
    await _step(tester);
    await tester.tap(find.text('Upload a photo'));
    await _step(tester);
    await _step(tester);
    expect(find.text('Extra oil or ghee on top?'), findsOneWidget);
    expect(find.textContaining('Add 1 · 345 kcal'), findsOneWidget); // nothing assumed until answered
    await tester.tap(find.text('2 tsp · 90 kcal'));
    await _step(tester);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Ghee'));
    await _step(tester);
    await snap(tester, 'scan_oil');
    await tester.tap(find.textContaining('· 435 kcal'));
    await _step(tester);
    expect(repo.logged.length, 2);
    expect(repo.logged.last['food_name'], 'Ghee');
    expect(repo.logged.last['calories'], 90);
    expect(repo.logged.last['quantity'], 2);
    expect(repo.logged.last['unit'], 'tsp');
    expect(tester.takeException(), isNull);
  });
}
