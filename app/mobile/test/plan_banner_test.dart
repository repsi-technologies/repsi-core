import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/app/theme/app_theme.dart';
import 'package:mobile/core/api/api_client.dart';
import 'package:mobile/core/providers/api_provider.dart';
import 'package:mobile/core/storage/secure_storage_service.dart';
import 'package:mobile/features/dashboard/widgets/plan_banner.dart';
import 'package:mobile/l10n/l10n.dart';

class _Server implements HttpClientAdapter {
  _Server(this.routes);
  final Map<String, Object?> routes;

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? body, Future<void>? cancel) async {
    final key = '${o.method} ${o.path}';
    final known = routes.containsKey(key);
    return ResponseBody.fromString(jsonEncode(known ? routes[key] : {'detail': 'no route $key'}), known ? 200 : 404, headers: {
      Headers.contentTypeHeader: ['application/json'],
    });
  }

  @override
  void close({bool force = false}) {}
}

Future<List<String>> _pump(WidgetTester tester, Map<String, Object?> subscription, {bool checkout = true}) async {
  final opened = <String>[];
  const channel = MethodChannel('plugins.flutter.io/url_launcher');
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
    if (call.method == 'launch') opened.add((call.arguments as Map)['url'] as String);
    return true;
  });
  addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));

  final api = ApiClient(storage: SecureStorageService());
  api.dio.interceptors.clear();
  api.dio.httpClientAdapter = _Server({
    'GET /saas-billing/subscription': subscription,
    'GET /saas-billing/config': {'enabled': checkout},
    'POST /saas-billing/handoff': {'url': 'https://repsi.app/pay?t=abc', 'expires_at': 'x'},
  });
  tester.view.physicalSize = const Size(360, 740);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [apiClientProvider.overrideWithValue(api)],
    child: MaterialApp(
      theme: AppTheme.light(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const Scaffold(body: PlanBanner()),
    ),
  ));
  await tester.pumpAndSettle();
  return opened;
}

void main() {
  testWidgets('an inactive business: the owner is told, and one tap opens the pay page', (tester) async {
    final opened = await _pump(tester, {'status': 'read_only', 'can_manage': true});
    expect(find.textContaining("plan isn't active"), findsOneWidget);
    await tester.tap(find.text('Choose a plan'));
    await tester.pumpAndSettle();
    expect(opened, ['https://repsi.app/pay?t=abc']);
  });

  testWidgets('nobody is offered another free trial', (tester) async {
    await _pump(tester, {'status': 'read_only', 'can_manage': true});
    expect(find.textContaining(RegExp('request|extend|more days', caseSensitive: false)), findsNothing);
  });

  testWidgets('a manager sees the notice without a pay button', (tester) async {
    await _pump(tester, {'status': 'read_only', 'can_manage': false});
    expect(find.textContaining("plan isn't active"), findsOneWidget);
    expect(find.text('Choose a plan'), findsNothing);
  });

  testWidgets('an owner on a trial sees the days left and can choose a plan early', (tester) async {
    final end = DateTime.now().add(const Duration(days: 5)).toUtc().toIso8601String();
    await _pump(tester, {'status': 'trialing', 'trial_ends_at': end, 'can_manage': true});
    expect(find.textContaining('5 days left'), findsOneWidget);
    expect(find.text('Choose a plan'), findsOneWidget);
  });

  testWidgets('a paid business sees no banner', (tester) async {
    await _pump(tester, {'status': 'active', 'can_manage': true});
    expect(find.byType(Text), findsNothing);
  });

  testWidgets('says so when online payment is not open', (tester) async {
    final opened = await _pump(tester, {'status': 'read_only', 'can_manage': true}, checkout: false);
    await tester.tap(find.text('Choose a plan'));
    await tester.pump(const Duration(milliseconds: 600));
    expect(opened, isEmpty);
    expect(find.textContaining('not open yet'), findsOneWidget);
  });
}
