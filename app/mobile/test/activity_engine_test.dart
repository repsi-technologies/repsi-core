import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/activity/engine/activity_kind.dart';
import 'package:mobile/features/activity/engine/efforts.dart';
import 'package:mobile/features/activity/engine/polyline_codec.dart';
import 'package:mobile/features/activity/engine/track_accumulator.dart';
import 'package:mobile/features/activity/engine/track_point.dart';

const _mPerDegLat = 111194.93; // haversine metres per degree of latitude (R = 6371008.8)
final _t0 = DateTime.utc(2026, 12, 3, 6);

/// A straight run due north from (12.97, 77.59) (Bengaluru), one fix per [every] seconds.
List<TrackPoint> straight({
  required double speedMps,
  required int seconds,
  int every = 1,
  double startLat = 12.97,
  int startAt = 0,
  double accuracy = 5,
  double? altitude,
  double climbPerSecond = 0,
}) =>
    [
      for (var s = 0; s <= seconds; s += every)
        TrackPoint(
          lat: startLat + speedMps * s / _mPerDegLat,
          lng: 77.59,
          time: _t0.add(Duration(seconds: startAt + s)),
          accuracy: accuracy,
          altitude: altitude == null ? null : altitude + climbPerSecond * s,
          speed: speedMps,
        ),
    ];

TrackAccumulator run(List<TrackPoint> pts, [ActivityKind kind = ActivityKind.run]) {
  final acc = TrackAccumulator(kind);
  for (final p in pts) {
    acc.add(p);
  }
  return acc;
}

void main() {
  group('distance', () {
    test('haversine: 1/1000 degree of latitude ≈ 111.19 m', () {
      expect(haversineMeters(12.97, 77.59, 12.971, 77.59), closeTo(111.19, 0.05));
    });

    test('steady 5 km at 3 m/s: distance, moving time and pace', () {
      final acc = run(straight(speedMps: 3, seconds: 1667)); // 5001 m
      expect(acc.distance, closeTo(5001, 1));
      expect(acc.movingSeconds, closeTo(1667, 1));
      expect(acc.avgPaceSecPerKm, closeTo(333, 1)); // 5:33 /km
      expect(acc.avgSpeed, closeTo(3, 0.01));
      expect(acc.segments, hasLength(1));
    });
  });

  group('GPS filtering', () {
    test('inaccurate fixes are ignored', () {
      final pts = straight(speedMps: 3, seconds: 100);
      final acc = TrackAccumulator(ActivityKind.run);
      for (final p in pts) {
        acc.add(p);
      }
      final before = acc.distance;
      final bad = TrackPoint(lat: 13.5, lng: 77.59, time: _t0.add(const Duration(seconds: 101)), accuracy: 80);
      expect(acc.add(bad), FixOutcome.inaccurate);
      expect(acc.distance, before);
    });

    test('duplicate and out-of-order timestamps are ignored', () {
      final pts = straight(speedMps: 3, seconds: 10);
      final acc = run(pts);
      expect(acc.add(pts.last), FixOutcome.duplicate);
      expect(acc.add(pts[3]), FixOutcome.duplicate);
    });

    test('a single 500 m teleport is rejected without breaking the track', () {
      final pts = straight(speedMps: 3, seconds: 60);
      final spike = TrackPoint(
        lat: pts[30].lat + 500 / _mPerDegLat,
        lng: 77.59,
        time: pts[30].time.add(const Duration(milliseconds: 500)),
        accuracy: 5,
      );
      final acc = TrackAccumulator(ActivityKind.run);
      for (var i = 0; i < pts.length; i++) {
        acc.add(pts[i]);
        if (i == 30) expect(acc.add(spike), FixOutcome.jump);
      }
      expect(acc.distance, closeTo(180, 1));
    });

    test('standing still with GPS wander adds no distance and auto-pauses', () {
      final acc = TrackAccumulator(ActivityKind.run);
      for (var s = 0; s < 60; s++) {
        acc.add(TrackPoint(
          lat: 12.97 + ((s % 3) - 1) * 1.5 / _mPerDegLat, // ±1.5 m wobble
          lng: 77.59,
          time: _t0.add(Duration(seconds: s)),
          accuracy: 8,
          speed: 0.2,
        ));
      }
      expect(acc.distance, 0);
      expect(acc.autoPaused, isTrue);
      expect(acc.movingSeconds, 0);
    });

    test('a 10 minute tunnel is bridged: distance and moving time count the straight line', () {
      final first = straight(speedMps: 3, seconds: 60);
      // 10 minutes in a tunnel, reappears 2 km further.
      final second = straight(speedMps: 3, seconds: 60, startAt: 660, startLat: 12.97 + 2000 / _mPerDegLat);
      final acc = run([...first, ...second]);
      expect(acc.segments.length, 1);
      expect(acc.distance, closeTo(2180, 2));
      expect(acc.movingSeconds, closeTo(720, 2));
    });
  });

  group('GPS re-anchoring', () {
    test('a bad anchor is replaced after repeated impossible jumps', () {
      // First fix is 3 km off (cold-start fix), then a real steady run.
      final bad = TrackPoint(lat: 12.97 - 3000 / _mPerDegLat, lng: 77.59, time: _t0, accuracy: 20);
      final real = straight(speedMps: 3, seconds: 120, startAt: 1);
      final acc = run([bad, ...real]);
      expect(acc.segments.length, 2);
      expect(acc.distance, closeTo(3 * (120 - 4), 4));
    });
  });

  group('city GPS', () {
    test('±40 m fixes are used for runs, and their noise does not inflate distance', () {
      // A real 600 m run reported with 40 m error and ±8 m sideways scatter.
      final acc = TrackAccumulator(ActivityKind.run);
      for (var sec = 0; sec <= 200; sec++) {
        acc.add(TrackPoint(
          lat: 12.97 + 3 * sec / _mPerDegLat,
          lng: 77.59 + ((sec % 2) * 2 - 1) * 8 / 108500,
          time: _t0.add(Duration(seconds: sec)),
          accuracy: 40,
          speed: 3,
        ));
      }
      expect(acc.distance, inInclusiveRange(560, 690));
    });

    test('fixes worse than 45 m are still ignored for runs', () {
      final acc = TrackAccumulator(ActivityKind.run);
      expect(acc.add(TrackPoint(lat: 12.97, lng: 77.59, time: _t0, accuracy: 60)), FixOutcome.inaccurate);
    });
  });

  group('pause and auto-pause', () {
    test('manual pause excludes distance and time travelled while paused', () {
      final pts = straight(speedMps: 3, seconds: 300);
      final acc = TrackAccumulator(ActivityKind.run);
      for (final p in pts) {
        final s = p.time.difference(_t0).inSeconds;
        if (s == 100) acc.pause();
        if (s == 200) acc.resume();
        acc.add(p);
      }
      expect(acc.segments.length, 2);
      // Fixes 0–99 and 200–300: the fix at the pause instant is dropped, the resume fix anchors.
      expect(acc.distance, closeTo(597, 1));
      expect(acc.movingSeconds, closeTo(199, 1));
    });

    test('a 60 s traffic-light stop is not moving time', () {
      final move1 = straight(speedMps: 3, seconds: 120);
      final stopLat = move1.last.lat;
      final stop = [
        for (var s = 121; s <= 180; s++)
          TrackPoint(lat: stopLat, lng: 77.59, time: _t0.add(Duration(seconds: s)), accuracy: 5, speed: 0),
      ];
      final move2 = straight(speedMps: 3, seconds: 120, startAt: 181, startLat: stopLat);
      final acc = run([...move1, ...stop, ...move2]);
      expect(acc.distance, closeTo(720, 3));
      // Standing fixes add nothing; only the ~2 s auto-resume lag is lost.
      expect(acc.movingSeconds, inInclusiveRange(236, 244));
    });

    test('a slow walk is not auto-paused but a slow run is', () {
      final walk = run(straight(speedMps: 0.8, seconds: 120), ActivityKind.walk);
      expect(walk.autoPaused, isFalse);
      final jogSlow = run(straight(speedMps: 0.5, seconds: 120), ActivityKind.run);
      expect(jogSlow.autoPaused, isTrue);
    });
  });

  group('elevation', () {
    test('steady climb is counted, ±2 m noise is not', () {
      final climb = run(straight(speedMps: 3, seconds: 300, altitude: 900, climbPerSecond: 0.1));
      expect(climb.elevationGain, closeTo(30, 3));

      final noisy = TrackAccumulator(ActivityKind.run);
      for (final p in straight(speedMps: 3, seconds: 300)) {
        final s = p.time.difference(_t0).inSeconds;
        noisy.add(TrackPoint(
          lat: p.lat,
          lng: p.lng,
          time: p.time,
          accuracy: 5,
          altitude: 900 + (s.isEven ? 2.0 : -2.0) * 0.6,
        ));
      }
      expect(noisy.elevationGain, 0);
    });
  });

  group('splits and best efforts', () {
    test('negative split: 1st km at 6:00, 2nd at 5:00, partial last split', () {
      final km1 = straight(speedMps: 1000 / 360, seconds: 360);
      final km2 = straight(speedMps: 1000 / 300, seconds: 300, startAt: 360, startLat: km1.last.lat)
          .skip(1)
          .toList();
      final tail = straight(speedMps: 1000 / 300, seconds: 60, startAt: 660, startLat: km2.last.lat)
          .skip(1)
          .toList();
      final acc = run([...km1, ...km2, ...tail]);
      final splits = computeSplits(acc.samples);
      expect(splits, hasLength(3));
      expect(splits[0].seconds, closeTo(360, 2));
      expect(splits[1].seconds, closeTo(300, 2));
      expect(splits[2].distance, closeTo(200, 2));
      expect(splits[2].paceSecPerKm, closeTo(300, 3));
    });

    test('fastest 1 km found anywhere inside the run, 5k needs 5 km', () {
      final slow = straight(speedMps: 2.5, seconds: 400); // 1000 m
      final fast = straight(speedMps: 4, seconds: 250, startAt: 400, startLat: slow.last.lat).skip(1).toList();
      final acc = run([...slow, ...fast]);
      final best = computeBestEfforts(ActivityKind.run, acc.samples);
      expect(best['1k'], closeTo(250, 2));
      expect(best['400m'], closeTo(100, 2));
      expect(best.containsKey('5k'), isFalse);
    });

    test('indoor activities never produce records', () {
      final acc = run(straight(speedMps: 3, seconds: 400), ActivityKind.indoorRun);
      expect(computeBestEfforts(ActivityKind.indoorRun, acc.samples), isEmpty);
    });
  });

  group('calories', () {
    test('30 min at 10 km/h for 70 kg ≈ 343 kcal (MET 9.8)', () {
      final acc = run(straight(speedMps: 10 / 3.6, seconds: 1800));
      expect(acc.calories(weightKg: 70), closeTo(343, 5));
    });
  });

  group('polyline', () {
    test('round-trips Google reference example', () {
      const encoded = '_p~iF~ps|U_ulLnnqC_mqNvxq`@';
      final pts = decodePolyline(encoded);
      expect(pts.first.lat, closeTo(38.5, 1e-5));
      expect(pts.first.lng, closeTo(-120.2, 1e-5));
      expect(encodePolyline(pts), encoded);
    });

    test('simplify keeps a straight line as two points and keeps a corner', () {
      final line = straight(speedMps: 3, seconds: 100);
      expect(simplify(line, 2, pairOf), hasLength(2));
      final corner = [
        ...line,
        for (var s = 1; s <= 100; s++)
          TrackPoint(lat: line.last.lat, lng: 77.59 + s * 3 / 108000, time: _t0.add(Duration(seconds: 100 + s)), accuracy: 5),
      ];
      final simple = simplify(corner, 2, pairOf);
      expect(simple, hasLength(3));
    });
  });

  group('journal replay', () {
    test('TrackPoint json round-trip', () {
      final p = TrackPoint(lat: 12.97, lng: 77.59, time: _t0, accuracy: 4.5, altitude: 920, speed: 3.1);
      final q = TrackPoint.fromJson(p.toJson());
      expect([q.lat, q.lng, q.time, q.accuracy, q.altitude, q.speed], [p.lat, p.lng, p.time, p.accuracy, p.altitude, p.speed]);
    });
  });
}
