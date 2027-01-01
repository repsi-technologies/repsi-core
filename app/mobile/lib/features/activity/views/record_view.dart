import 'dart:async';
import 'dart:convert';

import 'package:battery_plus/battery_plus.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/platform/power_settings.dart';
import '../../../core/providers/storage_provider.dart';
import '../../auth/providers/auth_provider.dart';
import '../../health/providers/health_provider.dart';
import '../engine/activity_kind.dart';
import '../engine/run_plan.dart';
import '../providers/activity_providers.dart';
import '../recording/activity_recorder.dart';
import '../recording/location_source.dart';
import '../recording/voice_coach.dart';
import '../widgets/activity_format.dart';
import '../widgets/activity_map.dart';
import '../widgets/live_stats.dart';
import '../widgets/run_setup.dart';
import 'activity_summary_view.dart';
import '../../../app/theme/app_spacing.dart';

const _voicePrefKey = 'repsi_activity_voice_cues';
const _awakePrefKey = 'repsi_activity_keep_awake';

/// Start, watch and finish a GPS (or indoor) activity.
class RecordView extends ConsumerStatefulWidget {
  const RecordView({super.key, this.initialKind = ActivityKind.run});

  final ActivityKind initialKind;

  @override
  ConsumerState<RecordView> createState() => _RecordViewState();
}

class _RecordViewState extends ConsumerState<RecordView> {
  final _map = MapController();
  final _voice = VoiceCoach();
  bool _follow = true;
  bool _finishing = false;
  bool _waitedLong = false;
  bool _centered = false;
  bool _showMap = false; // while recording; before Start the map is always there
  RunPlan _plan = const RunPlan();
  Timer? _waitTimer;

  bool _batterySaver = false;
  bool _batteryDismissed = false;
  int? _steps;
  Timer? _stepTimer;

  /// The phone's own step counter since Start. Phones write it every little while, so it may lag.
  Future<void> _readSteps() async {
    final s = ref.read(activityRecorderProvider);
    final from = s.startedAt;
    if (from == null || s.status != RecorderStatus.recording || !s.kind.showsPace) return;
    final steps = await phoneSteps(ref.read, from, DateTime.now());
    if (mounted && steps != null && steps != _steps) setState(() => _steps = steps);
  }

  bool _restricted = false; // Android battery optimisation can stop GPS with the screen off

  Future<void> _checkRestricted() async {
    final free = await PowerSettings.isUnrestricted();
    if (mounted && free == _restricted) setState(() => _restricted = !free);
  }

  /// Battery saver throttles GPS on Android and iOS (Low Power Mode): fixes arrive late or not at
  /// all, which is the usual reason a recording "can't find GPS". Unsupported platforms say no.
  Future<void> _checkBatterySaver() async {
    if (kIsWeb) return;
    try {
      final on = await Battery().isInBatterySaveMode.timeout(const Duration(seconds: 2));
      if (mounted && on != _batterySaver) setState(() => _batterySaver = on);
    } catch (_) {/* not supported here */}
  }

  /// After 3 s of searching, say so: Start itself is never blocked on GPS.
  void _startWaiting() {
    _waitTimer?.cancel();
    _waitedLong = false;
    _waitTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _waitedLong = true);
    });
  }

  bool get _voiceOn => ref.read(sharedPreferencesProvider)?.getBool(_voicePrefKey) ?? true;
  bool get _awakeOn => ref.read(sharedPreferencesProvider)?.getBool(_awakePrefKey) ?? kIsWeb;

  /// Last choices, per person and per sport.
  String _planKey(ActivityKind kind) => 'repsi_run_plan_${ref.read(authProvider).user?.id ?? ''}_${kind.name}';

  void _loadPlan(ActivityKind kind) {
    try {
      final raw = ref.read(sharedPreferencesProvider)?.getString(_planKey(kind));
      _plan = raw == null ? const RunPlan() : RunPlan.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      _plan = const RunPlan();
    }
  }

  void _setPlan(RunPlan plan) {
    setState(() => _plan = plan);
    ref.read(sharedPreferencesProvider)?.setString(_planKey(ref.read(activityRecorderProvider).kind), jsonEncode(plan.toJson()));
  }

  @override
  void initState() {
    super.initState();
    _loadPlan(widget.initialKind);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final recorder = ref.read(activityRecorderProvider.notifier);
      _startWaiting();
      if (!kIsWeb) _stepTimer = Timer.periodic(const Duration(seconds: 20), (_) => _readSteps());
      unawaited(_checkBatterySaver());
      unawaited(_checkRestricted());
      // A recording killed by the OS comes back first; otherwise warm up the GPS. A broken local
      // journal must never leave the screen stuck, so failures fall through to a fresh start.
      var restored = false;
      try {
        restored = await recorder.restore();
      } catch (_) {}
      if (!restored) {
        try {
          await recorder.prepare(widget.initialKind);
        } catch (_) {}
      }
      _applyWakelock();
    });
  }

  @override
  void dispose() {
    _waitTimer?.cancel();
    _stepTimer?.cancel();
    WakelockPlus.disable();
    super.dispose();
  }

  void _applyWakelock() {
    final s = ref.read(activityRecorderProvider);
    final active = s.status == RecorderStatus.recording || s.status == RecorderStatus.paused;
    if (active && _awakeOn) {
      WakelockPlus.enable();
    } else {
      WakelockPlus.disable();
    }
  }

  Future<void> _setPref(String key, bool value) async {
    await ref.read(sharedPreferencesProvider)?.setBool(key, value);
    setState(() {});
    _applyWakelock();
  }

  Future<void> _selectKind(ActivityKind kind) async {
    final recorder = ref.read(activityRecorderProvider.notifier);
    setState(() => _loadPlan(kind));
    await recorder.cancelPrepare();
    if (kind.usesGps && recorder.lastFix == null) setState(_startWaiting);
    await recorder.prepare(kind);
  }

  Future<void> _start() async {
    HapticFeedback.mediumImpact();
    _voice
      ..enabled = _voiceOn
      ..reset();
    await ref.read(activityRecorderProvider.notifier).start(plan: _plan);
    _applyWakelock();
    _voice.say('Activity started');
  }

  Future<void> _finish() async {
    final s = ref.read(activityRecorderProvider);
    if (s.elapsedSeconds < 10 && s.distance < 10) {
      final discard = await _confirm('Too short to save', 'This activity is under 10 seconds. Discard it?', 'Discard');
      if (discard == true) await _discard(confirm: false);
      return;
    }
    setState(() => _finishing = true);
    final done = await ref.read(activityRecorderProvider.notifier).finish();
    await WakelockPlus.disable();
    if (!mounted || done == null) return;
    _voice.say('Activity finished');
    await Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => ActivitySummaryView(recording: done)));
  }

  Future<void> _discard({bool confirm = true}) async {
    if (confirm) {
      final ok = await _confirm('Discard activity?', 'The route and time recorded so far will be deleted.', 'Discard');
      if (ok != true) return;
    }
    await ref.read(activityRecorderProvider.notifier).discard();
    await WakelockPlus.disable();
    if (mounted) Navigator.of(context).maybePop();
  }

  Future<bool?> _confirm(String title, String body, String action) => showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.error),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(action),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(activityRecorderProvider);
    final recorder = ref.read(activityRecorderProvider.notifier);
    final palette = context.palette;

    ref.listen(activityRecorderProvider, (prev, next) {
      if (next.status == RecorderStatus.recording) {
        _voice.onProgress(
          kind: next.kind,
          distance: next.distance,
          elapsed: next.elapsedSeconds,
          avgPace: next.avgPace,
          avgSpeed: next.avgSpeed,
          lastKmPace: next.lastKmPace,
          goalMeters: recorder.plan.goalMeters,
        );
      }
      if (prev?.autoPaused != next.autoPaused && next.status == RecorderStatus.recording) {
        _voice.say(next.autoPaused ? 'Auto paused' : 'Resumed');
      }
      final fix = recorder.lastFix;
      if (_follow && fix != null && prev?.routeVersion != next.routeVersion) {
        try {
          final first = !_centered;
          _centered = true;
          _map.move(LatLng(fix.lat, fix.lng), first ? 16 : _map.camera.zoom);
        } catch (_) {/* map not laid out yet */}
      }
    });

    final started = s.status == RecorderStatus.recording || s.status == RecorderStatus.paused || s.status == RecorderStatus.finished;
    final fix = recorder.lastFix;
    final stats = started && !(_showMap && s.kind.usesGps);

    return PopScope(
      // Leaving mid-activity would orphan a running recorder: pause/finish first.
      canPop: !started,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Finish or discard the activity before leaving.')),
          );
        }
      },
      child: Scaffold(
        backgroundColor: palette.background,
        body: Column(
          children: [
            Expanded(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  if (stats)
                    Positioned.fill(
                      child: SafeArea(
                        bottom: false,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 60),
                          child: Center(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.symmetric(horizontal: 22),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 560),
                                child: LiveStats(state: s, plan: recorder.plan, steps: _steps),
                              ),
                            ),
                          ),
                        ),
                      ),
                    )
                  else if (s.kind.usesGps)
                    Positioned.fill(
                      child: Listener(
                        onPointerDown: (_) => setState(() => _follow = false),
                        child: RouteMap(
                          mapController: _map,
                          follow: true,
                          showEnds: true,
                          segments: [
                            for (final seg in recorder.segments) [for (final p in seg) LatLng(p.lat, p.lng)],
                          ],
                          current: fix == null ? null : LatLng(fix.lat, fix.lng),
                        ),
                      ),
                    )
                  else
                    Positioned.fill(child: _IndoorBackdrop(kind: s.kind)),
                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          _RoundButton(
                            icon: LucideIcons.x,
                            tooltip: started ? 'Discard' : 'Close',
                            onTap: started ? () => _discard() : () => Navigator.of(context).maybePop(),
                          ),
                          const Spacer(),
                          if (s.kind.usesGps) _GpsChip(state: s),
                          if (started && s.kind.usesGps) ...[
                            const SizedBox(width: 8),
                            _RoundButton(
                              icon: _showMap ? LucideIcons.gauge : LucideIcons.map,
                              tooltip: _showMap ? 'Show my numbers' : 'Show the map',
                              onTap: () => setState(() {
                                _showMap = !_showMap;
                                _follow = true;
                                _centered = false;
                              }),
                            ),
                          ],
                          if (s.kind.usesGps && !_follow && !stats) ...[
                            const SizedBox(width: 8),
                            _RoundButton(
                              icon: LucideIcons.locateFixed,
                              tooltip: 'Follow my location',
                              onTap: () {
                                setState(() => _follow = true);
                                if (fix != null) _map.move(LatLng(fix.lat, fix.lng), 16);
                              },
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            _Panel(
              setup: RunSetup(kind: s.kind, plan: _plan, onChanged: _setPlan),
              showNumbers: !stats,
              waitedLong: _waitedLong,
              batterySaver: _batterySaver && !_batteryDismissed,
              onDismissBattery: () => setState(() => _batteryDismissed = true),
              restricted: _restricted,
              onAllowBackground: () async {
                await PowerSettings.openBatterySettings();
                await Future<void>.delayed(const Duration(seconds: 1));
                _checkRestricted();
              },
              onStartWithoutGps: _start,
              steps: _steps,
              state: s,
              finishing: _finishing,
              voiceOn: _voiceOn,
              awakeOn: _awakeOn,
              onKind: _selectKind,
              onStart: _start,
              onPause: () {
                HapticFeedback.selectionClick();
                recorder.pause();
              },
              onResume: () {
                HapticFeedback.selectionClick();
                recorder.resume();
              },
              onFinish: _finish,
              onVoice: (v) => _setPref(_voicePrefKey, v),
              onAwake: (v) => _setPref(_awakePrefKey, v),
              onGrant: () async {
                if (s.access == LocationAccess.denied) {
                  await recorder.prepare(s.kind);
                } else {
                  await recorder.openLocationSettings();
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({
    required this.setup,
    required this.showNumbers,
    required this.state,
    required this.finishing,
    required this.voiceOn,
    required this.awakeOn,
    required this.onKind,
    required this.onStart,
    required this.onPause,
    required this.onResume,
    required this.onFinish,
    required this.onVoice,
    required this.onAwake,
    required this.onGrant,
    this.waitedLong = false,
    this.batterySaver = false,
    this.onDismissBattery,
    this.restricted = false,
    this.onAllowBackground,
    this.onStartWithoutGps,
    this.steps,
  });

  final Widget setup;

  /// False when the numbers already fill the screen above.
  final bool showNumbers;

  /// Steps the phone counted since Start; null when it has no reading.
  final int? steps;

  final bool waitedLong;
  final bool batterySaver;
  final VoidCallback? onDismissBattery;
  final bool restricted;
  final VoidCallback? onAllowBackground;
  final VoidCallback? onStartWithoutGps;
  final RecorderState state;
  final bool finishing;
  final bool voiceOn;
  final bool awakeOn;
  final ValueChanged<ActivityKind> onKind;
  final VoidCallback onStart;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final VoidCallback onFinish;
  final ValueChanged<bool> onVoice;
  final ValueChanged<bool> onAwake;
  final VoidCallback onGrant;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final s = state;
    final recording = s.status == RecorderStatus.recording || s.status == RecorderStatus.paused;

    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(AppSpacing.radiusSheet)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 18),
          child: recording
              ? _live(context)
              : ConstrainedBox(
                  // The choices scroll; Start always stays in view.
                  constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.68),
                  child: _setup(context),
                ),
        ),
      ),
    );
  }

  Widget _setup(BuildContext context) {
    final palette = context.palette;
    final s = state;
    final needsPermission = s.status == RecorderStatus.needsPermission;
    // Never block on GPS. Time is recorded from Start (offline too); the recorder drops imprecise
    // fixes, so the route simply begins once the signal is good.
    final verb = switch (s.kind) {
      ActivityKind.run || ActivityKind.indoorRun => 'Running',
      ActivityKind.walk => 'Walking',
      ActivityKind.hike => 'Hiking',
      ActivityKind.ride || ActivityKind.indoorRide => 'Riding',
    };
    String? hint;
    if (s.kind.usesGps && !s.gpsReady) {
      hint = s.gpsAccuracy == null
          ? (waitedLong
              ? 'Still finding GPS. Start anyway: time is recorded now and your route draws once GPS locks on. Works offline.'
              : 'Finding your location. Outdoors with a clear view of the sky is fastest.')
          : s.gpsUsable
              ? 'GPS is working (±${s.gpsAccuracy!.round()} m). It gets more precise in a minute outdoors.'
              : 'Rough location found (±${s.gpsAccuracy!.round()} m). Start now; GPS sharpens as you move.';
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Ready to move?', style: AppTypography.heading.copyWith(fontSize: 22, fontWeight: FontWeight.w700, color: palette.text)),
        const SizedBox(height: 2),
        const SizedBox(height: 12),
        Row(
          children: [
            for (final k in const [ActivityKind.run, ActivityKind.walk, ActivityKind.hike, ActivityKind.ride]) ...[
              if (k != ActivityKind.run) const SizedBox(width: 8),
              Expanded(child: _KindTile(kind: k, selected: s.kind == k, onTap: () => onKind(k))),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final k in const [ActivityKind.indoorRun, ActivityKind.indoorRide])
              ChoiceChip(
                label: Text(k.label),
                avatar: Icon(_kindIcon(k), size: 15),
                selected: s.kind == k,
                onSelected: (_) => onKind(k),
                selectedColor: palette.primarySoft,
                showCheckmark: false,
                visualDensity: VisualDensity.compact,
                side: BorderSide.none,
              ),
          ],
        ),
        const SizedBox(height: 12),
        setup,
        if (restricted && s.kind.usesGps) ...[
          Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
            decoration: BoxDecoration(color: palette.warningSoft, borderRadius: BorderRadius.circular(AppSpacing.radiusLg)),
            child: Row(children: [
              Icon(LucideIcons.batteryWarning, size: 20, color: palette.warningDark),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Your phone may stop GPS when the screen is off. Set Repsi battery to "Unrestricted" so runs record fully.',
                  style: AppTypography.body.copyWith(fontSize: 13, color: palette.warningDark),
                ),
              ),
              TextButton(onPressed: onAllowBackground, child: const Text('Allow')),
            ]),
          ),
          const SizedBox(height: 12),
        ],
        if (batterySaver && s.kind.usesGps) ...[
          Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
            decoration: BoxDecoration(color: palette.warningSoft, borderRadius: BorderRadius.circular(AppSpacing.radiusLg)),
            child: Row(children: [
              Icon(LucideIcons.batteryWarning, size: 20, color: palette.warningDark),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Battery saver is on. It slows GPS down, so your route can be patchy. Turn it off in quick settings for the best tracking.',
                  style: AppTypography.body.copyWith(fontSize: 13, color: palette.warningDark),
                ),
              ),
              IconButton(
                tooltip: 'Dismiss',
                onPressed: onDismissBattery,
                icon: Icon(LucideIcons.x, size: 18, color: palette.warningDark),
              ),
            ]),
          ),
          const SizedBox(height: 12),
        ],
        if (needsPermission) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: palette.warningSoft, borderRadius: BorderRadius.circular(AppSpacing.radiusLg)),
            child: Row(children: [
              Icon(LucideIcons.mapPinOff, size: 20, color: palette.warningDark),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  switch (s.access) {
                    LocationAccess.serviceOff => 'Location is turned off on this phone. Turn it on to record your route.',
                    LocationAccess.deniedForever => 'Location access is blocked for Repsi. Allow it in Settings → Permissions → Location.',
                    _ => 'Repsi needs your location to record route, distance and pace. Only while you record.',
                  },
                  style: AppTypography.body.copyWith(fontSize: 14, color: palette.warningDark),
                ),
              ),
            ]),
          ),
        ] else
          Container(
            decoration: BoxDecoration(color: palette.surfaceSubtle, borderRadius: BorderRadius.circular(AppSpacing.radiusLg)),
            child: Column(children: [
              _Toggle(icon: LucideIcons.volume2, label: 'Voice updates', value: voiceOn, onChanged: onVoice),
              Divider(height: 1, color: palette.borderLight),
              _Toggle(icon: LucideIcons.sun, label: 'Keep screen on', value: awakeOn, onChanged: onAwake),
            ]),
          ),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        if (needsPermission) ...[
          FilledButton(
            onPressed: onGrant,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54), shape: AppSpacing.buttonShape),
            child: Text(s.access == LocationAccess.denied ? 'Allow location' : 'Open settings'),
          ),
          TextButton(
            onPressed: onStartWithoutGps,
            child: const Text('Start without location (time only)'),
          ),
        ] else ...[
          FilledButton.icon(
            onPressed: onStart,
            icon: const Icon(LucideIcons.play, size: 20),
            label: Text('Start $verb'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
              shape: AppSpacing.buttonShape,
              textStyle: AppTypography.button.copyWith(fontSize: 17, fontWeight: FontWeight.w700),
            ),
          ),
          if (hint != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(LucideIcons.info, size: 14, color: palette.textMuted),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(hint, textAlign: TextAlign.center, style: AppTypography.caption.copyWith(color: palette.textMuted)),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }

  Widget _live(BuildContext context) {
    final palette = context.palette;
    final s = state;
    final paused = s.status == RecorderStatus.paused;
    final pace = s.kind.showsPace;

    String? banner;
    if (s.recovered && paused) {
      banner = 'Repsi was closed by your phone. Your activity was restored: resume or finish.';
    } else if (paused) {
      banner = 'Paused';
    } else if (s.signalLost && s.kind.usesGps) {
      banner = restricted
          ? 'Reconnecting GPS… your phone is limiting Repsi. Tap Allow above, then keep moving.'
          : 'Reconnecting GPS… time keeps recording. Stay outdoors and keep moving.';
    } else if (s.autoPaused) {
      banner = 'Auto-paused: you seem to be stopped';
    }

    final gps = s.kind.usesGps;
    final clock = formatClock(s.elapsedSeconds);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (restricted && gps && s.signalLost)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: onAllowBackground,
              icon: const Icon(LucideIcons.batteryCharging, size: 16),
              label: const Text('Allow'),
            ),
          ),
        if (banner != null)
          Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(color: palette.warningSoft, borderRadius: BorderRadius.circular(AppSpacing.radiusLg)),
            child: Text(banner, textAlign: TextAlign.center, style: AppTypography.bodySmall.copyWith(color: palette.warningDark, fontWeight: FontWeight.w600)),
          ),
        // One number to read at arm's length: how far, or how long when there is no GPS.
        if (showNumbers) ...[
        Semantics(
          label: gps ? 'Distance ${formatKm(s.distance)} km' : 'Elapsed time ${spokenDuration(s.elapsedSeconds)}',
          excludeSemantics: true,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    gps ? formatKm(s.distance) : clock,
                    style: AppTypography.display.copyWith(fontSize: 76, height: 1, fontFeatures: const [FontFeature.tabularFigures()], color: palette.text),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(gps ? 'kilometres' : 'time', style: AppTypography.body.copyWith(fontSize: 18, color: palette.textSecondary)),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            if (gps) ...[
              _Metric(label: 'Time', value: clock, unit: ''),
              _Metric(
                label: pace ? 'Pace' : 'Speed',
                value: pace ? formatPace(s.currentPace) : formatKmh(s.currentSpeed),
                unit: pace ? '/km' : 'km/h',
              ),
              _Metric(
                label: pace ? 'Avg pace' : 'Avg speed',
                value: pace ? formatPace(s.avgPace) : formatKmh(s.avgSpeed),
                unit: pace ? '/km' : 'km/h',
              ),
            ],
            // Steps come from the phone's own counter. No reading, no number.
            if (steps != null && pace)
              _Metric(label: 'Steps', value: '$steps', unit: '')
            else if (gps)
              _Metric(label: 'Climb', value: s.elevationGain.round().toString(), unit: 'm'),
          ],
        ),
        const SizedBox(height: 22),
        ],
        Row(
          children: [
            Expanded(
              child: _LiveButton(
                icon: paused ? LucideIcons.play : LucideIcons.pause,
                label: paused ? 'Resume' : 'Pause',
                color: AppColors.primary,
                foreground: AppColors.onPrimary,
                onTap: finishing ? null : (paused ? onResume : onPause),
              ),
            ),
            // Finish only after Pause: one stray tap in a pocket must not end a run.
            if (paused) ...[
              const SizedBox(width: 12),
              Expanded(
                child: _LiveButton(
                  icon: LucideIcons.flag,
                  label: finishing ? 'Saving…' : 'Finish',
                  color: AppColors.ink,
                  foreground: Colors.white,
                  onTap: finishing ? null : onFinish,
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

IconData _kindIcon(ActivityKind k) => switch (k) {
      ActivityKind.run || ActivityKind.indoorRun => LucideIcons.footprints,
      ActivityKind.walk => LucideIcons.personStanding,
      ActivityKind.hike => LucideIcons.mountain,
      ActivityKind.ride || ActivityKind.indoorRide => LucideIcons.bike,
    };

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value, required this.unit});
  final String label;
  final String value;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Expanded(
      child: Semantics(
        label: '$label $value $unit',
        excludeSemantics: true,
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value,
                  style: AppTypography.heading.copyWith(fontSize: 24, fontWeight: FontWeight.w700, fontFeatures: const [FontFeature.tabularFigures()], color: palette.text)),
            ),
            const SizedBox(height: 2),
            Text(unit.isEmpty ? label : '$label $unit', style: AppTypography.caption.copyWith(color: palette.textSecondary, fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }
}

class _LiveButton extends StatelessWidget {
  const _LiveButton({required this.icon, required this.label, required this.color, required this.foreground, required this.onTap});
  final IconData icon;
  final String label;
  final Color color;
  final Color foreground;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => FilledButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 22),
        label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(62),
          backgroundColor: color,
          foregroundColor: foreground,
          shape: AppSpacing.buttonShape,
          textStyle: AppTypography.button.copyWith(fontSize: 18, fontWeight: FontWeight.w700),
        ),
      );
}

class _Toggle extends StatelessWidget {
  const _Toggle({required this.icon, required this.label, required this.value, required this.onChanged});
  final IconData icon;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return InkWell(
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        child: Row(
          children: [
            Icon(icon, size: 18, color: palette.textSecondary),
            const SizedBox(width: 8),
            Expanded(child: Text(label, style: AppTypography.body.copyWith(fontSize: 14, color: palette.text))),
            Switch.adaptive(value: value, onChanged: onChanged, activeTrackColor: AppColors.primary),
          ],
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.tooltip, required this.onTap});
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: Material(
          color: context.palette.surface,
          shape: const CircleBorder(),
          elevation: 2,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(width: 44, height: 44, child: Icon(icon, size: 20, color: context.palette.text)),
          ),
        ),
      );
}

/// Honest GPS quality: what the last fix said, not a guess.
class _GpsChip extends StatelessWidget {
  const _GpsChip({required this.state});
  final RecorderState state;

  @override
  Widget build(BuildContext context) {
    final acc = state.gpsAccuracy;
    final (label, color) = state.signalLost
        ? ('GPS signal lost', context.palette.error)
        : acc == null
            ? ('Searching for GPS…', AppColors.textMuted)
            : acc <= 20
                ? ('GPS locked ±${acc.round()} m', AppColors.success)
                : acc <= 50
                    ? ('GPS OK ±${acc.round()} m', context.palette.warning)
                    : ('Weak GPS ±${acc.round()} m', context.palette.error);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        boxShadow: [BoxShadow(color: context.palette.shadow, blurRadius: 6)],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text(label, style: AppTypography.caption.copyWith(fontWeight: FontWeight.w600, color: context.palette.text)),
        ],
      ),
    );
  }
}

/// Large, equal-width activity picker (no horizontal scrolling).
class _KindTile extends StatelessWidget {
  const _KindTile({required this.kind, required this.selected, required this.onTap});
  final ActivityKind kind;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final fg = selected ? palette.primaryDark : palette.textSecondary;
    return Semantics(
      selected: selected,
      button: true,
      label: kind.label,
      excludeSemantics: true,
      child: Material(
        color: selected ? palette.primarySoft : palette.surfaceSubtle,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          side: selected ? const BorderSide(color: AppColors.primary, width: 1.5) : BorderSide.none,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(_kindIcon(kind), size: 24, color: fg),
              const SizedBox(height: 6),
              Text(
                kind == ActivityKind.ride ? 'Cycle' : kind.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.caption.copyWith(fontWeight: selected ? FontWeight.w700 : FontWeight.w600, color: selected ? palette.text : palette.textSecondary),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _IndoorBackdrop extends StatelessWidget {
  const _IndoorBackdrop({required this.kind});
  final ActivityKind kind;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: context.palette.surfaceSubtle,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(_kindIcon(kind), size: 56, color: context.palette.textMuted),
              const SizedBox(height: 8),
              Text('${kind.label}: time only, no GPS', style: AppTypography.body.copyWith(color: context.palette.textMuted)),
            ],
          ),
        ),
      );
}
