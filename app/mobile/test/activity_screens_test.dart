import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/app/theme/app_theme.dart';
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
  testWidgets('saving uploads the activity with the chosen title, visibility and indoor distance', (tester) async {
    final (store, uploads) = await _pump(tester, _indoor());
    expect(find.text('Save activity'), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.enterText(find.widgetWithText(TextField, 'Title'), 'Spin class');
    await tester.enterText(find.widgetWithText(TextField, 'Distance from the machine (km, optional)'), '18.5');
    await tester.tap(find.text('Only me'));
    await tester.pump();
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
    expect(find.text('Splits'), findsOneWidget);
    expect(find.text('Best efforts'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Elevation'), 300);
    expect(find.text('Pace'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
