import 'activity_kind.dart';
import 'track_accumulator.dart';

class Split {
  final int index; // 1-based
  final double distance; // metres covered in this split (last one may be partial)
  final double seconds; // moving seconds
  final double? elevationDelta;

  const Split(this.index, this.distance, this.seconds, this.elevationDelta);

  int get paceSecPerKm => distance > 0 ? (seconds / distance * 1000).round() : 0;
}

/// Interpolated moving time at [target] metres, given samples sorted by distance.
double? _timeAt(List<TrackSample> s, double target, [int from = 0]) {
  for (var i = from == 0 ? 1 : from; i < s.length; i++) {
    final a = s[i - 1], b = s[i];
    if (b.distance >= target) {
      final span = b.distance - a.distance;
      if (span <= 0) return b.movingSeconds;
      final f = (target - a.distance) / span;
      return a.movingSeconds + f * (b.movingSeconds - a.movingSeconds);
    }
  }
  return null;
}

double? _altAt(List<TrackSample> s, double target) {
  for (final x in s) {
    if (x.distance >= target && x.altitude != null) return x.altitude;
  }
  return null;
}

/// Pace so far in the kilometre being run, and of the last full one. The first 50 m of a
/// kilometre are too short to give an honest pace, so [current] is null there.
({int? current, int? last}) liveKmPace(List<TrackSample> samples) {
  if (samples.length < 2) return (current: null, last: null);
  final total = samples.last.distance;
  final done = total ~/ 1000;
  final from = done == 0 ? 0.0 : _timeAt(samples, done * 1000)!;
  final covered = total - done * 1000;
  return (
    current: covered < 50 ? null : ((samples.last.movingSeconds - from) / covered * 1000).round(),
    last: done == 0 ? null : (from - (done == 1 ? 0 : _timeAt(samples, (done - 1) * 1000)!)).round(),
  );
}

/// Splits every [unit] metres (1000 for km, 1609.344 for miles). A trailing partial split is
/// included when it is at least 10% of a unit, so a 5.05 km run doesn't show a 50 m "split".
List<Split> computeSplits(List<TrackSample> samples, {double unit = 1000}) {
  if (samples.length < 2) return const [];
  final total = samples.last.distance;
  final result = <Split>[];
  var prevT = 0.0;
  var prevD = 0.0;
  double? prevAlt = samples.first.altitude;
  var k = 1;
  while (k * unit <= total) {
    final t = _timeAt(samples, k * unit)!;
    final alt = _altAt(samples, k * unit);
    result.add(Split(k, unit, t - prevT, alt != null && prevAlt != null ? alt - prevAlt : null));
    prevT = t;
    prevD = k * unit;
    prevAlt = alt ?? prevAlt;
    k++;
  }
  final rest = total - prevD;
  if (rest >= unit * 0.1) {
    final alt = samples.last.altitude;
    result.add(Split(k, rest, samples.last.movingSeconds - prevT,
        alt != null && prevAlt != null ? alt - prevAlt : null));
  }
  return result;
}

/// Standard best-effort distances per sport, as personal-record keys → metres.
Map<String, double> bestEffortDistances(ActivityKind kind) => switch (kind) {
      ActivityKind.run => const {
          '400m': 400,
          '1k': 1000,
          '1mi': 1609.344,
          '5k': 5000,
          '10k': 10000,
          'half_marathon': 21097.5,
          'marathon': 42195,
        },
      ActivityKind.ride => const {'5k': 5000, '10k': 10000, '20k': 20000, '40k': 40000},
      ActivityKind.walk => const {'1k': 1000, '5k': 5000},
      _ => const {},
    };

/// Fastest moving time over each distance anywhere inside the activity (sliding window).
/// Only distances the activity fully covers appear. Indoor activities have no GPS track and
/// return nothing: records need a measured route.
Map<String, int> computeBestEfforts(ActivityKind kind, List<TrackSample> samples) {
  final out = <String, int>{};
  if (!kind.usesGps || samples.length < 2) return out;
  final total = samples.last.distance;
  bestEffortDistances(kind).forEach((key, d) {
    if (total < d) return;
    double? best;
    var j = 1;
    for (var i = 0; i < samples.length; i++) {
      final start = samples[i];
      final target = start.distance + d;
      if (target > total) break;
      if (j <= i) j = i + 1;
      while (j < samples.length && samples[j].distance < target) {
        j++;
      }
      if (j >= samples.length) break;
      final a = samples[j - 1], b = samples[j];
      final span = b.distance - a.distance;
      final f = span <= 0 ? 1.0 : (target - a.distance) / span;
      final endT = a.movingSeconds + f * (b.movingSeconds - a.movingSeconds);
      final t = endT - start.movingSeconds;
      if (t > 0 && (best == null || t < best)) best = t;
    }
    // A best effort faster than the sport's speed ceiling is a data error, not a record.
    if (best != null && d / best <= kind.maxSpeedMps) out[key] = best.round();
  });
  return out;
}
