import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/app/theme/app_theme.dart';
import 'package:mobile/core/api/api_client.dart';
import 'package:mobile/core/storage/secure_storage_service.dart';
import 'package:mobile/features/activity/views/activity_history_view.dart';
import 'package:mobile/features/activity/views/activity_progress_view.dart';
import 'package:mobile/features/activity/views/personal_records_view.dart';
import 'package:mobile/features/activity/data/activity_outbox.dart';
import 'package:mobile/features/activity/data/local_store.dart';
import 'package:mobile/features/activity/engine/activity_kind.dart';
import 'package:mobile/features/activity/engine/track_accumulator.dart';
import 'package:mobile/features/activity/engine/track_point.dart';
import 'package:mobile/features/activity/providers/activity_providers.dart';
import 'package:mobile/features/activity/recording/activity_recorder.dart';
import 'package:mobile/features/activity/views/activity_summary_view.dart';

const _mPerDegLat = 111194.93;

/// An indoor ride: no map tiles to fetch in a widget test, same save path as GPS.
FinishedRecording _indoor() {
  final start = DateTime.utc(2026, 12, 3, 6, 30);
  return FinishedRecording(
    clientRef: 'gps-test-1',
    kind: ActivityKind.indoorRide,
    startedAt: start,
    finishedAt: start.add(const Duration(minutes: 40)),
    elapsedSeconds: 2400,
    track: TrackAccumulator(ActivityKind.indoorRide),
  );
}

FinishedRecording _run() {
  final start = DateTime.utc(2026, 12, 3, 0, 30);
  final t = TrackAccumulator(ActivityKind.run);
  for (var s = 0; s <= 700; s++) {
    t.add(TrackPoint(lat: 12.97 + 3 * s / _mPerDegLat, lng: 77.59, time: start.add(Duration(seconds: s)), accuracy: 5, altitude: 900 + s * 0.05, speed: 3));
  }
  return FinishedRecording(
    clientRef: 'gps-test-2',
    kind: ActivityKind.run,
    startedAt: start,
    finishedAt: start.add(const Duration(seconds: 700)),
    elapsedSeconds: 700,
    track: t,
  );
}

Future<(MemoryTextStore, List<Map<String, dynamic>>)> _pump(WidgetTester tester, FinishedRecording r, {bool online = true}) async {
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final store = MemoryTextStore();
  final uploads = <Map<String, dynamic>>[];
  await tester.pumpWidget(ProviderScope(
    overrides: [
      activityStoreProvider.overrideWith((ref) async => store),
      activityOutboxProvider.overrideWith((ref) async => ActivityOutbox(store, (p) async {
            if (!online) throw DioException(requestOptions: RequestOptions(path: '/'), type: DioExceptionType.connectionError);
            uploads.add(p);
            return {'id': 'srv', ...p};
          })),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      home: Builder(
        builder: (ctx) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => Navigator.of(ctx).push(MaterialPageRoute(builder: (_) => ActivitySummaryView(recording: r))),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return (store, uploads);
}

void main() {
  main3();

  testWidgets('saving uploads the activity as private, with the chosen title and indoor distance', (tester) async {
    final (store, uploads) = await _pump(tester, _indoor());
    expect(find.text('Save activity'), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.enterText(find.widgetWithText(TextField, 'Name'), 'Spin class');
    await tester.enterText(find.widgetWithText(TextField, 'Distance from the machine (km, optional)'), '18.5');
    expect(find.text('Followers'), findsNothing); // nobody follows anyone, so there is no choice to make
    expect(find.textContaining('Private to you'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Save activity'));
    await tester.pumpAndSettle();

    expect(uploads, hasLength(1));
    final p = uploads.single;
    expect(p['title'], 'Spin class');
    expect(p['visibility'], 'private');
    expect(p['session_type'], 'Indoor');
    expect(p['distance_meters'], 18500);
    expect(await store.list('out_'), isEmpty); // confirmed → removed from the outbox
    expect(find.text('Activity saved.'), findsOneWidget);
  });

  testWidgets('offline save keeps the activity in the outbox', (tester) async {
    final (store, uploads) = await _pump(tester, _indoor(), online: false);
    await tester.tap(find.widgetWithText(FilledButton, 'Save activity'));
    await tester.pumpAndSettle();
    expect(uploads, isEmpty);
    expect(await store.list('out_'), ['out_gps-test-1.json']);
    expect(find.textContaining('upload when you are back online'), findsOneWidget);
  });

  testWidgets('GPS run summary shows splits, best efforts and charts without overflow', (tester) async {
    await _pump(tester, _run());
    expect(tester.takeException(), isNull);
    expect(find.text('Pace of every km'), findsOneWidget);
    expect(find.text('Best efforts'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Elevation'), 300);
    expect(find.text('Pace'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

// ── Phase 3 screens ───────────────────────────────────────────────────────

class _FakeHistory extends ActivityHistoryNotifier {
  _FakeHistory(this.pages) : super(ApiClient(storage: SecureStorageService()), null);
  final List<List<Map<String, dynamic>>> pages;
  int served = 0;

  @override
  Future<void> refresh() async {
    served = 1;
    state = ActivityHistoryState(items: pages.first, nextBefore: pages.length > 1 ? 'x' : null, loadedOnce: true);
  }

  @override
  Future<void> loadMore() async {
    if (served >= pages.length) return;
    state = ActivityHistoryState(
      items: [...state.items, ...pages[served]],
      nextBefore: served + 1 < pages.length ? 'x' : null,
      loadedOnce: true,
    );
    served++;
  }
}

Map<String, dynamic> _act(int i) => {
      'id': 'a$i',
      'title': 'Morning run with a rather long title number $i',
      'activity_type': i.isEven ? 'running' : 'strength',
      'started_at': '2026-11-${(i % 28) + 1}T01:00:00Z',
      'distance_meters': i.isEven ? 5004.0 : null,
      'moving_seconds': 1668,
      'duration_seconds': 1700,
      'avg_pace_sec_per_km': i.isEven ? 333 : null,
      'total_volume_kg': i.isEven ? 0 : 4200,
      'summary_polyline': i.isEven ? '_p~iF~ps|U_ulLnnqC_mqNvxq`@' : null,
      'visibility': i % 3 == 0 ? 'private' : 'followers',
      'metadata': <String, dynamic>{},
    };

Map<String, dynamic> _stats() => {
      'period': 'week',
      'sport': 'all',
      'buckets': [
        for (var i = 0; i < 12; i++)
          {
            'start': DateTime.utc(2026, 9, 7).add(Duration(days: 7 * i)).toIso8601String().substring(0, 10),
            'distance_m': i * 4200.0,
            'moving_s': i * 1500,
            'count': i % 3,
            'elevation_m': i * 12.0,
            'avg_pace_sec_per_km': i.isEven ? 330 - i : null,
          },
      ],
      'totals': {'distance_m': 277200.0, 'moving_s': 99000, 'count': 12, 'elevation_m': 792.0},
      'consistency': 0.67,
      'all_time': {
        'running': {'distance_m': 512000.0, 'moving_s': 180000, 'count': 90, 'elevation_m': 3000.0},
        'cycling': {'distance_m': 1200000.0, 'moving_s': 200000, 'count': 40, 'elevation_m': 9000.0},
      },
      'longest': {'activity_id': 'a2', 'title': 'Sunday long ride to Nandi Hills', 'distance_m': 120000.0, 'activity_type': 'cycling'},
      'streak': {'current_weeks': 4, 'best_weeks': 11},
    };

Map<String, dynamic> _records() => {
      'running': [
        for (final k in ['400m', '1k', '1mi', '5k', '10k', 'half_marathon'])
          {'key': k, 'unit': 'seconds', 'value': 1500, 'activity_id': 'a2', 'title': 'Run', 'achieved_at': '2026-11-02T01:00:00', 'history': [{}, {}]},
        {'key': 'longest', 'unit': 'meters', 'value': 21300.0, 'activity_id': 'a2', 'title': 'Run', 'achieved_at': '2026-11-02T01:00:00', 'history': [{}]},
      ],
    };

Widget _app(Widget home, {bool dark = false, List<Override> overrides = const []}) => ProviderScope(
      key: UniqueKey(), // fresh container, so changed overrides take effect
      overrides: overrides,
      child: MaterialApp(theme: dark ? AppTheme.dark() : AppTheme.light(), home: home),
    );

void main3() {
  for (final size in const [Size(320, 640), Size(412, 915)]) {
    for (final dark in const [false, true]) {
      final tag = '${size.width.toInt()}px${dark ? ' dark' : ''}';

      testWidgets('history lists, pages and opens without overflow ($tag)', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final fake = _FakeHistory([
          [for (var i = 0; i < 12; i++) _act(i)],
          [for (var i = 12; i < 20; i++) _act(i)],
        ]);
        await tester.pumpWidget(_app(
          const ActivityHistoryView(),
          dark: dark,
          overrides: [
            activityHistoryProvider.overrideWith((ref, sport) => fake),
            activityStoreProvider.overrideWith((ref) async => MemoryTextStore()),
          ],
        ));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.textContaining('number 0'), findsOneWidget);
        await tester.drag(find.byType(ListView).last, const Offset(0, -3000));
        await tester.pumpAndSettle();
        expect(fake.state.items.length, 20);
        expect(tester.takeException(), isNull);
      });

      testWidgets('progress dashboard renders charts, streak and all-time ($tag)', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(_app(
          const ActivityProgressView(),
          dark: dark,
          overrides: [activityStatsProvider.overrideWith((ref, q) async => _stats())],
        ));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Last 12 weeks'), findsOneWidget);
        await tester.scrollUntilVisible(find.text('Personal records'), 300);
        expect(find.text('week streak'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('records list and empty state ($tag)', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(_app(
          const PersonalRecordsView(),
          dark: dark,
          overrides: [personalRecordsProvider.overrideWith((ref) async => _records())],
        ));
        await tester.pumpAndSettle();
        expect(find.text('Half marathon'), findsOneWidget);
        await tester.scrollUntilVisible(find.text('21.30 km'), 200);
        expect(find.text('21.30 km'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(_app(
          const PersonalRecordsView(),
          dark: dark,
          overrides: [personalRecordsProvider.overrideWith((ref) async => <String, dynamic>{})],
        ));
        await tester.pumpAndSettle();
        expect(find.text('No records yet'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
