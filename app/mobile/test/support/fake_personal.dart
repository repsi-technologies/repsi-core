import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mobile/app/theme/app_theme.dart';
import 'package:mobile/core/api/api_client.dart';
import 'package:mobile/core/api/api_error.dart';
import 'package:mobile/core/storage/secure_storage_service.dart';
import 'package:mobile/features/personal/data/personal_repository.dart';
import 'package:mobile/l10n/l10n.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The personal API kept in memory: records what the screens send, answers with [day] and friends.
class FakePersonalRepo extends PersonalRepository {
  FakePersonalRepo() : super(ApiClient(storage: SecureStorageService()));

  final logged = <Map<String, dynamic>>[];
  final savedFoods = <Map<String, dynamic>>[];
  final profileUpdates = <Map<String, dynamic>>[];
  final barcodes = <String, Map<String, dynamic>>{};
  Map<String, dynamic> day = {'calorie_goal': 2200, 'calories_consumed': 0, 'macros': {}, 'water': {}, 'meals': {}, 'activity': {}};
  List<Map<String, dynamic>> foods = [];
  final previous = <String, Map<String, dynamic>>{};
  final activities = <Map<String, dynamic>>[];
  final measurements = <Map<String, dynamic>>[];
  final calls = <(String, Object?)>[];
  Map<String, dynamic> profile = {};
  List<Map<String, dynamic>> plans = [];
  List<Map<String, dynamic>> recent = [];
  Map<String, dynamic> physique = {'eligibility': 'ok', 'weight_kg': 72.0, 'goal': null};
  Uint8List photo = Uint8List(0);

  @override
  Future<Map<String, dynamic>> fetchHome() async => {'profile': profile};
  @override
  Future<List<Map<String, dynamic>>> fetchPlans() async => plans;
  @override
  Future<List<Map<String, dynamic>>> fetchActivities({int days = 90, String? activityType}) async => [];
  @override
  Future<int> syncPendingActivities() async => 0;
  @override
  Future<Map<String, dynamic>> updateProfile(Map<String, dynamic> data) async {
    profileUpdates.add(data);
    return data;
  }

  @override
  Future<Map<String, dynamic>> fetchNutritionDay({String? onDate}) async => day;
  @override
  Future<Map<String, dynamic>> fetchNutritionTrends({int days = 14}) async => {'daily_series': []};
  @override
  Future<List<Map<String, dynamic>>> fetchMeals() async => [];
  @override
  Future<List<Map<String, dynamic>>> fetchRecentFoods() async => recent;
  @override
  Future<List<Map<String, dynamic>>> searchFoods(
          {String? search, String? region, String? category, bool customOnly = false, String? sort, int? limit}) async =>
      foods;
  @override
  Future<Map<String, dynamic>> logFood(Map<String, dynamic> data) async {
    logged.add(data);
    return {'id': 'log-${logged.length}', ...data};
  }

  final foodChanges = <(String, Map<String, dynamic>?)>[]; // null: removed
  @override
  Future<Map<String, dynamic>> updateFoodLog(String id, Map<String, dynamic> data) async {
    foodChanges.add((id, data));
    return {'id': id, ...data};
  }

  @override
  Future<void> deleteFoodLog(String id) async => foodChanges.add((id, null));

  @override
  Future<Map<String, dynamic>> createCustomFood(Map<String, dynamic> data) async {
    savedFoods.add(data);
    return {'id': 'food-${savedFoods.length}', 'is_estimated': false, ...data};
  }

  @override
  Future<Map<String, dynamic>?> fetchPreviousExercise(String exerciseKey) async => previous[exerciseKey.toLowerCase()] ?? {'found': false};
  @override
  Future<(Map<String, dynamic>, bool)> logActivityOfflineFirst(Map<String, dynamic> payload) async {
    activities.add(payload);
    return (payload, false);
  }

  /// Every sent activity, and how the server answers.
  final synced = <Map<String, dynamic>>[];
  final foodDays = <Map<String, dynamic>>[];
  (int, int) Function(List<Map<String, dynamic>> rows)? onSync;
  @override
  Future<(int, int)> syncActivities(List<Map<String, dynamic>> sessions) async {
    final answer = onSync?.call(sessions) ?? (sessions.length, 0);
    synced.addAll(sessions);
    return answer;
  }

  @override
  Future<(int, int)> importFoodDays(List<Map<String, dynamic>> entries) async {
    foodDays.addAll(entries);
    return (entries.length, 0);
  }

  List<Map<String, dynamic>> shoes = [];
  @override
  Future<List<Map<String, dynamic>>> fetchShoes() async => shoes;
  @override
  Future<Map<String, dynamic>> addShoe(Map<String, dynamic> data) async {
    final s = {'id': 'shoe-${shoes.length + 1}', 'name': data['name'], 'total_km': data['start_km'], 'runs': 0, 'is_archived': false};
    shoes = [s, ...shoes];
    return s;
  }

  @override
  Future<Map<String, dynamic>> updateShoe(String id, Map<String, dynamic> data) async {
    shoes = [for (final s in shoes) s['id'] == id ? {...s, ...data} : s];
    return shoes.firstWhere((s) => s['id'] == id);
  }

  @override
  Future<Map<String, dynamic>> fetchPhysique() async => physique;
  @override
  Future<Map<String, dynamic>> savePhysiqueGoal(Map<String, dynamic> data) async => _call('goal', data);
  @override
  Future<Map<String, dynamic>> endPhysiqueGoal() async => _call('end', null);
  @override
  Future<Map<String, dynamic>> savePhysiqueWeek(List<Map<String, dynamic>> days) async => _call('week', days);
  @override
  Future<Map<String, dynamic>> applyPhysiqueCalories() async => _call('apply', null);
  @override
  Future<Map<String, dynamic>> addProgressPhoto(Uint8List bytes) async => _call('photo', bytes);
  @override
  Future<void> deleteProgressPhoto(String id) async => _call('delete-photo', id);
  @override
  Future<Uint8List> fetchProgressPhoto(String id) async => photo;
  @override
  Future<Map<String, dynamic>> addMeasurement(Map<String, dynamic> data) async {
    measurements.add(data);
    return data;
  }

  Map<String, dynamic> _call(String name, Object? data) {
    calls.add((name, data));
    return physique;
  }

  @override
  Future<Map<String, dynamic>> lookupBarcode(String code) async =>
      barcodes[code] ?? (throw ApiError(message: 'We don\'t have this product yet.', statusCode: 404));
}

final _shotDir = Platform.environment['SHOT_DIR'];
final _shotKey = GlobalKey();
bool _iconsLoaded = false;

Future<void> _loadIconFonts() async {
  if (_iconsLoaded) return;
  _iconsLoaded = true;
  final manifest = jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final family in manifest.cast<Map>()) {
    final name = family['family'] as String;
    if (!name.contains('ucide') && !name.contains('MaterialIcons')) continue;
    final loader = FontLoader(name);
    for (final font in (family['fonts'] as List).cast<Map>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

/// Saves what is on screen as a picture when SHOT_DIR is set, to look at a screen without a phone.
Future<void> snap(WidgetTester tester, String name) async {
  if (_shotDir == null) return;
  await tester.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e, onError: (_, __) {}); // no network in tests
    }
  });
  await tester.pump(const Duration(milliseconds: 100));
  await tester.runAsync(() async {
    final image = await (_shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_shotDir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

/// A phone-sized app around [home] with the fake API in place.
Future<void> pumpPersonal(WidgetTester tester, Widget home, FakePersonalRepo repo,
    {List<Override> overrides = const [], Size size = const Size(390, 844), bool dark = false}) async {
  SharedPreferences.setMockInitialValues({});
  GoogleFonts.config.allowRuntimeFetching = false;
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  if (_shotDir != null) await tester.runAsync(_loadIconFonts);
  await tester.pumpWidget(ProviderScope(
    overrides: [personalRepositoryProvider.overrideWithValue(repo), ...overrides],
    child: RepaintBoundary(
      key: _shotKey,
      child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: dark ? AppTheme.dark() : AppTheme.light(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: home,
    ),
    ),
  ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1200));
}
