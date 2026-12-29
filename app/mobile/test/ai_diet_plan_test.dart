import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/app/theme/app_theme.dart';
import 'package:mobile/core/api/api_client.dart';
import 'package:mobile/core/api/api_error.dart';
import 'package:mobile/core/providers/api_provider.dart';
import 'package:mobile/core/storage/secure_storage_service.dart';
import 'package:mobile/features/ai/views/ai_workout_coach_view.dart';
import 'package:mobile/features/auth/providers/auth_provider.dart';
import 'package:mobile/features/auth/services/auth_service.dart';
import 'package:mobile/l10n/l10n.dart';
import 'package:mobile/shared/models/user_model.dart';

/// The shape `POST /ai/diet/suggest` really answers with (see `_rule_diet` in the API).
Map<String, dynamic> _plan() => {
      'name': 'Muscle-gain non-veg plan · 2660 kcal',
      'goal': 'muscle_gain',
      'diet_type': 'non_vegetarian',
      'calories_target': 2660.0,
      'protein_target': 140.0,
      'carbs_target': 359.0,
      'fat_target': 74.0,
      'water_ml_target': 2450,
      'meals': [
        {
          'slot': 'breakfast',
          'time': '08:00',
          'title': 'Breakfast',
          'items': [
            {'food': 'Oats', 'portion': '1 cup × 1.4', 'calories': 308, 'protein': 11, 'carbs': 53, 'fat': 7},
            {'food': 'Banana', 'portion': '1', 'calories': 140, 'protein': 1, 'carbs': 36, 'fat': 0},
          ],
        },
        {
          'slot': 'snack',
          'time': '17:00',
          'title': 'Evening snack',
          'items': [
            {'food': 'Greek yogurt', 'portion': '1 cup', 'calories': 210, 'protein': 24, 'carbs': 13, 'fat': 6},
          ],
        },
      ],
      'notes': 'Drink water through the day.',
    };

class _FakeApi extends ApiClient {
  _FakeApi() : super(storage: SecureStorageService());

  /// Set to make that path fail with this message.
  final failing = <String, String>{};
  String? safetyMessage;
  final sent = <(String, Map<String, dynamic>)>[];

  Map<String, dynamic> lastTo(String path) => sent.lastWhere((s) => s.$1 == path).$2;
  int countTo(String path) => sent.where((s) => s.$1 == path).length;

  Response<T> _ok<T>(String path, Object? data) =>
      Response<T>(requestOptions: RequestOptions(path: path), statusCode: 200, data: data as T);

  @override
  Future<Response<T>> get<T>(String path, {Map<String, dynamic>? queryParameters, Options? options}) async =>
      _ok(path, <String, dynamic>{});

  @override
  Future<Response<T>> post<T>(String path, {dynamic data, Map<String, dynamic>? queryParameters, Options? options}) async {
    final body = Map<String, dynamic>.from(data as Map);
    sent.add((path, body));
    if (failing[path] case final message?) throw ApiError(message: message, statusCode: 503);
    if (path == '/ai/diet/suggest') {
      final a = body['answers'] as Map;
      // The same answers the API accepts; anything else is a 422 there.
      if (!const {'vegetarian', 'vegan', 'eggetarian', 'non_vegetarian'}.contains(a['diet_type']) ||
          !const {'fat_loss', 'muscle_gain', 'strength', 'endurance', 'general_fitness', 'mobility'}.contains(a['goal'])) {
        throw ApiError(message: 'Invalid answer.', statusCode: 422);
      }
      return _ok(path, <String, dynamic>{
        'plan': safetyMessage == null ? _plan() : null,
        'safety_message': safetyMessage,
        'source': body['use_ai'] == true ? 'ai' : 'rules',
        'notice': null,
      });
    }
    return _ok(path, <String, dynamic>{'id': 'saved'});
  }
}

class _SignedIn extends AuthNotifier {
  _SignedIn(SecureStorageService storage, {required bool inGym})
      : super(authService: AuthService(apiClient: ApiClient(storage: storage)), storage: storage) {
    state = AuthState(
      status: AuthStatus.authenticated,
      token: 'test-token',
      activeWorkspaceId: inGym ? 'gym-1' : null,
      user: UserModel(
        id: 'u1',
        email: 'athlete@example.com',
        fullName: 'Test Athlete',
        isSuperadmin: false,
        isActive: true,
        role: 'USER',
        workspaceId: inGym ? 'gym-1' : null,
        fitnessMode: inGym ? null : 'independent',
      ),
    );
  }
}

Future<void> _open(WidgetTester tester, _FakeApi api, {bool inGym = true}) async {
  FlutterSecureStorage.setMockInitialValues({});
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final storage = SecureStorageService();
  await tester.pumpWidget(ProviderScope(
    overrides: [
      apiClientProvider.overrideWithValue(api),
      authProvider.overrideWith((_) => _SignedIn(storage, inGym: inGym)),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const AiWorkoutCoachView(),
    ),
  ));
  await tester.pumpAndSettle();
  await _tap(tester, 'Diet');
}

Future<void> _tap(WidgetTester tester, String text) async {
  final target = find.text(text);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows the numbers, meal names and notes the server worked out', (tester) async {
    await _open(tester, _FakeApi());
    await _tap(tester, 'Suggest a plan');

    expect(find.text('Muscle-gain non-veg plan · 2660 kcal'), findsOneWidget);
    expect(find.text('2660'), findsOneWidget);
    expect(find.text('140g'), findsOneWidget);
    expect(find.text('359g'), findsOneWidget);
    expect(find.text('74g'), findsOneWidget);
    expect(find.textContaining('2.5 Litres'), findsOneWidget);
    expect(find.text('Evening snack'), findsOneWidget);
    expect(find.text('~448 kcal'), findsOneWidget); // breakfast: 308 + 140
    expect(find.text('Drink water through the day.'), findsOneWidget);
  });

  testWidgets('every food style and goal on offer is one the server accepts', (tester) async {
    final api = _FakeApi();
    await _open(tester, api);
    const styles = ['Non-vegetarian', 'Vegetarian', 'Egg + veg', 'Vegan'];
    const goals = ['Muscle gain', 'Fat loss & tone', 'General wellness'];
    for (final choice in [...styles, ...goals]) {
      await _tap(tester, choice);
      await _tap(tester, 'Suggest a plan');
      expect(find.text('Muscle-gain non-veg plan · 2660 kcal'), findsOneWidget, reason: choice);
    }
    expect(api.countTo('/ai/diet/suggest'), styles.length + goals.length);
    expect(find.textContaining('Keto'), findsNothing);
  });

  testWidgets('a failed request says so and never shows a made-up plan', (tester) async {
    final api = _FakeApi()..failing['/ai/diet/suggest'] = 'The server is busy.';
    await _open(tester, api);
    await _tap(tester, 'Suggest a plan');

    expect(find.text('The server is busy.'), findsOneWidget);
    expect(find.text('DAILY MEAL BREAKDOWN'), findsNothing);
    expect(find.text('Use this as my plan'), findsNothing);
  });

  testWidgets('changing an answer takes away the plan made for the old answers', (tester) async {
    await _open(tester, _FakeApi());
    await _tap(tester, 'Suggest a plan');
    await _tap(tester, 'Vegan');
    expect(find.text('Use this as my plan'), findsNothing);
  });

  testWidgets('a safety message is shown in place of a plan', (tester) async {
    await _open(tester, _FakeApi()..safetyMessage = 'Please see a dietitian.');
    await _tap(tester, 'Suggest a plan');
    expect(find.text('Please see a dietitian.'), findsOneWidget);
    expect(find.text('Use this as my plan'), findsNothing);
  });

  testWidgets('only a plan made by AI is labelled as made by AI', (tester) async {
    await _open(tester, _FakeApi());
    await _tap(tester, 'Suggest a plan');
    expect(find.text('Made by AI'), findsNothing);
    await _tap(tester, 'Personalise with AI');
    expect(find.text('Made by AI'), findsOneWidget);
  });

  testWidgets('a gym member starts following the plan, once', (tester) async {
    final api = _FakeApi();
    await _open(tester, api);
    await _tap(tester, 'Suggest a plan');
    await _tap(tester, 'Use this as my plan');

    final saved = api.lastTo('/nutrition/me/plan');
    expect(saved['name'], 'Muscle-gain non-veg plan · 2660 kcal');
    expect(saved['diet_type'], 'non_vegetarian');
    expect(saved['calories_target'], 2660.0);
    expect(saved['fat_target'], 74.0);
    expect(saved['meals'], _plan()['meals']);
    expect(find.text('This is now your diet plan.'), findsWidgets);
    expect(find.text('Use this as my plan'), findsNothing); // it can't be saved twice
    expect(api.countTo('/nutrition/me/plan'), 1);
    expect(api.countTo('/personal/meals'), 0);
  });

  testWidgets('without a gym the plan goes into the person\'s own day plans', (tester) async {
    final api = _FakeApi();
    await _open(tester, api, inGym: false);
    await _tap(tester, 'Suggest a plan');
    await _tap(tester, 'Save to my day plans');

    final saved = api.lastTo('/personal/meals');
    expect(saved['kind'], 'day_plan');
    expect(saved['name'], 'Muscle-gain non-veg plan · 2660 kcal');
    final items = saved['items'] as List;
    expect(items.map((i) => i['meal_slot']), ['breakfast', 'breakfast', 'snacks']);
    expect(items.first, {
      'food_name': 'Oats (1 cup × 1.4)',
      'calories': 308,
      'protein_g': 11,
      'carbs_g': 53,
      'fat_g': 7,
      'meal_slot': 'breakfast',
    });
    expect(find.textContaining('Saved to your day plans'), findsWidgets);
    expect(api.countTo('/nutrition/me/plan'), 0);
  });

  testWidgets('a save that fails says why and can be tried again', (tester) async {
    final api = _FakeApi()..failing['/nutrition/me/plan'] = 'No connection.';
    await _open(tester, api);
    await _tap(tester, 'Suggest a plan');
    await _tap(tester, 'Use this as my plan');
    expect(find.text('No connection.'), findsOneWidget);
    expect(find.text('This is now your diet plan.'), findsNothing);

    api.failing.clear();
    await _tap(tester, 'Use this as my plan');
    expect(find.text('This is now your diet plan.'), findsWidgets);
  });
}
