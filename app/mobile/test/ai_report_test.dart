import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/app/theme/app_theme.dart';
import 'package:mobile/core/api/api_client.dart';
import 'package:mobile/core/api/api_error.dart';
import 'package:mobile/core/providers/api_provider.dart';
import 'package:mobile/core/storage/secure_storage_service.dart';
import 'package:mobile/features/ai/views/ai_insights_view.dart';
import 'package:mobile/features/ai/widgets/ai_report.dart';
import 'package:mobile/l10n/l10n.dart';

class _FakeApi extends ApiClient {
  _FakeApi({this.fail = false}) : super(storage: SecureStorageService());
  final bool fail;
  final sent = <(String, Map<String, dynamic>)>[];

  Response<T> _ok<T>(String path, Object? data) =>
      Response<T>(requestOptions: RequestOptions(path: path), statusCode: 200, data: data as T);

  @override
  Future<Response<T>> get<T>(String path, {Map<String, dynamic>? queryParameters, Options? options}) async =>
      _ok(path, <String, dynamic>{
        'summary': 'Visits are up.',
        'highlights': ['Mornings are busiest'],
        'actions': ['Call 3 members'],
        'source': 'ai',
      });

  @override
  Future<Response<T>> post<T>(String path, {dynamic data, Map<String, dynamic>? queryParameters, Options? options}) async {
    if (fail) throw ApiError(message: 'Too many reports today.', statusCode: 429);
    sent.add((path, Map<String, dynamic>.from(data as Map)));
    return _ok(path, <String, dynamic>{'received': true});
  }
}

Future<void> _pump(WidgetTester tester, _FakeApi api, Widget home, {Locale locale = const Locale('en'), bool dark = false}) async {
  tester.view.physicalSize = const Size(360, 740);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [apiClientProvider.overrideWithValue(api)],
    child: MaterialApp(
      theme: dark ? AppTheme.dark() : AppTheme.light(),
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: home,
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a person picks a reason and the answer goes to the Repsi team', (tester) async {
    final api = _FakeApi();
    await _pump(tester, api, const Scaffold(body: AiReportButton(feature: 'coach', answer: 'Lift through the pain.')));

    await tester.tap(find.text('Report this answer'));
    await tester.pumpAndSettle();
    final send = find.widgetWithText(FilledButton, 'Send report');
    expect(tester.widget<FilledButton>(send).onPressed, isNull); // a reason is needed first

    await tester.tap(find.text('It could hurt someone'));
    await tester.enterText(find.byType(TextField), ' Bad advice ');
    await tester.pump();
    await tester.ensureVisible(send);
    await tester.tap(send);
    await tester.pumpAndSettle();

    expect(api.sent.single.$1, '/ai/answer-reports');
    expect(api.sent.single.$2, {'feature': 'coach', 'reason': 'unsafe', 'answer': 'Lift through the pain.', 'details': 'Bad advice'});
    expect(find.text('Thank you. The Repsi team will review it.'), findsOneWidget);
  });

  testWidgets('a refused report says why and keeps what was written', (tester) async {
    await _pump(tester, _FakeApi(fail: true), const Scaffold(body: AiReportButton(feature: 'diet', answer: 'x')));
    await tester.tap(find.text('Report this answer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Something else'));
    await tester.enterText(find.byType(TextField), 'my words');
    await tester.pump();
    await tester.ensureVisible(find.text('Send report'));
    await tester.tap(find.text('Send report'));
    await tester.pumpAndSettle();
    expect(find.text('Too many reports today.'), findsOneWidget);
    expect(find.text('my words'), findsOneWidget);
  });

  testWidgets('business insights can be reported with everything on the screen', (tester) async {
    final api = _FakeApi();
    await _pump(tester, api, const AiInsightsView());
    await tester.ensureVisible(find.text('Report this answer'));
    await tester.tap(find.text('Report this answer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text("It's wrong or doesn't make sense"));
    await tester.pump();
    await tester.ensureVisible(find.text('Send report'));
    await tester.tap(find.text('Send report'));
    await tester.pumpAndSettle();
    expect(api.sent.single.$2['feature'], 'insights');
    expect(api.sent.single.$2['answer'], 'Visits are up.\n- Mornings are busiest\n- Call 3 members');
  });

  for (final code in ['ta', 'ml', 'hi']) {
    testWidgets('the report sheet fits a small phone in $code, dark', (tester) async {
      await _pump(tester, _FakeApi(), const Scaffold(body: AiReportButton(feature: 'coach', answer: 'x')),
          locale: Locale(code), dark: true);
      expect(find.text('Report this answer'), findsNothing); // translated
      await tester.tap(find.byType(AiReportButton));
      await tester.pumpAndSettle();
      expect(find.byType(RadioListTile<String>), findsNWidgets(4));
      expect(tester.takeException(), isNull);
    });
  }

  test('a meal plan is sent as readable text', () {
    expect(
      dietPlanText({
        'name': 'Lean plan',
        'meals': [
          {'title': 'Breakfast', 'items': [{'food': 'Idli', 'portion': '3 pieces', 'calories': 180}]},
        ],
      }),
      'Lean plan\nBreakfast\n- Idli, 3 pieces, 180 kcal',
    );
  });
}
