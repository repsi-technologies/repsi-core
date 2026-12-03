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
import '../../../core/providers/storage_provider.dart';
import '../engine/activity_kind.dart';
import '../engine/track_accumulator.dart';
import '../providers/activity_providers.dart';
import '../recording/activity_recorder.dart';
import '../recording/location_source.dart';
import '../recording/voice_coach.dart';
import '../widgets/activity_format.dart';
import '../widgets/activity_map.dart';
import 'activity_summary_view.dart';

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

  bool get _voiceOn => ref.read(sharedPreferencesProvider)?.getBool(_voicePrefKey) ?? true;
  bool get _awakeOn => ref.read(sharedPreferencesProvider)?.getBool(_awakePrefKey) ?? false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final recorder = ref.read(activityRecorderProvider.notifier);
      // A recording killed by the OS comes back first; otherwise warm up the GPS.
      final restored = await recorder.restore();
      if (!restored) await recorder.prepare(widget.initialKind);
      _applyWakelock();
    });
  }

  @override
  void dispose() {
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
    await recorder.cancelPrepare();
    await recorder.prepare(kind);
  }

  Future<void> _start() async {
    HapticFeedback.mediumImpact();
    _voice
      ..enabled = _voiceOn
      ..reset();
    await ref.read(activityRecorderProvider.notifier).start();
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
        );
      }
      if (prev?.autoPaused != next.autoPaused && next.status == RecorderStatus.recording) {
        _voice.say(next.autoPaused ? 'Auto paused' : 'Resumed');
      }
      final fix = recorder.lastFix;
      if (_follow && fix != null && prev?.routeVersion != next.routeVersion) {
        try {
          _map.move(LatLng(fix.lat, fix.lng), _map.camera.zoom);
        } catch (_) {/* map not laid out yet */}
      }
    });

    final started = s.status == RecorderStatus.recording || s.status == RecorderStatus.paused || s.status == RecorderStatus.finished;
    final fix = recorder.lastFix;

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
                children: [
                  if (s.kind.usesGps)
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
                          if (s.kind.usesGps && !_follow) ...[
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
  });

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
        border: Border(top: BorderSide(color: palette.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: recording ? _live(context) : _setup(context),
        ),
      ),
    );
  }

  Widget _setup(BuildContext context) {
    final palette = context.palette;
    final s = state;
    final needsPermission = s.status == RecorderStatus.needsPermission;
    final ready = !s.kind.usesGps || s.gpsReady;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final k in ActivityKind.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(k.label),
                    avatar: Icon(_kindIcon(k), size: 16),
                    selected: k == s.kind,
                    onSelected: (_) => onKind(k),
                    selectedColor: palette.primarySoft,
                    side: BorderSide(color: k == s.kind ? AppColors.primary : palette.border),
                    showCheckmark: false,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (needsPermission) ...[
          Text(
            s.access == LocationAccess.serviceOff
                ? 'Turn on location services to record your route.'
                : 'REPSI needs location access to record your route, distance and pace.',
            style: AppTypography.body.copyWith(color: palette.textSecondary),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: onGrant,
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary, minimumSize: const Size.fromHeight(52)),
            child: Text(s.access == LocationAccess.denied ? 'Allow location' : 'Open settings'),
          ),
        ] else ...[
          Row(
            children: [
              Expanded(child: _Toggle(icon: LucideIcons.volume2, label: 'Voice cues', value: voiceOn, onChanged: onVoice)),
              const SizedBox(width: 8),
              Expanded(child: _Toggle(icon: LucideIcons.sun, label: 'Screen on', value: awakeOn, onChanged: onAwake)),
            ],
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: ready ? onStart : null,
            icon: const Icon(LucideIcons.play, size: 20),
            label: Text(ready ? 'Start ${s.kind.label.toLowerCase()}' : 'Waiting for GPS…'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              minimumSize: const Size.fromHeight(56),
              textStyle: AppTypography.button.copyWith(fontSize: 17),
            ),
          ),
          if (!ready)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Step outside with a clear view of the sky. Starting before GPS is locked makes the first metres inaccurate.',
                textAlign: TextAlign.center,
                style: AppTypography.caption.copyWith(color: palette.textMuted),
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
      banner = 'REPSI was closed by your phone. Your activity was restored: resume or finish.';
    } else if (paused) {
      banner = 'Paused';
    } else if (s.autoPaused) {
      banner = 'Auto-paused: you seem to be stopped';
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (banner != null)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(color: palette.warningSoft, borderRadius: BorderRadius.circular(8)),
            child: Text(banner, textAlign: TextAlign.center, style: AppTypography.caption.copyWith(color: palette.warningDark, fontWeight: FontWeight.w600)),
          ),
        Semantics(
          label: 'Elapsed time ${spokenDuration(s.elapsedSeconds)}',
          excludeSemantics: true,
          child: Text(
            formatClock(s.elapsedSeconds),
            textAlign: TextAlign.center,
            style: AppTypography.heading.copyWith(fontSize: 56, fontWeight: FontWeight.w700, height: 1, fontFeatures: const [FontFeature.tabularFigures()], color: palette.text),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            _Metric(label: 'Distance', value: formatKm(s.distance), unit: 'km'),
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
            if (s.kind.usesGps) _Metric(label: 'Climb', value: s.elevationGain.round().toString(), unit: 'm'),
          ],
        ),
        const SizedBox(height: 18),
        if (!paused)
          Center(
            child: _BigButton(icon: LucideIcons.pause, label: 'Pause', color: palette.text, onTap: onPause),
          )
        else
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _BigButton(icon: LucideIcons.play, label: 'Resume', color: AppColors.primary, onTap: onResume),
              _BigButton(
                icon: LucideIcons.flag,
                label: finishing ? 'Saving…' : 'Finish',
                color: const Color(0xFF111827),
                onTap: finishing ? null : onFinish,
              ),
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
            Text('$label · $unit', style: AppTypography.caption.copyWith(color: palette.textMuted, fontSize: 11), maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }
}

class _BigButton extends StatelessWidget {
  const _BigButton({required this.icon, required this.label, required this.color, required this.onTap});
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            button: true,
            label: label,
            excludeSemantics: true,
            child: Material(
              color: onTap == null ? color.withValues(alpha: 0.4) : color,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onTap,
                child: SizedBox(width: 76, height: 76, child: Icon(icon, color: Colors.white, size: 30)),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(label, style: AppTypography.caption.copyWith(color: context.palette.textSecondary, fontWeight: FontWeight.w600)),
        ],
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
      borderRadius: BorderRadius.circular(10),
      onTap: () => onChanged(!value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(border: Border.all(color: palette.border), borderRadius: BorderRadius.circular(10)),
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
    final (label, color) = acc == null
        ? ('Searching for GPS', const Color(0xFF6B7280))
        : state.lastOutcome == FixOutcome.inaccurate || acc > 25
            ? ('Weak GPS ±${acc.round()} m', const Color(0xFFD97706))
            : ('GPS ±${acc.round()} m', const Color(0xFF16A34A));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(22),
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
