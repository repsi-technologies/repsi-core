import 'dart:async';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/activity_kind.dart';
import '../engine/efforts.dart';
import '../engine/run_plan.dart';
import '../engine/track_accumulator.dart';
import '../engine/track_point.dart';
import 'location_source.dart';
import 'recording_journal.dart';

enum RecorderStatus { idle, needsPermission, acquiring, recording, paused, finished }

/// Snapshot the live screen renders. Rebuilt on every fix and clock tick.
class RecorderState {
  final RecorderStatus status;
  final ActivityKind kind;
  final DateTime? startedAt;
  final int elapsedSeconds;
  final double distance;
  final double movingSeconds;
  final int? currentPace;
  final int? avgPace;
  final int? kmPace; // the kilometre being run
  final int? lastKmPace; // the last full kilometre
  final double currentSpeed; // m/s
  final double avgSpeed;
  final double elevationGain;
  final double? gpsAccuracy;
  final FixOutcome? lastOutcome;
  final bool autoPaused;
  final bool recovered; // restored from the journal after the app was killed
  final LocationAccess? access;
  final int routeVersion; // bumps when the route changed, so the map redraws only then

  const RecorderState({
    this.status = RecorderStatus.idle,
    this.kind = ActivityKind.run,
    this.startedAt,
    this.elapsedSeconds = 0,
    this.distance = 0,
    this.movingSeconds = 0,
    this.currentPace,
    this.avgPace,
    this.kmPace,
    this.lastKmPace,
    this.currentSpeed = 0,
    this.avgSpeed = 0,
    this.elevationGain = 0,
    this.gpsAccuracy,
    this.lastOutcome,
    this.autoPaused = false,
    this.recovered = false,
    this.access,
    this.routeVersion = 0,
    this.signalLost = false,
  });

  bool get isActive => status == RecorderStatus.recording || status == RecorderStatus.paused || status == RecorderStatus.acquiring;

  /// Precise fix: green chip.
  bool get gpsReady => gpsAccuracy != null && gpsAccuracy! <= 20;

  /// Good enough to start (amber chip). The first metres may be a little off, nothing worse.
  bool get gpsUsable => gpsAccuracy != null && gpsAccuracy! <= 50;

  /// No fix for 15 s while recording (tunnel, building, phone throttling GPS).
  final bool signalLost;
}

/// Everything the summary and the upload need once the user taps Finish.
class FinishedRecording {
  final String clientRef;
  final ActivityKind kind;
  final DateTime startedAt;
  final DateTime finishedAt;
  final int elapsedSeconds;
  final TrackAccumulator track;
  final RunPlan plan;

  const FinishedRecording({
    required this.clientRef,
    required this.kind,
    required this.startedAt,
    required this.finishedAt,
    required this.elapsedSeconds,
    required this.track,
    this.plan = const RunPlan(),
  });
}

/// Records one activity. Works fully offline: fixes go to [TrackAccumulator] and the crash
/// journal; nothing touches the network until the finished activity is handed to the outbox.
class ActivityRecorder extends StateNotifier<RecorderState> {
  ActivityRecorder({
    required LocationSource location,
    required Future<RecordingJournal> journal,
    DateTime Function()? clock,
  })  : _location = location,
        _journalFuture = journal,
        _now = clock ?? (() => DateTime.now().toUtc()),
        super(const RecorderState());

  final LocationSource _location;
  final Future<RecordingJournal> _journalFuture;
  final DateTime Function() _now;

  RecordingJournal? _journal;
  TrackAccumulator? _track;
  StreamSubscription<TrackPoint>? _sub;
  Timer? _ticker;
  Timer? _flusher;
  String? _clientRef;
  DateTime? _startedAt;
  Duration _pausedTotal = Duration.zero;
  DateTime? _pausedAt;
  int _routeVersion = 0;
  RunPlan _plan = const RunPlan();

  /// Goal, type and shoes of the recording in progress.
  RunPlan get plan => _plan;

  double? _warmupAccuracy; // accuracy while acquiring, before recording starts

  Future<RecordingJournal> get _j async => _journal ??= await _journalFuture;

  /// Opens the record screen: asks for location (GPS kinds) and starts warming up the GPS so the
  /// user sees accuracy before pressing Start.
  Future<void> prepare(ActivityKind kind) async {
    if (state.isActive) return;
    state = RecorderState(kind: kind, status: RecorderStatus.acquiring);
    if (!kind.usesGps) return;
    final access = await _location.ensureAccess();
    if (access != LocationAccess.granted) {
      state = RecorderState(kind: kind, status: RecorderStatus.needsPermission, access: access);
      return;
    }
    _listen();
  }

  Future<void> openLocationSettings() => _location.openSettings(state.access ?? LocationAccess.denied);

  StreamSubscription<TrackPoint>? _quickSub;

  void _listen() {
    if (_sub == null && _lastFix == null) {
      _quickSub?.cancel();
      _quickSub = _location.quickFixes().listen(_onQuickFix, onError: (_) {});
    }
    _subscribe();
    _watchdog ??= Timer.periodic(const Duration(seconds: 3), (_) => checkSignal());
  }

  // Phones throttle or silently kill location streams (battery savers, OEM task killers, the
  // fused provider giving up indoors). Like Strava, never trust one stream: poll a single fix
  // when it goes quiet, then restart it, alternating fused and raw satellite GPS on Android.
  Timer? _watchdog;
  bool _rawGps = false;
  bool _polling = false;
  DateTime? _streamStartedAt;
  int restarts = 0;

  void _subscribe() {
    if (_sub != null) return;
    _streamStartedAt = _now();
    _sub = _location.positions(rawGps: _rawGps).listen(
      _onFix,
      onError: (_) => _restartStream(),
      onDone: _restartStream,
    );
  }

  void _restartStream() {
    _sub?.cancel();
    _sub = null;
    if (_watchdog == null) return; // stopped on purpose
    _rawGps = !_rawGps;
    restarts++;
    _subscribe();
  }

  @visibleForTesting
  Future<void> checkSignal() async {
    final now = _now();
    final since = _lastFixAt ?? _streamStartedAt ?? now;
    final quiet = now.difference(since);
    if (quiet >= const Duration(seconds: 6) && !_polling) {
      _polling = true;
      final fix = await _location.currentFix();
      _polling = false;
      if (fix != null && (_lastFixAt == null || _now().difference(_lastFixAt!) >= const Duration(seconds: 2))) {
        _onFix(fix);
      }
    }
    final streamAge = now.difference(_streamStartedAt ?? now);
    if (quiet >= const Duration(seconds: 12) && streamAge >= const Duration(seconds: 12)) _restartStream();
  }

  Future<void> start({RunPlan plan = const RunPlan()}) async {
    final kind = state.kind;
    _plan = plan.forKind(kind);
    final now = _now();
    _clientRef = 'gps-${now.microsecondsSinceEpoch}';
    _startedAt = now;
    _pausedTotal = Duration.zero;
    _pausedAt = null;
    _track = TrackAccumulator(kind);
    try {
      await (await _j).begin(JournalStart(clientRef: _clientRef!, kind: kind, startedAt: now, plan: _plan));
    } catch (_) {
      // Crash recovery is a bonus: a storage failure must never stop the recording itself.
    }
    if (kind.usesGps) {
      try {
        _listen();
      } catch (_) {/* no GPS: time is still recorded */}
    }
    _startTimers();
    _publish(RecorderStatus.recording);
  }

  /// Rebuilds a recording the OS killed. Returns true if one was found; it comes back paused so
  /// the user chooses to resume or finish.
  Future<bool> restore() async {
    if (state.isActive) return true;
    final events = await (await _j).load();
    if (events == null) return false;
    final start = events.first as JournalStart;
    final track = TrackAccumulator(start.kind);
    var paused = Duration.zero;
    DateTime? pausedAt;
    var lastTime = start.startedAt;
    for (final e in events.skip(1)) {
      switch (e) {
        case JournalFix(:final point):
          track.add(point);
          lastTime = point.time;
        case JournalPause(:final at):
          track.pause();
          pausedAt = at;
          lastTime = at;
        case JournalResume(:final at):
          track.resume();
          if (pausedAt != null) paused += at.difference(pausedAt);
          pausedAt = null;
          lastTime = at;
        case JournalStart():
          break;
      }
    }
    _clientRef = start.clientRef;
    _plan = start.plan;
    _startedAt = start.startedAt;
    _track = track;
    // The time the app was dead counts as paused: we can't know they kept going.
    _pausedAt = pausedAt ?? lastTime;
    _pausedTotal = paused;
    if (!track.manuallyPaused) {
      track.pause();
      (await _j).add(JournalPause(_pausedAt!));
      await (await _j).flush();
    }
    state = RecorderState(kind: start.kind, status: RecorderStatus.paused, recovered: true);
    _publish(RecorderStatus.paused, recovered: true);
    if (start.kind.usesGps && await _location.ensureAccess() == LocationAccess.granted) _listen();
    return true;
  }

  void pause() {
    final track = _track;
    if (track == null || state.status != RecorderStatus.recording) return;
    final now = _now();
    track.pause();
    _pausedAt = now;
    _journal?.add(JournalPause(now));
    _journal?.flush();
    _publish(RecorderStatus.paused);
  }

  void resume() {
    final track = _track;
    if (track == null || state.status != RecorderStatus.paused) return;
    final now = _now();
    track.resume();
    if (_pausedAt != null) _pausedTotal += now.difference(_pausedAt!);
    _pausedAt = null;
    _journal?.add(JournalResume(now));
    _journal?.flush();
    _publish(RecorderStatus.recording);
  }

  /// Stops recording and hands the result over. The journal is kept until [clearJournal] is
  /// called after the activity is safely in the outbox.
  Future<FinishedRecording?> finish() async {
    final track = _track;
    if (track == null || _startedAt == null) return null;
    final now = _now();
    final elapsed = _elapsed(now);
    await _stopStreams();
    await (await _j).flush();
    _publish(RecorderStatus.finished);
    return FinishedRecording(
      clientRef: _clientRef!,
      kind: track.kind,
      startedAt: _startedAt!,
      finishedAt: now,
      elapsedSeconds: elapsed,
      track: track,
      plan: _plan,
    );
  }

  Future<void> discard() async {
    await _stopStreams();
    await (await _j).clear();
    _reset();
  }

  /// After the finished activity is written to the outbox.
  Future<void> clearJournal() async {
    await (await _j).clear();
    _reset();
  }

  /// Leaving the record screen before starting: stop warming up the GPS.
  Future<void> cancelPrepare() async {
    if (state.status == RecorderStatus.recording || state.status == RecorderStatus.paused) return;
    await _stopStreams();
    _reset();
  }

  void _reset() {
    _track = null;
    _clientRef = null;
    _plan = const RunPlan();
    _startedAt = null;
    _pausedAt = null;
    _pausedTotal = Duration.zero;
    _warmupAccuracy = null;
    state = RecorderState(kind: state.kind);
  }

  TrackPoint? _lastFix;
  DateTime? _lastFixAt; // wall clock, not the fix's own timestamp

  /// Most recent fix (even before Start), for the "you are here" dot.
  TrackPoint? get lastFix => _lastFix;

  /// Rough position for the map only: a real GPS fix always wins.
  void _onQuickFix(TrackPoint p) {
    if (_lastFixAt != null) return;
    _lastFix = p;
    if (_track == null && state.status == RecorderStatus.acquiring) {
      final acc = p.accuracy < 9999 ? p.accuracy : null;
      _warmupAccuracy ??= acc;
      state = RecorderState(kind: state.kind, status: RecorderStatus.acquiring, gpsAccuracy: _warmupAccuracy, routeVersion: state.routeVersion + 1);
    }
  }

  void _onFix(TrackPoint p) {
    _quickSub?.cancel();
    _quickSub = null;
    _lastFix = p;
    _lastFixAt = _now();
    final track = _track;
    if (track == null) {
      _warmupAccuracy = p.accuracy;
      if (state.status == RecorderStatus.acquiring) {
        state = RecorderState(kind: state.kind, status: RecorderStatus.acquiring, gpsAccuracy: p.accuracy, routeVersion: state.routeVersion + 1);
      }
      return;
    }
    final outcome = track.add(p);
    _journal?.add(JournalFix(p));
    if (outcome == FixOutcome.accepted || outcome == FixOutcome.started) _routeVersion++;
    _publish(state.status, outcome: outcome);
  }

  void _startTimers() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _publish(state.status));
    _flusher?.cancel();
    _flusher = Timer.periodic(const Duration(seconds: 5), (_) => _journal?.flush());
  }

  Future<void> _stopStreams() async {
    _watchdog?.cancel();
    _watchdog = null;
    _ticker?.cancel();
    _flusher?.cancel();
    _ticker = null;
    _flusher = null;
    await _sub?.cancel();
    _sub = null;
    await _quickSub?.cancel();
    _quickSub = null;
  }

  int _elapsed(DateTime now) {
    final start = _startedAt;
    if (start == null) return 0;
    var paused = _pausedTotal;
    if (_pausedAt != null) paused += now.difference(_pausedAt!);
    final s = now.difference(start) - paused;
    return s.isNegative ? 0 : s.inSeconds;
  }

  void _publish(RecorderStatus status, {FixOutcome? outcome, bool? recovered}) {
    final track = _track;
    if (track == null) return;
    if (status == RecorderStatus.recording || status == RecorderStatus.paused) _startTimersIfNeeded();
    final indoor = !track.kind.usesGps;
    final km = indoor || !track.kind.showsPace ? (current: null, last: null) : liveKmPace(track.samples);
    state = RecorderState(
      status: status,
      kind: track.kind,
      startedAt: _startedAt,
      elapsedSeconds: _elapsed(_now()),
      distance: track.distance,
      // Indoor sessions have no GPS: everything that isn't paused is moving time.
      movingSeconds: indoor ? _elapsed(_now()).toDouble() : track.movingSeconds,
      currentPace: track.currentPaceSecPerKm,
      avgPace: track.avgPaceSecPerKm,
      kmPace: km.current,
      lastKmPace: km.last,
      currentSpeed: track.currentSpeed,
      avgSpeed: track.avgSpeed,
      elevationGain: track.elevationGain,
      gpsAccuracy: track.lastFix?.accuracy ?? _warmupAccuracy,
      lastOutcome: outcome ?? state.lastOutcome,
      autoPaused: track.autoPaused && status == RecorderStatus.recording,
      recovered: recovered ?? state.recovered,
      access: state.access,
      routeVersion: _routeVersion,
      signalLost: track.kind.usesGps &&
          status == RecorderStatus.recording &&
          (_lastFixAt == null || _now().difference(_lastFixAt!) > const Duration(seconds: 15)),
    );
  }

  void _startTimersIfNeeded() {
    if (_ticker == null && state.status != RecorderStatus.finished) _startTimers();
  }

  /// The route so far, for the live map.
  List<List<TrackPoint>> get segments => _track?.segments ?? const [];

  @override
  void dispose() {
    _watchdog?.cancel();
    _ticker?.cancel();
    _flusher?.cancel();
    _sub?.cancel();
    _quickSub?.cancel();
    _journal?.flush();
    super.dispose();
  }
}
