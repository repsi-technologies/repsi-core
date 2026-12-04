import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/activity/data/activity_outbox.dart';
import 'package:mobile/features/activity/data/activity_payload.dart';
import 'package:mobile/features/activity/data/local_store.dart';
import 'package:mobile/features/activity/engine/activity_kind.dart';
import 'package:mobile/features/activity/engine/polyline_codec.dart';
import 'package:mobile/features/activity/engine/track_point.dart';
import 'package:mobile/features/activity/recording/activity_recorder.dart';
import 'package:mobile/features/activity/recording/location_source.dart';
import 'package:mobile/features/activity/recording/recording_journal.dart';

const _mPerDegLat = 111194.93;

class FakeLocation implements LocationSource {
  final controller = StreamController<TrackPoint>.broadcast();
  LocationAccess access = LocationAccess.granted;

  @override
  Future<LocationAccess> ensureAccess() async => access;

  final rawRequests = <bool>[];
  @override
  Stream<TrackPoint> positions({bool rawGps = false}) {
    rawRequests.add(rawGps);
    return controller.stream;
  }

  TrackPoint? nextFix;
  @override
  Future<TrackPoint?> currentFix() async => nextFix;

  @override
  Future<void> openSettings(LocationAccess access) async {}

  final quick = StreamController<TrackPoint>.broadcast();
  @override
  Stream<TrackPoint> quickFixes() => quick.stream;
}

class Clock {
  DateTime now = DateTime.utc(2026, 12, 3, 6);
  DateTime call() => now;
}

TrackPoint fixAt(DateTime t, double metresNorth, {double accuracy = 5}) =>
    TrackPoint(lat: 12.97 + metresNorth / _mPerDegLat, lng: 77.59, time: t, accuracy: accuracy, altitude: 920, speed: 3);

void main() {
  late FakeLocation gps;
  late Clock clock;
  late MemoryTextStore store;

  ActivityRecorder newRecorder() => ActivityRecorder(
        location: gps,
        journal: Future.value(RecordingJournal(store)),
        clock: clock.call,
      );

  /// Simulates [seconds] of running at 3 m/s from [fromMetres]: one fix per second.
  Future<double> runFor(ActivityRecorder r, int seconds, double fromMetres) async {
    var m = fromMetres;
    for (var i = 0; i < seconds; i++) {
      clock.now = clock.now.add(const Duration(seconds: 1));
      m += 3;
      gps.controller.add(fixAt(clock.now, m));
      await Future<void>.delayed(Duration.zero);
    }
    return m;
  }

  setUp(() {
    gps = FakeLocation();
    clock = Clock();
    store = MemoryTextStore();
  });

  test('records, pauses (time and distance excluded) and finishes', () async {
    final r = newRecorder();
    await r.prepare(ActivityKind.run);
    expect(r.state.status, RecorderStatus.acquiring);
    gps.controller.add(fixAt(clock.now, 0, accuracy: 8));
    await Future<void>.delayed(Duration.zero);
    expect(r.state.gpsReady, isTrue);

    await r.start();
    gps.controller.add(fixAt(clock.now, 0));
    await Future<void>.delayed(Duration.zero);
    var m = await runFor(r, 100, 0);
    r.pause();
    clock.now = clock.now.add(const Duration(minutes: 5)); // waiting at a shop
    r.resume();
    m += 50; // walked away 50 m while paused: not counted
    gps.controller.add(fixAt(clock.now, m));
    await Future<void>.delayed(Duration.zero);
    await runFor(r, 100, m);

    final done = await r.finish();
    expect(done, isNotNull);
    expect(done!.elapsedSeconds, 200);
    expect(done.track.distance, closeTo(600, 3));
    expect(r.state.status, RecorderStatus.finished);
    r.dispose();
  });

  test('a killed app is restored from the journal, paused, with the same numbers', () async {
    final r = newRecorder();
    await r.prepare(ActivityKind.run);
    await r.start();
    gps.controller.add(fixAt(clock.now, 0));
    await runFor(r, 120, 0);
    final before = r.state.distance;
    r.dispose(); // app goes away; dispose flushes the buffered fixes
    await Future<void>.delayed(Duration.zero);

    clock.now = clock.now.add(const Duration(minutes: 3));
    final revived = newRecorder();
    expect(await revived.restore(), isTrue);
    expect(revived.state.status, RecorderStatus.paused);
    expect(revived.state.recovered, isTrue);
    expect(revived.state.distance, closeTo(before, 0.01));
    // Elapsed stops at the last known moment: the 3 dead minutes count as paused.
    expect(revived.state.elapsedSeconds, 120);

    revived.resume();
    await runFor(revived, 10, 360);
    final done = await revived.finish();
    expect(done!.clientRef, startsWith('gps-'));
    expect(done.elapsedSeconds, 130);
    revived.dispose();
  });

  test('GPS states: usable at 40 m, ready at 15 m, signal lost after 15 s without fixes', () async {
    final r = newRecorder();
    await r.prepare(ActivityKind.run);
    gps.controller.add(fixAt(clock.now, 0, accuracy: 40));
    await Future<void>.delayed(Duration.zero);
    expect(r.state.gpsUsable, isTrue);
    expect(r.state.gpsReady, isFalse);
    gps.controller.add(fixAt(clock.now.add(const Duration(seconds: 1)), 0, accuracy: 15));
    await Future<void>.delayed(Duration.zero);
    expect(r.state.gpsReady, isTrue);

    await r.start();
    await runFor(r, 5, 0);
    expect(r.state.signalLost, isFalse);
    clock.now = clock.now.add(const Duration(seconds: 20)); // tunnel: no fixes
    r.pause();
    r.resume();
    expect(r.state.signalLost, isTrue);
    await runFor(r, 1, 100);
    expect(r.state.signalLost, isFalse);
    r.dispose();
  });

  test('denied permission is reported, not recorded', () async {
    gps.access = LocationAccess.deniedForever;
    final r = newRecorder();
    await r.prepare(ActivityKind.walk);
    expect(r.state.status, RecorderStatus.needsPermission);
    expect(r.state.access, LocationAccess.deniedForever);
    r.dispose();
  });

  test('discard removes the journal', () async {
    final r = newRecorder();
    await r.prepare(ActivityKind.ride);
    await r.start();
    await r.discard();
    expect(await RecordingJournal(store).load(), isNull);
    expect(r.state.status, RecorderStatus.idle);
    r.dispose();
  });

  test('indoor sessions record time without GPS', () async {
    final r = newRecorder();
    await r.prepare(ActivityKind.indoorRide);
    await r.start();
    clock.now = clock.now.add(const Duration(minutes: 30));
    final done = await r.finish();
    final payload = buildActivityPayload(done!, const ActivityDetails(title: ''));
    expect(payload['activity_type'], 'cycling');
    expect(payload['session_type'], 'Indoor');
    expect(payload['duration_seconds'], 1800);
    expect(payload['moving_seconds'], 1800);
    expect(payload.containsKey('stream'), isFalse);
    expect(payload.containsKey('best_efforts'), isFalse);
    expect(payload['source'], 'manual');
    r.dispose();
  });

  test('payload: stream matches points, times never go back, title default, visibility', () async {
    final r = newRecorder();
    await r.prepare(ActivityKind.run);
    await r.start();
    gps.controller.add(fixAt(clock.now, 0));
    await runFor(r, 400, 0); // 1.2 km
    final done = await r.finish();
    final p = buildActivityPayload(done!, const ActivityDetails(title: '  ', visibility: 'public'));
    final stream = p['stream'] as Map<String, dynamic>;
    final pts = decodePolyline(stream['polyline'] as String);
    final times = stream['times'] as List<int>;
    expect(pts.length, times.length);
    for (var i = 1; i < times.length; i++) {
      expect(times[i], greaterThanOrEqualTo(times[i - 1]));
    }
    expect(p['title'], endsWith(' run'));
    expect(p['visibility'], 'public');
    expect(p['is_private'], isFalse);
    expect((p['best_efforts'] as Map).containsKey('1k'), isTrue);
    expect((p['splits'] as List).first['index'], 1);
    r.dispose();
  });

  group('outbox', () {
    Map<String, dynamic> payload(String ref) => {'client_ref': ref, 'title': 'Run'};

    test('keeps the activity until the server confirms it', () async {
      var online = false;
      final outbox = ActivityOutbox(store, (p) async {
        if (!online) throw DioException(requestOptions: RequestOptions(path: '/x'), type: DioExceptionType.connectionError);
        return {'id': 'srv-1', ...p};
      });
      await outbox.add(payload('gps-1'));
      final (first, _) = await outbox.send('gps-1');
      expect(first, UploadResult.offline);
      expect(await outbox.pending(), hasLength(1));

      online = true;
      expect(await outbox.flush(), 1);
      expect(await outbox.pending(), isEmpty);
    });

    test('a 422 is kept as failed with the reason, never dropped', () async {
      final outbox = ActivityOutbox(store, (p) async {
        final req = RequestOptions(path: '/x');
        throw DioException(
          requestOptions: req,
          response: Response(requestOptions: req, statusCode: 422, data: {'detail': 'GPS route is longer than the activity.'}),
          type: DioExceptionType.badResponse,
        );
      });
      await outbox.add(payload('gps-2'));
      final (result, _) = await outbox.send('gps-2');
      expect(result, UploadResult.rejected);
      expect(await outbox.pending(), isEmpty);
      final failed = await outbox.failed();
      expect(failed.single.error, 'GPS route is longer than the activity.');
      expect(failed.single.payload['client_ref'], 'gps-2');
    });

    test('401 and 500 are retried later, not failed', () async {
      for (final code in [401, 500, 429]) {
        final outbox = ActivityOutbox(store, (p) async {
          final req = RequestOptions(path: '/x');
          throw DioException(requestOptions: req, response: Response(requestOptions: req, statusCode: code), type: DioExceptionType.badResponse);
        });
        await outbox.add(payload('gps-$code'));
        final (result, _) = await outbox.send('gps-$code');
        expect(result, UploadResult.offline, reason: '$code');
      }
    });
  });

  test('journal skips a torn last line', () async {
    final j = RecordingJournal(store);
    await j.begin(JournalStart(clientRef: 'gps-9', kind: ActivityKind.walk, startedAt: clock.now));
    j.add(JournalFix(fixAt(clock.now, 0)));
    await j.flush();
    await store.append(RecordingJournal.fileName, '{"e":"fix","la":12.9'); // crash mid-write
    final events = await j.load();
    expect(events, hasLength(2));
  });

  test('quick first fix shows a position and allows start without entering the track', () async {
    final r = newRecorder();
    await r.prepare(ActivityKind.run);
    gps.quick.add(fixAt(clock.now, 0, accuracy: 9999)); // cached last-known
    await Future<void>.delayed(Duration.zero);
    expect(r.lastFix, isNotNull);
    expect(r.state.gpsAccuracy, isNull); // stale fix never counts as accuracy
    gps.quick.add(fixAt(clock.now, 0, accuracy: 40));
    await Future<void>.delayed(Duration.zero);
    expect(r.state.gpsAccuracy, 40);
    gps.controller.add(fixAt(clock.now, 0, accuracy: 6));
    await Future<void>.delayed(Duration.zero);
    expect(r.state.gpsAccuracy, 6);
    await r.start();
    expect(r.state.distance, 0);
    r.dispose();
  });

  test('a silent GPS stream is polled, then restarted on the other provider', () async {
    final r = newRecorder();
    await r.prepare(ActivityKind.run);
    await r.start();
    clock.now = clock.now.add(const Duration(seconds: 7));
    gps.nextFix = fixAt(clock.now, 0, accuracy: 8);
    await r.checkSignal();
    expect(r.lastFix, isNotNull, reason: 'the one-shot poll fills in for the stalled stream');
    expect(r.state.signalLost, isFalse);

    gps.nextFix = null;
    clock.now = clock.now.add(const Duration(seconds: 13));
    await r.checkSignal();
    expect(r.restarts, 1);
    expect(gps.rawRequests.last, isTrue, reason: 'second attempt uses raw satellite GPS');
    await r.discard();
  });
}
