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
import 'package:mobile/features/owner_tools/crm/instagram_leads_view.dart';
import 'package:mobile/features/owner_tools/settings/owner_settings_api.dart';
import 'package:mobile/features/owner_tools/workouts/owner_program_editor_view.dart';
import 'package:mobile/features/owner_tools/workouts/owner_workouts_api.dart';

/// Answers every request from [routes] ("METHOD /path") and records what was sent.
class _Server implements HttpClientAdapter {
  _Server(this.routes);
  final Map<String, Object?> routes;
  final sent = <(String, Object?)>[];

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? body, Future<void>? cancel) async {
    final key = '${o.method} ${o.path}';
    sent.add((key, o.data));
    final known = routes.containsKey(key);
    return ResponseBody.fromString(
      jsonEncode(known ? routes[key] : {'detail': 'no route $key'}),
      known ? 200 : 404,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}

  Object? bodyOf(String key) => sent.lastWhere((s) => s.$1 == key).$2;
  bool called(String key) => sent.any((s) => s.$1 == key);
}

ApiClient _client(_Server server) {
  final api = ApiClient(storage: SecureStorageService());
  // Only the transport and the JSON handling are under test here, not the session interceptors.
  api.dio.interceptors.clear();
  api.dio.httpClientAdapter = server;
  return api;
}

Future<void> _pump(WidgetTester tester, Widget screen, _Server server,
    {Size size = const Size(390, 844), List<Override> overrides = const []}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [apiClientProvider.overrideWithValue(_client(server)), ...overrides],
    child: MaterialApp(
      theme: AppTheme.light(),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen)),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

Map<String, Object?> _program({List<Object?> days = const []}) => {
      'id': 'p1',
      'name': 'Strength',
      'description': 'Heavy',
      'objective': 'strength',
      'difficulty': 'advanced',
      'duration_weeks': 8,
      'status': 'draft',
      'can_edit': true,
      'days': days,
      'versions': const [],
    };

void main() {
  group('program editor', () {
    final squat = {
      'id': 'i1',
      'exercise_id': 'e1',
      'exercise_name': 'Back squat',
      'tracking_type': 'weight_reps',
      'position': 0,
      'section': 'main',
      'group_type': null,
      'group_label': null,
      'sets': 5,
      'reps_min': 5,
      'reps_max': 5,
      'target_weight_kg': 82.5,
      'duration_seconds': null,
      'distance_m': null,
      'rest_seconds': 180,
      'tempo': '3-0-1-0',
      'notes': 'Brace',
    };

    testWidgets('saving an opened program sends back everything it had', (tester) async {
      final server = _Server({
        'GET /fitness/programs/p1': _program(days: [
          {
            'id': 'd1',
            'position': 0,
            'name': 'Leg day',
            'is_rest_day': false,
            'notes': 'Warm up',
            'items': [squat]
          },
          {'id': 'd2', 'position': 1, 'name': 'Rest', 'is_rest_day': true, 'notes': null, 'items': const []},
        ]),
        'PUT /fitness/programs/p1': _program(),
      });
      await _pump(tester, const OwnerProgramEditorView(programId: 'p1'), server);
      expect(find.text('5 sets, 5 reps, 82.5 kg, 180 sec rest'), findsOneWidget);

      await tester.tap(find.text('Publish'));
      await tester.pumpAndSettle();

      final body = server.bodyOf('PUT /fitness/programs/p1') as Map;
      expect(body['publish'], true);
      expect(body['name'], 'Strength');
      expect(body['objective'], 'strength');
      expect(body['duration_weeks'], 8);
      final days = body['days'] as List;
      expect(days.map((d) => d['name']), ['Leg day', 'Rest']);
      expect(days[0]['notes'], 'Warm up');
      expect(days[0]['items'][0], {
        for (final k in squat.keys)
          if (!{'id', 'exercise_name', 'tracking_type', 'position'}.contains(k)) k: squat[k],
      });
      expect(find.text('open'), findsOneWidget, reason: 'goes back after saving');
    });

    testWidgets('a training day without exercises cannot be published, and nothing is sent', (tester) async {
      final server = _Server({});
      await _pump(tester, const OwnerProgramEditorView(), server);
      await tester.enterText(find.byType(TextField).first, 'New plan');
      await tester.tap(find.text('Publish'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Day 1 has no exercises'), findsOneWidget);
      expect(server.sent, isEmpty);
    });

    testWidgets('an exercise is picked from the library with starting sets and reps', (tester) async {
      final server = _Server({
        'GET /fitness/exercises': {
          'items': [
            {
              'id': 'e9',
              'scope': 'global',
              'name': 'Plank',
              'category': 'core',
              'difficulty': 'beginner',
              'tracking_type': 'duration',
              'equipment': ['bodyweight'],
              'status': 'active',
              'can_edit': false,
            }
          ],
          'total': 1,
          'page': 1,
          'page_size': 50,
        },
        'POST /fitness/programs': _program(),
      });
      await _pump(tester, const OwnerProgramEditorView(), server);
      await tester.enterText(find.byType(TextField).first, 'Core plan');
      await tester.scrollUntilVisible(find.text('Add exercise'), 200, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text('Add exercise'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Plank'));
      await tester.pumpAndSettle();
      expect(find.text('3 sets, 30 sec, 30 sec rest'), findsOneWidget);

      await tester.tap(find.text('Save draft'));
      await tester.pumpAndSettle();
      final body = server.bodyOf('POST /fitness/programs') as Map;
      expect(body['publish'], false);
      expect((body['days'] as List).single['items'][0]['exercise_id'], 'e9');
    });

    testWidgets('leaving with changes asks first', (tester) async {
      await _pump(tester, const OwnerProgramEditorView(), _Server({}));
      await tester.enterText(find.byType(TextField).first, 'Half done');
      await tester.pump();
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Leave without saving?'), findsOneWidget);
      await tester.tap(find.text('Leave'));
      await tester.pumpAndSettle();
      expect(find.text('open'), findsOneWidget);
    });
  });

  test('editing an exercise keeps the fields the form does not show', () async {
    final server = _Server({
      'PUT /fitness/exercises/e1': {'id': 'e1', 'name': 'Press'}
    });
    const current = GymExercise({
      'id': 'e1',
      'name': 'Old',
      'category': 'chest',
      'primary_muscles': ['chest'],
      'safety_tips': ['Use a spotter'],
      'created_at': 'x',
    });
    await OwnerWorkoutsApi(_client(server)).saveExercise(current, {'name': 'Press'});
    final body = server.bodyOf('PUT /fitness/exercises/e1') as Map;
    expect(body['name'], 'Press');
    expect(body['primary_muscles'], ['chest']);
    expect(body['safety_tips'], ['Use a spotter']);
    expect(body.containsKey('created_at'), false);
  });

  test('closing a gym sends the typed name, and paying uses the one-time link', () async {
    final server = _Server({
      'POST /workspaces/deregister': {'status': 'success'},
      'POST /saas-billing/handoff': {'url': 'https://repsi.app/pay?t=abc', 'expires_at': 'x'},
    });
    final api = OwnerSettingsApi(_client(server));
    await api.closeGym(typedName: 'Iron House', reason: '');
    expect(server.bodyOf('POST /workspaces/deregister'), {'gym_name_confirmation': 'Iron House'});
    expect((await api.checkoutLink()).toString(), 'https://repsi.app/pay?t=abc');
  });

  group('Instagram leads', () {
    Map<String, Object?> status({bool connect = true, bool manage = true, List<Object?> pages = const []}) =>
        {'can_connect': connect, 'can_manage': manage, 'pages': pages};
    final page = {
      'id': 'pg',
      'page_name': 'Iron House',
      'instagram_username': 'ironhouse',
      'status': 'active',
      'last_lead_at': null,
    };

    testWidgets('says plainly when connecting is not open, and still takes a file', (tester) async {
      final server = _Server({
        'GET /crm/instagram': status(connect: false),
        'POST /crm/instagram/import': {'added': 3, 'already_added': 1, 'skipped': 0},
      });
      await _pump(tester, const InstagramLeadsView(), server, overrides: [
        leadsFilePickerProvider.overrideWithValue(() async => (bytes: Uint8List.fromList([1]), name: 'leads.csv')),
      ]);
      expect(find.text('Connect Instagram'), findsNothing);
      expect(find.textContaining('isn’t open yet'), findsOneWidget);

      await tester.tap(find.text('Choose file'));
      await tester.pumpAndSettle();
      expect(server.bodyOf('POST /crm/instagram/import'), isA<FormData>());
      expect(find.text('3 leads added. 1 already in your CRM'), findsOneWidget);
    });

    testWidgets('staff see the pages but cannot connect or disconnect', (tester) async {
      await _pump(
          tester,
          const InstagramLeadsView(),
          _Server({
            'GET /crm/instagram': status(manage: false, pages: [page])
          }));
      expect(find.text('@ironhouse'), findsOneWidget);
      expect(find.byTooltip('Disconnect Iron House'), findsNothing);
      expect(find.text('Get leads now'), findsNothing);
      expect(find.textContaining('Only the gym owner or an admin'), findsOneWidget);
    });

    testWidgets('disconnecting asks first', (tester) async {
      final server = _Server({
        'GET /crm/instagram': status(pages: [page]),
        'DELETE /crm/instagram/pg': null,
      });
      await _pump(tester, const InstagramLeadsView(), server);
      await tester.tap(find.byTooltip('Disconnect Iron House'));
      await tester.pumpAndSettle();
      expect(server.called('DELETE /crm/instagram/pg'), false);
      await tester.tap(find.text('Disconnect'));
      await tester.pumpAndSettle();
      expect(server.called('DELETE /crm/instagram/pg'), true);
    });

    testWidgets('fits a small phone with large text', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _pump(
        tester,
        const InstagramLeadsView(),
        _Server({
          'GET /crm/instagram': status(pages: [
            {...page, 'status': 'reconnect'}
          ]),
        }),
        size: const Size(320, 640),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Connect again'), findsOneWidget);
    });
  });
}
