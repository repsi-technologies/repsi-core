import '../../../core/api/api_time.dart';
import '../../../core/providers/smooth_cache.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/api/api_endpoints.dart';
import '../../../core/api/api_error.dart';
import '../../../core/providers/api_provider.dart';
import '../../personal/providers/personal_provider.dart';
import '../engine/activity_kind.dart';
import '../engine/polyline_codec.dart';
import '../engine/track_point.dart';
import '../widgets/activity_format.dart';
import '../widgets/activity_map.dart';
import '../providers/activity_providers.dart';
import '../widgets/activity_stats.dart';
import '../widgets/pace_insights.dart';
import 'share_cards_view.dart';
import 'personal_records_view.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../shared/widgets/repsi_button.dart';

/// Full stream of one of the user's own activities (owner-only endpoint).
final _streamProvider = FutureProvider.autoDispose.family<Map<String, dynamic>?, String>((ref, id) async {
  ref.smooth();
  final api = ref.watch(apiClientProvider);
  try {
    final res = await api.get(ApiEndpoints.personalActivityStream(id));
    return Map<String, dynamic>.from(res.data as Map);
  } catch (_) {
    return null; // no stream (manual/legacy activity) or offline: the screen shows what it has
  }
});

/// A saved activity: route, numbers, splits, charts; rename it, or delete it.
class ActivityDetailView extends ConsumerStatefulWidget {
  const ActivityDetailView({super.key, required this.activity});
  final Map<String, dynamic> activity;

  @override
  ConsumerState<ActivityDetailView> createState() => _ActivityDetailViewState();
}

class _ActivityDetailViewState extends ConsumerState<ActivityDetailView> {
  late Map<String, dynamic> a = widget.activity;
  bool _busy = false;

  String get _id => a['id'].toString();

  Future<void> _patch(Map<String, dynamic> body) async {
    setState(() => _busy = true);
    try {
      final res = await ref.read(apiClientProvider).patch(ApiEndpoints.personalActivityDetail(_id), data: body);
      setState(() => a = Map<String, dynamic>.from(res.data as Map));
      ref.read(personalFitnessProvider.notifier).refreshAll();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_msg(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this activity?'),
        content: const Text('The activity and its GPS route are deleted for good.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      await ref.read(apiClientProvider).delete(ApiEndpoints.personalActivityDetail(_id));
      ref.read(personalFitnessProvider.notifier).refreshAll();
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_msg(e))));
      }
    }
  }

  Future<void> _rename() async {
    final ctrl = TextEditingController(text: a['title']?.toString() ?? '');
    final notes = TextEditingController(text: a['notes']?.toString() ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit activity'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: ctrl, maxLength: 150, decoration: const InputDecoration(labelText: 'Title')),
          TextField(controller: notes, maxLines: 3, maxLength: 1000, decoration: const InputDecoration(labelText: 'Notes')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      await _patch({'title': ctrl.text.trim(), 'notes': notes.text.trim()});
    }
  }

  void _share(Map<String, dynamic> a, List<List<LatLng>> segments) => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ActivityShareView(
          activity: a,
          route: [for (final s in segments) for (final p in s) (lat: p.latitude, lng: p.longitude)],
        ),
      ));

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final kind = ActivityKind.fromApi(a['activity_type']?.toString() ?? 'running', sessionType: a['session_type']?.toString());
    final pace = kind.showsPace;
    final stream = a['has_stream'] == true ? ref.watch(_streamProvider(_id)) : const AsyncValue<Map<String, dynamic>?>.data(null);

    final (segments, points) = _route(stream.valueOrNull);
    final splits = [
      for (final s in (a['splits'] as List? ?? const []))
        if (s is Map) SplitRow.fromJson(Map<String, dynamic>.from(s)),
    ];
    final sameRoute = a['has_stream'] == true ? ref.watch(sameRouteProvider(_id)).valueOrNull : null;
    final before = [
      for (final s in ((sameRoute?['previous'] as Map?)?['splits'] as List? ?? const []).whereType<Map>()) SplitRow.fromJson(Map<String, dynamic>.from(s)),
    ];
    final efforts = Map<String, dynamic>.from(a['best_efforts'] as Map? ?? const {});
    num? n(String k) => a[k] as num?;
    final distance = n('distance_meters');
    final moving = n('moving_seconds') ?? n('duration_seconds') ?? 0;
    final started = parseApiDateTime(a['started_at']);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.background,
        title: Text(a['title']?.toString() ?? kind.label, style: AppTypography.heading.copyWith(color: palette.text)),
        actions: [
          if ((distance ?? 0) > 0 || moving > 0)
            IconButton(tooltip: 'Share', onPressed: () => _share(a, segments), icon: const Icon(Icons.ios_share)),
          IconButton(tooltip: 'Edit', onPressed: _busy ? null : _rename, icon: const Icon(Icons.edit_outlined)),
          IconButton(tooltip: 'Delete', onPressed: _busy ? null : _delete, icon: Icon(Icons.delete_outline, color: palette.error)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
        children: [
          if (started != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                '${kind.label} · ${MaterialLocalizations.of(context).formatFullDate(started)} · ${TimeOfDay.fromDateTime(started).format(context)}',
                style: AppTypography.caption.copyWith(color: palette.textSecondary),
              ),
            ),
          if (segments.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
              child: SizedBox(height: 240, child: RouteMap(segments: segments)),
            )
          else if (stream.isLoading)
            const SizedBox(height: 240, child: Center(child: CircularProgressIndicator())),
          StatGrid(items: [
            if (distance != null) StatItem('Distance', formatKm(distance), 'km'),
            StatItem('Moving time', formatClock(moving)),
            if (n('duration_seconds') != null && n('moving_seconds') != null) StatItem('Elapsed time', formatClock(n('duration_seconds')!)),
            if (pace && n('avg_pace_sec_per_km') != null) StatItem('Avg pace', formatPace(n('avg_pace_sec_per_km')!.toInt()), '/km'),
            if (!pace && n('avg_speed_kmh') != null) StatItem('Avg speed', n('avg_speed_kmh')!.toStringAsFixed(1), 'km/h'),
            if (pace && n('best_pace_sec_per_km') != null) StatItem('Fastest km', formatPace(n('best_pace_sec_per_km')!.toInt()), '/km'),
            if (n('max_speed_kmh') != null) StatItem('Max speed', n('max_speed_kmh')!.toStringAsFixed(1), 'km/h'),
            if (n('elevation_gain_m') != null) StatItem('Elevation gain', n('elevation_gain_m')!.round().toString(), 'm'),
            if (n('calories_kcal') != null) StatItem('Calories (est.)', n('calories_kcal')!.round().toString(), 'kcal'),
            if (n('avg_heart_rate') != null) StatItem('Avg heart rate', n('avg_heart_rate')!.toString(), 'bpm'),
          ]),
          if ((distance ?? 0) > 0 || moving > 0) ...[
            const SizedBox(height: 14),
            RepsiButton(
              text: 'Share or save a picture',
              leadingIcon: const Icon(LucideIcons.share2, size: 18),
              isFullWidth: true,
              onPressed: () => _share(a, segments),
            ),
          ],
          if (a['has_stream'] == true) _RecordBadges(activityId: _id),
          if (efforts.isNotEmpty) ...[
            const SectionTitle('Best efforts'),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final e in efforts.entries)
                Chip(label: Text('${effortLabel(e.key)}  ${formatClock(e.value as num)}'), backgroundColor: palette.primarySoft, side: BorderSide.none),
            ]),
          ],
          if (pace && (sameRoute?['count'] as num? ?? 0) > 0) ...[
            const SectionTitle('On this route'),
            SameRouteCard(data: sameRoute!, pace: n('avg_pace_sec_per_km')?.toInt() ?? 0),
          ],
          if (splits.isNotEmpty) ...[
            const SectionTitle('Pace of every km'),
            if (pace) PaceCallouts(splits: splits),
            SplitsTable(splits: splits, showPace: pace, before: before),
          ],
          if (points.length > 10) ...[
            SectionTitle(pace ? 'Pace' : 'Speed'),
            PaceChart(points: points, showPace: pace),
            if (points.any((p) => p.altitude != null)) ...[const SectionTitle('Elevation'), ElevationChart(points: points)],
          ],
          if ((a['notes']?.toString() ?? '').isNotEmpty) ...[
            const SectionTitle('Notes'),
            Text(a['notes'].toString(), style: AppTypography.body.copyWith(color: palette.text)),
          ],
          const SizedBox(height: 16),
          const OnlyYouNote(),
          if (segments.isNotEmpty)
            TextButton(
              onPressed: _busy ? null : () => _patch({'clear_route': true}),
              child: Text('Delete GPS route only', style: TextStyle(color: palette.error)),
            ),
        ],
      ),
    );
  }

  /// Route and chart points from the stream, or from the legacy `metadata.route_points`.
  (List<List<LatLng>>, List<RoutePoint>) _route(Map<String, dynamic>? stream) {
    List<LatLngPair> pts = const [];
    List<num> times = const [];
    List<dynamic> alts = const [];
    if (stream != null) {
      pts = decodePolyline(stream['polyline'] as String);
      times = (stream['times'] as List).cast<num>();
      alts = stream['altitudes'] as List? ?? const [];
    } else {
      final legacy = (a['metadata'] as Map?)?['route_points'] as List? ?? const [];
      final start = parseApiDateTime(a['started_at']);
      pts = [
        for (final p in legacy)
          if (p is Map && p['lat'] is num && p['lng'] is num) (lat: (p['lat'] as num).toDouble(), lng: (p['lng'] as num).toDouble()),
      ];
      times = [
        for (final p in legacy)
          if (p is Map && p['lat'] is num && p['lng'] is num)
            start == null ? 0 : (DateTime.tryParse(p['ts']?.toString() ?? '')?.difference(start).inSeconds ?? 0),
      ];
    }
    if (pts.length < 2) return (const [], const []);
    final route = <RoutePoint>[];
    var d = 0.0;
    for (var i = 0; i < pts.length; i++) {
      if (i > 0) d += haversineMeters(pts[i - 1].lat, pts[i - 1].lng, pts[i].lat, pts[i].lng);
      route.add((
        distance: d,
        seconds: i < times.length ? times[i].toDouble() : 0,
        altitude: i < alts.length ? (alts[i] as num?)?.toDouble() : null,
      ));
    }
    return ([
      [for (final p in pts) LatLng(p.lat, p.lng)]
    ], route);
  }
}

String _msg(Object e) => e is DioException ? ApiError.fromDioException(e).message : 'Something went wrong. Try again.';

/// "Personal record" badges for records this activity set.
class _RecordBadges extends ConsumerWidget {
  const _RecordBadges({required this.activityId});
  final String activityId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final records = ref.watch(activityRecordsProvider(activityId)).valueOrNull ?? const [];
    if (records.isEmpty) return const SizedBox.shrink();
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Wrap(spacing: 8, runSpacing: 8, children: [
        for (final r in records)
          Chip(
            avatar: Icon(Icons.emoji_events_outlined, size: 18, color: r['is_current'] == true ? AppColors.primary : palette.textMuted),
            label: Text(
              '${r['is_current'] == true ? 'PR' : 'Former PR'} · ${recordLabel(r['key'] as String)} ${recordValue(r)}',
            ),
            backgroundColor: r['is_current'] == true ? palette.primarySoft : palette.surfaceSubtle,
            side: BorderSide.none,
          ),
      ]),
    );
  }
}
