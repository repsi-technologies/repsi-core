import 'activity_kind.dart';
import 'track_point.dart';

/// Why a fix was or wasn't used. Exposed so the live screen can show GPS quality honestly.
enum FixOutcome { accepted, started, inaccurate, duplicate, stationary, jump, paused }

/// Cumulative distance and moving time at an accepted fix: the input for splits and best efforts.
class TrackSample {
  final double distance; // metres from start
  final double movingSeconds;
  final double? altitude;
  const TrackSample(this.distance, this.movingSeconds, this.altitude);
}

/// The whole recording maths in one deterministic, Flutter-free class.
///
/// Feed it every fix and every pause/resume in order. Replaying the same events (from the crash
/// journal) rebuilds exactly the same numbers. Distance only grows between accepted fixes of the
/// same segment; a manual pause or a long signal loss starts a new segment, so the gap is never
/// counted as a straight line.
class TrackAccumulator {
  TrackAccumulator(this.kind);

  final ActivityKind kind;

  static const _maxGapSeconds = 30.0; // longer silences are signal loss, not moving time
  static const _jumpResetAfter = 4; // consecutive "jumps" mean we were wrong, not the GPS
  static const _elevationHysteresis = 3.0;
  static const _autoPauseAfter = 6.0;
  static const _autoResumeAfter = 2.0;

  final List<List<TrackPoint>> segments = [];
  final List<TrackSample> samples = [];

  double distance = 0;
  double movingSeconds = 0;
  double elevationGain = 0;
  double maxSpeed = 0;
  bool manuallyPaused = false;
  bool autoPaused = false;
  TrackPoint? lastFix; // last fix seen, accepted or not (for the GPS chip)

  TrackPoint? _last; // last accepted fix
  bool _newSegment = true;
  int _jumps = 0;
  double? _speedEma;
  double? _elevationBase;
  double _slowFor = 0;
  double _fastFor = 0;

  double get maxAccuracy => kind == ActivityKind.walk || kind == ActivityKind.hike ? 30 : 25;

  /// Current smoothed speed in m/s, 0 when stopped.
  double get currentSpeed => autoPaused || manuallyPaused ? 0 : (_speedEma ?? 0);

  void pause() {
    manuallyPaused = true;
    _newSegment = true;
  }

  void resume() {
    manuallyPaused = false;
    _newSegment = true;
    autoPaused = false;
    _slowFor = 0;
  }

  FixOutcome add(TrackPoint p) {
    lastFix = p;
    if (manuallyPaused) return FixOutcome.paused;
    if (p.accuracy > maxAccuracy) return FixOutcome.inaccurate;

    final last = _last;
    if (last == null || _newSegment) {
      if (last != null && !p.time.isAfter(last.time)) return FixOutcome.duplicate;
      _startSegment(p);
      return FixOutcome.started;
    }

    final dt = p.time.difference(last.time).inMilliseconds / 1000.0;
    if (dt <= 0) return FixOutcome.duplicate;
    final d = distanceBetween(last, p);

    if (d / dt > kind.maxSpeedMps) {
      if (++_jumps >= _jumpResetAfter) {
        // Several "impossible" fixes in a row: the anchor was the bad one (or we lost signal and
        // re-acquired far away). Restart here without counting the gap.
        _startSegment(p);
        return FixOutcome.started;
      }
      return FixOutcome.jump;
    }
    _jumps = 0;

    final measured = p.speed != null && p.speed! >= 0 ? p.speed! : d / dt;
    _speedEma = _speedEma == null ? measured : _speedEma! * 0.6 + measured * 0.4;
    _updateAutoPause(dt);

    // GPS wanders a few metres while standing still: ignore moves smaller than the noise.
    final jitter = (p.accuracy < last.accuracy ? p.accuracy : last.accuracy) * 0.5;
    if (d < (jitter < 2 ? 2 : jitter > 6 ? 6 : jitter)) return FixOutcome.stationary;

    // After a signal gap (tunnel, flyover) the straight line is a lower bound of the real path.
    // Count it like Strava does, but as moving time only if the implied speed says they moved.
    final gap = dt > _maxGapSeconds;
    distance += d;
    if (gap ? d / dt >= kind.stoppedBelowMps : !autoPaused) movingSeconds += dt;
    if (!autoPaused && _speedEma! > maxSpeed) maxSpeed = _speedEma!;
    _climb(p);

    segments.last.add(p);
    samples.add(TrackSample(distance, movingSeconds, p.altitude));
    _last = p;
    return FixOutcome.accepted;
  }

  void _startSegment(TrackPoint p) {
    segments.add([p]);
    samples.add(TrackSample(distance, movingSeconds, p.altitude));
    _last = p;
    _newSegment = false;
    _jumps = 0;
    _speedEma = null;
    _elevationBase = _usableAltitude(p) ?? _elevationBase;
  }

  void _updateAutoPause(double dt) {
    final slow = (_speedEma ?? 0) < kind.stoppedBelowMps;
    if (slow) {
      _slowFor += dt;
      _fastFor = 0;
      if (_slowFor >= _autoPauseAfter) autoPaused = true;
    } else {
      _fastFor += dt;
      _slowFor = 0;
      if (_fastFor >= _autoResumeAfter) autoPaused = false;
    }
  }

  double? _usableAltitude(TrackPoint p) {
    final alt = p.altitude;
    if (alt == null || alt == 0) return null;
    final acc = p.altitudeAccuracy;
    if (acc != null && acc > 15) return null;
    return alt;
  }

  /// Elevation gain with hysteresis: barometer/GPS altitude noise of ±2 m must not add up.
  void _climb(TrackPoint p) {
    final alt = _usableAltitude(p);
    if (alt == null) return;
    final base = _elevationBase;
    if (base == null) {
      _elevationBase = alt;
    } else if (alt - base >= _elevationHysteresis) {
      elevationGain += alt - base;
      _elevationBase = alt;
    } else if (base - alt >= _elevationHysteresis) {
      _elevationBase = alt;
    }
  }

  List<TrackPoint> get allPoints => [for (final s in segments) ...s];

  /// Average moving speed, m/s.
  double get avgSpeed => movingSeconds > 0 ? distance / movingSeconds : 0;

  /// Seconds per km over moving time; null until there is a meaningful distance.
  int? get avgPaceSecPerKm => distance >= 50 && movingSeconds > 0 ? (movingSeconds / distance * 1000).round() : null;

  /// Current pace from smoothed speed; null when stopped.
  int? get currentPaceSecPerKm {
    final s = currentSpeed;
    if (s < kind.stoppedBelowMps) return null;
    return (1000 / s).round();
  }

  /// MET estimate over moving time. Without a body weight, 70 kg is assumed (and said so in UI).
  double calories({double? weightKg}) {
    final hours = movingSeconds / 3600.0;
    return kind.metFor(avgSpeed) * (weightKg ?? 70) * hours;
  }
}
