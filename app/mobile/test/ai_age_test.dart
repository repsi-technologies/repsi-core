import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/app/theme/app_theme.dart';
import 'package:mobile/core/api/api_client.dart';
import 'package:mobile/core/api/api_error.dart';
import 'package:mobile/core/providers/api_provider.dart';
import 'package:mobile/core/storage/secure_storage_service.dart';
import 'package:mobile/features/ai/views/ai_connection_view.dart';
import 'package:mobile/features/ai/views/ai_insights_view.dart';
import 'package:mobile/features/ai/views/ai_workout_coach_view.dart';
import 'package:mobile/features/member/presentation/views/membership_payments_view.dart';
import 'package:mobile/l10n/l10n.dart';

const _minorNotice = "AI is for people aged 18 and over, so this is Repsi's standard answer.";

/// Answers like the server: AI only for an adult, the built-in answer with a notice for everyone else.
class _Server extends ApiClient {
  _Server(this.age) : super(storage: SecureStorageService());

  String age;
  bool oldServer = false;
  String afterSaving = 'adult';
  bool failSaving = false;
  final sent = <(String, Map<String, dynamic>)>[];

  int countTo(String path) => sent.where((s) => s.$1 == path).length;

  Response<T> _ok<T>(String path, Object? data) =>
      Response<T>(requestOptions: RequestOptions(path: path), statusCode: 200, data: data as T);

  @override
  Future<Response<T>> get<T>(String path, {Map<String, dynamic>? queryParameters, Options? options}) async {
    if (path == '/ai/age') {
      if (oldServer) throw ApiError(message: 'Not Found', statusCode: 404);
      return _ok(path, <String, dynamic>{'age_status': age});
    }
    if (path == '/ai/insights') {
      return _ok(path, <String, dynamic>{
        'summary': 'Collections are steady.', 'highlights': [], 'actions': [],
        'source': age == 'adult' ? 'ai' : 'fallback', 'notice': age == 'adult' ? null : 'Standard answer.',
      });
    }
    if (path == '/payments/instructions') {
      return _ok(path, <String, dynamic>{'gym_name': 'Test Gym', 'reference_code': 'R1', 'outstanding_balance': 1500, 'has_active_methods': true});
    }
    if (path == '/notifications/preferences') throw ApiError(message: 'Not needed here.', statusCode: 503); // hides the WhatsApp tile
    if (path.startsWith('/payments')) return _ok(path, <dynamic>[]);
    return _ok(path, <String, dynamic>{});
  }

  @override
  Future<Response<T>> put<T>(String path, {dynamic data, Map<String, dynamic>? queryParameters, Options? options}) async {
    sent.add((path, Map<String, dynamic>.from(data as Map)));
    if (path == '/ai/age') {
      if (failSaving) throw ApiError(message: 'The server is busy.', statusCode: 503);
      age = afterSaving;
      return _ok(path, <String, dynamic>{'age_status': age});
    }
    return _ok(path, <String, dynamic>{'connected': true});
  }

  @override
  Future<Response<T>> post<T>(String path, {dynamic data, Map<String, dynamic>? queryParameters, Options? options}) async {
    sent.add((path, data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{}));
    if (path == '/payments/submissions/scan') return _ok(path, <String, dynamic>{'read': true, 'utr': '412345678901', 'amount': 1500});
    if (path == '/ai/diet/suggest') {
      return _ok(path, <String, dynamic>{
        'plan': {'name': 'One-day plan', 'meals': []},
        'source': age == 'adult' ? 'ai' : 'fallback', 'notice': age == 'adult' ? null : _minorNotice,
      });
    }
    if (path == '/ai/coach/ask') {
      return _ok(path, <String, dynamic>{
        'answer': 'Warm up first.', 'alternatives': [], 'tips': [],
        'source': age == 'adult' ? 'ai' : 'fallback', 'notice': age == 'adult' ? null : _minorNotice,
      });
    }
    return _ok(path, <String, dynamic>{'connected': true, 'ok': true, 'message': 'Connected.'});
  }
}

Future<void> _show(WidgetTester tester, _Server server, Widget home) async {
  FlutterSecureStorage.setMockInitialValues({});
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [apiClientProvider.overrideWithValue(server)],
    child: MaterialApp(
      theme: AppTheme.light(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: home,
    ),
  ));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

/// Opens the payment proof sheet and picks a real picture, as the phone's photo picker would return it.
Future<void> _pickPaymentScreenshot(WidgetTester tester, _Server server) async {
  const picker = MethodChannel('plugins.flutter.io/image_picker');
  final messenger = tester.binding.defaultBinaryMessenger;
  final picture = File('assets/images/auth_owner.webp').absolute.path;
  messenger.setMockMethodCallHandler(picker, (call) async => call.method == 'pickImage' ? picture : null);
  addTearDown(() => messenger.setMockMethodCallHandler(picker, null));
  await _show(tester, server, const MembershipPaymentsView());
  await _tap(tester, find.text('Send payment proof'));
  await tester.runAsync(() async {
    await tester.tap(find.text('Add the payment screenshot'));
    await Future<void>.delayed(const Duration(milliseconds: 500)); // reads the file from disk
  });
  await tester.pumpAndSettle();
}

/// The picture was picked on real time (reading a file needs it), so what follows it does too.
Future<void> _letTheAppCarryOn(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
  await tester.pumpAndSettle();
}

Future<void> _openDiet(WidgetTester tester, _Server server) async {
  await _show(tester, server, const AiWorkoutCoachView());
  await _tap(tester, find.text('Diet'));
}

Future<void> _answer(WidgetTester tester) async {
  await _tap(tester, find.byKey(const Key('ai-age-month')));
  await _tap(tester, find.text('March').last);
  await _tap(tester, find.byKey(const Key('ai-age-year')));
  await _tap(tester, find.text('${DateTime.now().year - 2}').last);
  await _tap(tester, find.text('Continue'));
}

void main() {
  const question = 'When were you born?';

  testWidgets('the first AI action asks for the birth month, then carries on', (tester) async {
    final server = _Server('unknown');
    await _openDiet(tester, server);
    await _tap(tester, find.text('Personalise with AI'));
    expect(find.text(question), findsOneWidget);
    expect(find.textContaining('18'), findsNothing); // a neutral question: it doesn't hint at the answer that works
    expect(server.countTo('/ai/diet/suggest'), 0);

    await _answer(tester);
    expect(server.sent.first.$1, '/ai/age');
    expect(server.sent.first.$2, {'year': DateTime.now().year - 2, 'month': 3});
    expect(server.sent.last.$1, '/ai/diet/suggest');
    expect(server.sent.last.$2['use_ai'], true);
    expect(find.text('One-day plan'), findsOneWidget);

    await _tap(tester, find.text('Personalise with AI'));
    expect(find.text(question), findsNothing);
    expect(server.countTo('/ai/age'), 1);
  });

  testWidgets('closing the question starts nothing', (tester) async {
    final server = _Server('unknown');
    await _openDiet(tester, server);
    await _tap(tester, find.text('Personalise with AI'));
    await _tap(tester, find.text('Cancel'));
    expect(find.text(question), findsNothing);
    expect(server.sent, isEmpty);
  });

  testWidgets('a failed save says so and can be tried again', (tester) async {
    final server = _Server('unknown')..failSaving = true;
    await _openDiet(tester, server);
    await _tap(tester, find.text('Personalise with AI'));
    await _answer(tester);
    expect(find.text('The server is busy.'), findsOneWidget);
    server.failSaving = false;
    await _tap(tester, find.text('Continue'));
    expect(server.countTo('/ai/diet/suggest'), 1);
  });

  testWidgets('the built-in plan never asks', (tester) async {
    final server = _Server('unknown');
    await _openDiet(tester, server);
    await _tap(tester, find.text('Suggest a plan'));
    expect(find.text(question), findsNothing);
    expect(server.countTo('/ai/diet/suggest'), 1);
  });

  testWidgets('someone under 18 gets the built-in plan and is told why', (tester) async {
    final server = _Server('unknown')..afterSaving = 'minor';
    await _openDiet(tester, server);
    await _tap(tester, find.text('Personalise with AI'));
    await _answer(tester);
    expect(find.text('One-day plan'), findsOneWidget);
    expect(find.text(_minorNotice), findsOneWidget);
  });

  testWidgets('someone under 18 is not offered their own AI key', (tester) async {
    await _show(tester, _Server('minor'), const AiWorkoutCoachView());
    await _tap(tester, find.text('How am I doing this month?'));
    expect(find.text('Warm up first.'), findsOneWidget);
    expect(find.textContaining('connect a free key'), findsNothing);
  });

  testWidgets('connecting a key asks first and stops for someone under 18', (tester) async {
    final server = _Server('unknown')..afterSaving = 'minor';
    await _show(tester, server, const AiConnectionView());
    await tester.enterText(find.byType(TextField).last, 'a-test-key-123');
    await _tap(tester, find.text('Connect and test'));
    await _answer(tester);
    expect(find.text('AI is for people aged 18 and over.'), findsOneWidget);
    expect(server.countTo('/ai/connection'), 0);
  });

  testWidgets('insights offer AI until the question is answered', (tester) async {
    final server = _Server('unknown');
    await _show(tester, server, const AiInsightsView());
    expect(find.text('Collections are steady.'), findsOneWidget);
    await _tap(tester, find.text('Use AI'));
    await _answer(tester);
    expect(find.text('Use AI'), findsNothing);
    expect(find.text('Summary by AI'), findsOneWidget);
  });

  testWidgets('a payment screenshot is only read after the question is answered', (tester) async {
    final server = _Server('unknown');
    await _pickPaymentScreenshot(tester, server);
    expect(find.text(question), findsOneWidget);
    expect(server.countTo('/payments/submissions/scan'), 0);
    await _answer(tester);
    await _letTheAppCarryOn(tester);
    expect(server.countTo('/payments/submissions/scan'), 1);
    expect(find.text('412345678901'), findsOneWidget);
  });

  for (final (name, afterSaving) in [('closing the question', null), ('being under 18', 'minor')]) {
    testWidgets('$name leaves the payment proof to be typed in', (tester) async {
      final server = _Server('unknown')..afterSaving = afterSaving ?? 'adult';
      await _pickPaymentScreenshot(tester, server);
      if (afterSaving == null) {
        await _tap(tester, find.text('Cancel'));
      } else {
        await _answer(tester);
      }
      await _letTheAppCarryOn(tester);
      expect(server.countTo('/payments/submissions/scan'), 0);
      expect(find.text('Screenshot added'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.textContaining('Reading'), findsNothing);
    });
  }

  testWidgets('a server that does not know the question is left to decide', (tester) async {
    final server = _Server('adult')..oldServer = true;
    await _openDiet(tester, server);
    await _tap(tester, find.text('Personalise with AI'));
    expect(find.text(question), findsNothing);
    expect(server.countTo('/ai/diet/suggest'), 1);
  });
}
