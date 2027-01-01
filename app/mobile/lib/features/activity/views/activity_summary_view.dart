import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../health/providers/health_provider.dart';
import '../../personal/providers/personal_provider.dart';
import '../data/activity_outbox.dart';
import '../data/activity_payload.dart';
import '../engine/efforts.dart';
import '../engine/polyline_codec.dart';
import '../providers/activity_providers.dart';
import '../recording/activity_recorder.dart';
import '../widgets/activity_format.dart';
import '../widgets/activity_map.dart';
import '../widgets/activity_stats.dart';
import '../widgets/run_setup.dart';
import '../widgets/shoe_picker.dart';
import 'share_cards_view.dart';
import '../../../app/theme/app_spacing.dart';

/// Shown right after Finish: review, name, then save (or discard).
/// Saving writes to the on-device outbox first, so it never depends on the network.
class ActivitySummaryView extends ConsumerStatefulWidget {
  const ActivitySummaryView({super.key, required this.recording});
  final FinishedRecording recording;

  @override
  ConsumerState<ActivitySummaryView> createState() => _ActivitySummaryViewState();
}

class _ActivitySummaryViewState extends ConsumerState<ActivitySummaryView> {
  late final TextEditingController _title = TextEditingController(text: defaultActivityTitle(widget.recording));
  final _notes = TextEditingController();
  final _indoorKm = TextEditingController();
  late String? _shoeId = widget.recording.plan.shoeId;
  late String? _shoeName = widget.recording.plan.shoeName;
  bool _saving = false;
  int? _steps; // from the phone's step counter; stays null without a reading

  @override
  void initState() {
    super.initState();
    if (r.kind.showsPace) {
      phoneSteps(ref.read, r.startedAt, r.finishedAt).then((v) {
        if (mounted && v != null) setState(() => _steps = v);
      });
    }
  }

  FinishedRecording get r => widget.recording;

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    _indoorKm.dispose();
    super.dispose();
  }

  double? get _weightKg {
    final w = ref.read(personalFitnessProvider).profile?['weight_kg'];
    return w is num && w > 20 ? w.toDouble() : null;
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final payload = buildActivityPayload(
      r,
      ActivityDetails(
        title: _title.text,
        notes: _notes.text,
        weightKg: _weightKg,
        shoeId: _shoeId,
      ),
    );
    final indoorKm = double.tryParse(_indoorKm.text.replaceAll(',', '.'));
    if (!r.kind.usesGps && indoorKm != null && indoorKm > 0 && indoorKm < 500) {
      payload['distance_meters'] = indoorKm * 1000;
    }

    final route = [for (final p in r.track.allPoints) pairOf(p)];
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      final outbox = await ref.read(activityOutboxProvider.future);
      await outbox.add(payload); // durable from here on
      await ref.read(activityRecorderProvider.notifier).clearJournal();
      final (result, saved) = await outbox.send(payload['client_ref'] as String);
      final message = switch (result) {
        UploadResult.uploaded => 'Activity saved.',
        UploadResult.offline => 'Saved on this phone. It will upload when you are back online.',
        UploadResult.rejected => 'Saved on this phone, but the server refused it. Open the Activity tab to see why.',
      };
      ref.read(personalFitnessProvider.notifier).refreshAll();
      // The picture is made on the phone, so it can be shared without internet too.
      final activity = saved?['id'] == null ? payload : saved!;
      if ((activity['distance_meters'] as num? ?? 0) > 0) {
        navigator.pushReplacement(MaterialPageRoute(builder: (_) => ActivityShareView(activity: activity, route: route, savedMessage: message)));
      } else {
        messenger.showSnackBar(SnackBar(content: Text(message)));
        navigator.pop();
      }
    } catch (e) {
      // Writing to local storage failed (disk full?): keep the screen so nothing is lost.
      if (mounted) setState(() => _saving = false);
      messenger.showSnackBar(SnackBar(content: Text('Could not save: $e')));
    }
  }

  Future<void> _discard() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Discard this activity?'),
        content: const Text('The route and stats will be deleted from this phone. This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(activityRecorderProvider.notifier).discard();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final t = r.track;
    final pace = r.kind.showsPace;
    final splits = [for (final s in computeSplits(t.samples)) SplitRow(s.index, s.distance, s.seconds, s.elevationDelta)];
    final efforts = computeBestEfforts(r.kind, t.samples);
    final points = <RoutePoint>[for (final s in t.samples) (distance: s.distance, seconds: s.movingSeconds, altitude: s.altitude)];
    final segments = [for (final seg in t.segments) [for (final p in seg) LatLng(p.lat, p.lng)]];
    final calories = t.movingSeconds > 0 || !r.kind.usesGps ? t.calories(weightKg: _weightKg) : 0.0;

    return PopScope(
      canPop: false, // save or discard explicitly; the recording is not in the outbox yet
      child: Scaffold(
        backgroundColor: palette.background,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          backgroundColor: palette.background,
          title: Text('Save activity', style: AppTypography.heading.copyWith(color: palette.text)),
          actions: [TextButton(onPressed: _saving ? null : _discard, child: Text('Discard', style: TextStyle(color: palette.error)))],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
          children: [
            if (r.kind.usesGps && segments.any((s) => s.length >= 2))
              ClipRRect(
                borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                child: SizedBox(height: 220, child: RouteMap(segments: segments, interactive: false)),
              ),
            if (r.plan.goalMeters != null && r.kind.usesGps) ...[
              const SizedBox(height: 12),
              Text(
                t.distance >= r.plan.goalMeters!
                    ? 'You reached your ${goalLabel(r.plan.goalMeters!)} goal'
                    : '${formatKm(r.plan.goalMeters! - t.distance)} km short of your ${goalLabel(r.plan.goalMeters!)} goal',
                style: AppTypography.headingSmall.copyWith(color: palette.text),
              ),
            ],
            const SizedBox(height: 8),
            StatGrid(items: [
              if (r.kind.usesGps) StatItem('Distance', formatKm(t.distance), 'km'),
              StatItem('Moving time', formatClock(r.kind.usesGps ? t.movingSeconds : r.elapsedSeconds)),
              StatItem('Elapsed time', formatClock(r.elapsedSeconds)),
              if (r.kind.usesGps && pace) StatItem('Avg pace', formatPace(t.avgPaceSecPerKm), '/km'),
              if (r.kind.usesGps && !pace) StatItem('Avg speed', formatKmh(t.avgSpeed), 'km/h'),
              if (r.kind.usesGps) StatItem('Max speed', formatKmh(t.maxSpeed), 'km/h'),
              if (r.kind.usesGps) StatItem('Elevation gain', t.elevationGain.round().toString(), 'm'),
              if (_steps != null) StatItem('Steps', '$_steps'),
              if (calories > 0) StatItem(_weightKg == null ? 'Calories (est., 70 kg)' : 'Calories (est.)', calories.round().toString(), 'kcal'),
            ]),
            if (efforts.isNotEmpty) ...[
              const SectionTitle('Best efforts'),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final e in efforts.entries)
                  Chip(
                    label: Text('${effortLabel(e.key)}  ${formatClock(e.value)}'),
                    backgroundColor: palette.primarySoft,
                    side: BorderSide.none,
                  ),
              ]),
            ],
            if (splits.isNotEmpty) ...[
              const SectionTitle('Pace of every km'),
              SplitsTable(splits: splits, showPace: pace),
            ],
            if (points.length > 10) ...[
              SectionTitle(pace ? 'Pace' : 'Speed'),
              PaceChart(points: points, showPace: pace),
              if (points.any((p) => p.altitude != null)) ...[
                const SectionTitle('Elevation'),
                ElevationChart(points: points),
              ],
            ],
            const SectionTitle('Details'),
            TextField(
              controller: _title,
              maxLength: 150,
              decoration: const InputDecoration(labelText: 'Name', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _notes,
              maxLines: 3,
              maxLength: 1000,
              decoration: const InputDecoration(labelText: 'How did it go? (optional)', border: OutlineInputBorder()),
            ),
            if (pace) ...[
              ShoeRow(
                shoeId: _shoeId,
                shoeName: _shoeName,
                onChanged: (id, name) => setState(() {
                  _shoeId = id;
                  _shoeName = name;
                }),
              ),
            ],
            if (!r.kind.usesGps) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _indoorKm,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Distance from the machine (km, optional)',
                  helperText: 'Indoor distance is not used for records.',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
            const SizedBox(height: 16),
            const OnlyYouNote(),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: FilledButton(
              onPressed: _saving ? null : _save,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
              child: _saving
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                  : const Text('Save activity'),
            ),
          ),
        ),
      ),
    );
  }
}
