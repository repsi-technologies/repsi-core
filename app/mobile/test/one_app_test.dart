import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/app/theme/app_theme.dart';
import 'package:mobile/core/api/api_client.dart';
import 'package:mobile/core/providers/api_provider.dart';
import 'package:mobile/core/storage/secure_storage_service.dart';
import 'package:mobile/features/auth/views/support_mode.dart';
import 'package:mobile/features/member/presentation/views/member_classes_view.dart';
import 'package:mobile/features/owner_tools/records/gym_access_views.dart';
import 'package:mobile/features/trainer/views/trainer_records_views.dart';

/// Screens that were only on the web dashboard before 0.4.0.
class _Server implements HttpClientAdapter {
  _Server(this.routes);
  final Map<String, Object?> routes;
  final sent = <String, Object?>{};

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? body, Future<void>? cancel) async {
    final key = '${o.method} ${o.path}';
    sent[key] = o.data;
    return ResponseBody.fromString(jsonEncode(routes[key] ?? {'detail': 'no route $key'}), routes.containsKey(key) ? 200 : 404,
        headers: {Headers.contentTypeHeader: ['application/json']});
  }

  @override
  void close({bool force = false}) {}
}

Future<void> _pump(WidgetTester tester, Widget screen, _Server server) async {
  tester.view.physicalSize = const Size(390, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final api = ApiClient(storage: SecureStorageService());
  api.dio.interceptors.clear();
  api.dio.httpClientAdapter = server;
  await tester.pumpWidget(ProviderScope(
    overrides: [apiClientProvider.overrideWithValue(api)],
    child: MaterialApp(theme: AppTheme.light(), home: screen),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a member books a class', (tester) async {
    final server = _Server({
      'GET /classes/my-bookings': [],
      'GET /classes/sessions': [
        {'id': 's1', 'class_name': 'Zumba', 'starts_at': '2026-12-21T01:30:00Z', 'spots_left': 3, 'my_booking': null},
      ],
      'POST /classes/sessions/s1/book': {'id': 'b1', 'status': 'booked'},
    });
    await _pump(tester, const MemberClassesView(), server);
    expect(find.text('3 places left'), findsOneWidget);
    await tester.tap(find.text('Zumba'));
    await tester.pumpAndSettle();
    expect(server.sent.containsKey('POST /classes/sessions/s1/book'), true);
    expect(find.text('You are booked'), findsOneWidget);
  });

  testWidgets('an owner changes the check-in rules and turns the QR code off', (tester) async {
    final server = _Server({
      'GET /attendance/settings': {
        'gym_closing_time': '22:00', 'max_session_duration_minutes': 240, 'expiry_grace_days': 0,
        'max_visits_per_day': 0, 'qr_rotation_interval_minutes': 0, 'auto_checkout_enabled': true,
      },
      'GET /attendance/qr': {'id': 'q1', 'is_active': true},
      'GET /attendance/biometric/devices': [],
      'PUT /attendance/settings': {},
      'POST /attendance/qr/q1/toggle': {},
    });
    await _pump(tester, const CheckInRulesView(), server);
    await tester.tap(find.text('Check-in rules'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '23:00');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect((server.sent['PUT /attendance/settings'] as Map)['gym_closing_time'], '23:00');
    await tester.tap(find.byTooltip('Options for Check-in QR code'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Turn off'));
    await tester.pumpAndSettle();
    expect(server.sent['POST /attendance/qr/q1/toggle'], {'is_active': false});
  });

  testWidgets('a trainer adds a client note', (tester) async {
    final server = _Server({
      'GET /trainer/clients/m1/notes': [],
      'POST /trainer/clients/m1/notes': {},
    });
    await _pump(tester, const ClientNotesView(memberId: 'm1', memberName: 'Asha'), server);
    await tester.tap(find.text('Add note'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Knee pain on squats');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(server.sent['POST /trainer/clients/m1/notes'], {'content': 'Knee pain on squats'});
  });

  test('only a support token counts as support mode', () {
    String jwt(Map<String, Object?> body) => 'h.${base64Url.encode(utf8.encode(jsonEncode(body)))}.s';
    expect(supportSessionEnds(jwt({'sub': 'u', 'exp': 2000000000, 'imp': 'admin'})), isNotNull);
    expect(supportSessionEnds(jwt({'sub': 'u', 'exp': 2000000000})), isNull);
    expect(supportSessionEnds('nonsense'), isNull);
    expect(supportSessionEnds(null), isNull);
  });
}
