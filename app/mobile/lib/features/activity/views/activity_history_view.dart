import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../engine/activity_kind.dart';
import '../providers/activity_providers.dart';
import '../widgets/activity_format.dart';
import '../widgets/outbox_banner.dart';
import '../widgets/route_thumbnail.dart';
import 'activity_detail_view.dart';

const _filters = <(String?, String)>[
  (null, 'All'),
  ('running', 'Runs'),
  ('cycling', 'Rides'),
  ('walking', 'Walks'),
  ('hiking', 'Hikes'),
  ('strength', 'Gym'),
];

/// Every activity the user recorded or logged, newest first, loaded a page at a time.
class ActivityHistoryView extends ConsumerStatefulWidget {
  const ActivityHistoryView({super.key});

  @override
  ConsumerState<ActivityHistoryView> createState() => _ActivityHistoryViewState();
}

class _ActivityHistoryViewState extends ConsumerState<ActivityHistoryView> {
  String? _sport;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final provider = activityHistoryProvider(_sport);
    final s = ref.watch(provider);
    final notifier = ref.read(provider.notifier);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.background,
        title: Text('Activities', style: AppTypography.heading.copyWith(color: palette.text)),
      ),
      body: Column(
        children: [
          SizedBox(
            height: 48,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              scrollDirection: Axis.horizontal,
              children: [
                for (final (value, label) in _filters)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(label),
                      selected: _sport == value,
                      onSelected: (_) => setState(() => _sport = value),
                      selectedColor: palette.primarySoft,
                      showCheckmark: false,
                      side: BorderSide(color: _sport == value ? AppColors.primary : palette.border),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: notifier.refresh,
              child: NotificationListener<ScrollNotification>(
                onNotification: (n) {
                  if (n.metrics.extentAfter < 400) notifier.loadMore();
                  return false;
                },
                child: ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                  itemCount: s.items.length + 2,
                  separatorBuilder: (_, i) => i == 0 ? const SizedBox.shrink() : Divider(height: 1, color: palette.borderLight),
                  itemBuilder: (context, i) {
                    if (i == 0) return const OutboxBanner();
                    if (i == s.items.length + 1) return _footer(context, s, notifier);
                    return _ActivityRow(activity: s.items[i - 1]);
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _footer(BuildContext context, ActivityHistoryState s, ActivityHistoryNotifier notifier) {
    final palette = context.palette;
    if (s.loading) {
      return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
    }
    if (s.error != null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(children: [
          Text(s.error!, textAlign: TextAlign.center, style: AppTypography.body.copyWith(color: palette.textSecondary)),
          TextButton(onPressed: s.items.isEmpty ? notifier.refresh : notifier.loadMore, child: const Text('Try again')),
        ]),
      );
    }
    if (s.loadedOnce && s.items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 64),
        child: Column(children: [
          Icon(LucideIcons.footprints, size: 40, color: palette.textMuted),
          const SizedBox(height: 12),
          Text('No activities yet', style: AppTypography.sectionHeading.copyWith(color: palette.text)),
          const SizedBox(height: 4),
          Text('Record a run, walk or ride and it will show up here.',
              textAlign: TextAlign.center, style: AppTypography.body.copyWith(color: palette.textSecondary)),
        ]),
      );
    }
    return const SizedBox(height: 24);
  }
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({required this.activity});
  final Map<String, dynamic> activity;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final a = activity;
    final type = a['activity_type']?.toString() ?? '';
    final isDistance = const {'running', 'jogging', 'walking', 'hiking', 'cycling'}.contains(type);
    final kind = ActivityKind.fromApi(type, sessionType: a['session_type']?.toString());
    final started = DateTime.tryParse(a['started_at']?.toString() ?? '')?.toLocal();
    final dist = a['distance_meters'] as num?;
    final moving = (a['moving_seconds'] ?? a['duration_seconds']) as num? ?? 0;
    final pace = a['avg_pace_sec_per_km'] as num?;
    final speed = a['avg_speed_kmh'] as num?;

    final parts = <String>[
      if (dist != null && dist > 0) '${formatKm(dist)} km',
      formatClock(moving),
      if (isDistance && kind.showsPace && pace != null && dist != null && dist > 0) '${formatPace(pace.toInt())} /km',
      if (isDistance && !kind.showsPace && speed != null) '${speed.toStringAsFixed(1)} km/h',
      if (!isDistance && (a['total_volume_kg'] as num? ?? 0) > 0) '${(a['total_volume_kg'] as num).round()} kg lifted',
    ];

    return InkWell(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ActivityDetailView(activity: a))),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            RouteThumbnail(
              polyline: a['summary_polyline'] as String?,
              icon: isDistance ? LucideIcons.footprints : LucideIcons.dumbbell,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(a['title']?.toString() ?? 'Activity',
                      maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: AppTypography.body.copyWith(fontWeight: FontWeight.w600, color: palette.text)),
                  const SizedBox(height: 2),
                  if (started != null)
                    Text(
                      '${MaterialLocalizations.of(context).formatMediumDate(started)} · ${TimeOfDay.fromDateTime(started).format(context)}',
                      style: AppTypography.caption.copyWith(color: palette.textMuted),
                    ),
                  const SizedBox(height: 4),
                  Text(parts.join('  ·  '),
                      maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: AppTypography.body.copyWith(fontSize: 14, color: palette.textSecondary, fontFeatures: const [FontFeature.tabularFigures()])),
                ],
              ),
            ),
            if (a['visibility'] == 'private')
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Icon(LucideIcons.lock, size: 14, color: palette.textMuted, semanticLabel: 'Only you'),
              ),
          ],
        ),
      ),
    );
  }
}
