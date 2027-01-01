import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/providers/storage_provider.dart';
import 'package:mobile/features/activity/data/activity_outbox.dart';
import 'package:mobile/features/activity/data/activity_payload.dart';
import 'package:mobile/features/activity/data/local_store.dart';
import 'package:mobile/features/activity/engine/activity_kind.dart';
import 'package:mobile/features/activity/engine/efforts.dart';
import 'package:mobile/features/activity/engine/run_plan.dart';
import 'package:mobile/features/activity/engine/track_accumulator.dart';
import 'package:mobile/features/activity/engine/track_point.dart';
import 'package:mobile/features/activity/providers/activity_providers.dart';
import 'package:mobile/features/activity/recording/activity_recorder.dart';
import 'package:mobile/features/activity/recording/location_source.dart';
import 'package:mobile/features/activity/recording/recording_journal.dart';
import 'package:mobile/features/activity/recording/voice_coach.dart';
import 'package:mobile/features/activity/views/activity_summary_view.dart';
import 'package:mobile/features/activity/views/record_view.dart';
import 'package:mobile/features/activity/views/share_cards_view.dart';
import 'package:mobile/features/activity/widgets/activity_map.dart';
import 'package:mobile/features/activity/widgets/live_stats.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_personal.dart';

const _mPerDegLat = 111194.93;

class _Gps implements LocationSource {
  final fixes = StreamController<TrackPoint>.broadcast();
  @override
  Future<LocationAccess> ensureAccess() async => LocationAccess.granted;
  @override
  Stream<TrackPoint> positions({bool rawGps = false}) => fixes.stream;
  @override
  Stream<TrackPoint> quickFixes() => const Stream.empty();
  @override
  Future<TrackPoint?> currentFix() async => null;
  @override
  Future<void> openSettings(LocationAccess access) async {}
}

class _Spoken extends VoiceCoach {
  final said = <String>[];
  @override
  Future<void> say(String text) async => said.add(text);
}

void main() {
  final t0 = DateTime.utc(2027, 1, 2, 1);
  TrackPoint at(int s) => TrackPoint(lat: 12.97 + 3 * s / _mPerDegLat, lng: 77.59, time: t0.add(Duration(seconds: s)), accuracy: 5, altitude: 900, speed: 3);

  test('pace of this kilometre and the last one', () {
    List<TrackSample> run(double metres) => [
          for (var d = 0.0; d <= metres; d += 10) TrackSample(d, d <= 1000 ? d * 0.36 : 360 + (d - 1000) * 0.30, null),
        ];
    expect(liveKmPace(run(500)), (current: 360, last: null));
    expect(liveKmPace(run(1020)), (current: null, last: 360)); // too early in the new kilometre
    expect(liveKmPace(run(1500)), (current: 300, last: 360));
    expect(liveKmPace(run(2500)), (current: 300, last: 300));
    expect(liveKmPace(const []), (current: null, last: null));
  });

  test('the voice says the last kilometre, and the goal once', () {
    final v = _Spoken();
    void go(double d, {int? last}) => v.onProgress(kind: ActivityKind.run, distance: d, elapsed: 700, avgPace: 350, avgSpeed: 3, lastKmPace: last, goalMeters: 2500);
    go(1001, last: 345);
    expect(v.said.single, contains('Last kilometre 5 45'));
    go(2002, last: 340);
    go(2501, last: 340);
    go(2600, last: 340);
    expect(v.said.where((s) => s.contains('Goal reached')), hasLength(1));
  });

  test('the plan survives the phone closing the app and goes up with the run', () async {
    final store = MemoryTextStore();
    var now = t0;
    ActivityRecorder recorder(_Gps gps) => ActivityRecorder(location: gps, journal: Future.value(RecordingJournal(store)), clock: () => now);
    final gps = _Gps();
    final first = recorder(gps);
    await first.prepare(ActivityKind.run);
    await first.start(plan: const RunPlan(goalMeters: 5000, type: RunType.easy, shoeId: 's1', shoeName: 'Blue'));
    first.dispose();
    now = t0.add(const Duration(minutes: 1));
    final second = recorder(_Gps());
    expect(await second.restore(), isTrue);
    final done = (await second.finish())!;
    expect((done.plan.goalMeters, done.plan.type, done.plan.shoeName), (5000, RunType.easy, 'Blue'));
    final payload = buildActivityPayload(done, ActivityDetails(title: '', shoeId: done.plan.shoeId));
    expect(payload['shoe_id'], 's1');
    expect(payload['metadata'], {'goal_m': 5000.0, 'run_type': 'easy'});
    expect(payload['title'], endsWith('easy run'));
    second.dispose();
  });

  test('a ride has no run type or shoes, indoors has no distance goal', () {
    const plan = RunPlan(goalMeters: 5000, type: RunType.fast, shoeId: 's');
    expect(plan.forKind(ActivityKind.ride).toJson(), {'goal': 5000.0});
    expect(plan.forKind(ActivityKind.indoorRun).toJson(), {'type': 'fast', 'shoe': 's'});
  });

  Future<void> step(WidgetTester t) async {
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 250));
    }
  }

  for (final (size, dark) in const [(Size(390, 844), false), (Size(320, 568), true)]) {
    testWidgets('choose 5 km and new shoes, run on big numbers, map one tap away (${size.width.toInt()})', (tester) async {
      // No keep-awake plugin in tests.
      tester.binding.defaultBinaryMessenger.setMockMessageHandler('dev.flutter.pigeon.wakelock_plus_platform_interface.WakelockPlusApi.toggle',
          (_) async => const StandardMessageCodec().encodeMessage(<Object?>[null]));
      // Where the map would keep its tiles.
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (_) async => Directory.systemTemp.path);
      final gps = _Gps();
      var now = t0;
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = FakePersonalRepo();
      late ActivityRecorder recorder;
      final tag = '${size.width.toInt()}${dark ? '-dark' : ''}';
      await pumpPersonal(tester, const RecordView(), repo, size: size, dark: dark, overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        activityRecorderProvider.overrideWith((ref) => recorder = ActivityRecorder(location: gps, journal: Future.value(RecordingJournal(MemoryTextStore())), clock: () => now)),
      ]);
      await step(tester);
      await tester.ensureVisible(find.text('5 km'));
      await tester.tap(find.text('5 km'));
      await step(tester);
      await snap(tester, 'run-setup-$tag');
      await tester.ensureVisible(find.text('Easy'));
      await tester.tap(find.text('Easy'));
      await step(tester);
      await tester.ensureVisible(find.text('Shoes'));
      await tester.tap(find.text('Shoes'));
      await step(tester);
      await tester.tap(find.text('Add shoes'));
      await step(tester);
      await tester.enterText(find.widgetWithText(TextField, 'Name'), 'Blue trainers');
      await tester.enterText(find.widgetWithText(TextField, 'Km already run in them (optional)'), '120');
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Add'));
      await step(tester);
      expect(find.text('Blue trainers'), findsOneWidget);
      expect(repo.shoes.single['total_km'], 120);

      await tester.tap(find.text('Start Running'));
      await step(tester);
      expect(find.byType(LiveStats), findsOneWidget);
      expect(find.byType(RouteMap), findsNothing);
      for (var s = 0; s <= 700; s += 1) {
        now = t0.add(Duration(seconds: s));
        gps.fixes.add(at(s));
      }
      await step(tester);
      expect(recorder.state.distance, greaterThan(2000));
      expect(find.textContaining('km left of 5 km'), findsOneWidget);
      expect(find.text('Last km /km'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await snap(tester, 'run-live-$tag');

      await tester.tap(find.byTooltip('Show the map'));
      await step(tester);
      expect(find.byType(RouteMap), findsOneWidget);
      await tester.tap(find.byTooltip('Show my numbers'));
      await step(tester);
      expect(find.byType(LiveStats), findsOneWidget);
      expect(tester.takeException(), isNull);
      expect((recorder.plan.goalMeters, recorder.plan.shoeId), (5000, 'shoe-1'));
      // Remembered for next time.
      expect(prefs.getKeys().where((k) => k.contains('repsi_run_plan')), hasLength(1));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  }

  testWidgets('a saved run goes straight to sharing, without internet too', (tester) async {
    final track = TrackAccumulator(ActivityKind.run);
    for (var s = 0; s <= 700; s++) {
      track.add(at(s));
    }
    final done = FinishedRecording(
        clientRef: 'gps-1', kind: ActivityKind.run, startedAt: t0, finishedAt: t0.add(const Duration(seconds: 700)), elapsedSeconds: 700, track: track, plan: const RunPlan(goalMeters: 2000));
    final store = MemoryTextStore();
    await pumpPersonal(tester, ActivitySummaryView(recording: done), FakePersonalRepo(), overrides: [
      activityStoreProvider.overrideWith((ref) async => store),
      activityOutboxProvider.overrideWith((ref) async =>
          ActivityOutbox(store, (_) async => throw DioException(requestOptions: RequestOptions(path: '/'), type: DioExceptionType.connectionError))),
    ]);
    await step(tester);
    expect(find.text('You reached your 2 km goal'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Save activity'));
    await step(tester);
    await step(tester);
    expect(find.byType(ActivityShareView), findsOneWidget);
    expect(find.textContaining('upload when you are back online'), findsOneWidget);
    expect(find.text('Save to phone'), findsOneWidget);
    await snap(tester, 'share-after-save');
    expect(tester.takeException(), isNull);
  });
}
