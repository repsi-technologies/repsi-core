import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../shared/widgets/repsi_card.dart';
import '../../health/providers/health_provider.dart';
import '../../member/presentation/views/member_activity_view.dart';
import '../../activity/engine/activity_kind.dart';
import '../../activity/views/activity_detail_view.dart';
import '../../activity/views/activity_history_view.dart';
import '../../activity/views/activity_progress_view.dart';
import '../../activity/views/personal_records_view.dart';
import '../../activity/views/record_view.dart';
import '../../activity/widgets/activity_format.dart';
import '../../activity/widgets/route_thumbnail.dart';
import '../../activity/widgets/outbox_banner.dart';
import '../providers/personal_provider.dart';
import 'health_steps_view.dart';

/// Independent Activity Tab: unifies Strava-style GPS tracking (Walk/Run/Hike/Cycle),
/// Health Connect & Step tracking, and complete Activity History & Progress.
/// Three GPS buttons share one row on a 360-px phone; default padding wrapped "Walk" onto two lines.
const _gpsButtonPadding = EdgeInsets.symmetric(horizontal: 8);

class PersonalActivityHubView extends ConsumerStatefulWidget {
  const PersonalActivityHubView({super.key});

  @override
  ConsumerState<PersonalActivityHubView> createState() => _PersonalActivityHubViewState();
}

class _PersonalActivityHubViewState extends ConsumerState<PersonalActivityHubView> {
  String _filter = 'all'; // all | outdoor | gym

  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(healthProvider.notifier).load());
    Future.microtask(() => ref.read(personalFitnessProvider.notifier).refreshAll());
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final health = ref.watch(healthProvider);
    final personal = ref.watch(personalFitnessProvider);
    final profile = personal.profile;
    final stepGoal = (profile?['daily_step_goal'] as num?)?.toInt() ?? 10000;
    final todaySteps = health.summary.todaySteps;

    final filtered = personal.activities.where((a) {
      final type = a['activity_type']?.toString() ?? '';
      if (_filter == 'outdoor') return const {'walking', 'running', 'hiking', 'cycling'}.contains(type);
      if (_filter == 'gym') return type == 'strength' || type == 'hiit';
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        backgroundColor: p.background,
        elevation: 0,
        title: Text('Activity & GPS', style: AppTypography.headingMedium.copyWith(color: p.text)),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MemberActivityView())),
            icon: const Icon(LucideIcons.trendingUp, size: 16),
            label: const Text('Analytics'),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await Future.wait([
            ref.read(healthProvider.notifier).load(),
            ref.read(personalFitnessProvider.notifier).refreshAll(),
          ]);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.pageHorizontalPadding, 8, AppSpacing.pageHorizontalPadding, 28),
          children: [
            const OutboxBanner(),
            // GPS Start Banner
            RepsiCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Record an activity', style: AppTypography.headingSmall.copyWith(color: p.text)),
                  const SizedBox(height: 4),
                  Text('Live route map, pace, splits and personal bests. Works offline and with the screen locked.', style: AppTypography.caption.copyWith(color: p.textSecondary)),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(backgroundColor: AppColors.primary, padding: _gpsButtonPadding),
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const RecordView(initialKind: ActivityKind.walk)),
                          ),
                          icon: const Icon(LucideIcons.footprints, size: 16),
                          label: const Text('Walk'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(backgroundColor: AppColors.primary, padding: _gpsButtonPadding),
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const RecordView(initialKind: ActivityKind.run)),
                          ),
                          icon: const Icon(LucideIcons.zap, size: 16),
                          label: const Text('Run'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Expanded is required: the theme gives OutlinedButton an infinite minimum width,
                      // which made this whole row fail layout and hid all three buttons.
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(backgroundColor: AppColors.primary, minimumSize: const Size(0, 40), padding: _gpsButtonPadding),
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const RecordView(initialKind: ActivityKind.ride)),
                          ),
                          icon: const Icon(LucideIcons.bike, size: 16),
                          label: const Text('Ride'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _HubLink(
                    icon: LucideIcons.chartColumn,
                    label: 'Progress',
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ActivityProgressView())),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _HubLink(
                    icon: LucideIcons.medal,
                    label: 'Records',
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PersonalRecordsView())),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _HubLink(
                    icon: LucideIcons.list,
                    label: 'History',
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ActivityHistoryView())),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Health Connect / Step Card
            RepsiCard(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HealthStepsView())),
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(color: p.primarySoft, borderRadius: BorderRadius.circular(12)),
                    child: const Icon(LucideIcons.heartPulse, color: AppColors.primary, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Daily Steps & Health Connect', style: AppTypography.labelLarge.copyWith(color: p.text)),
                        Text(
                          '$todaySteps / $stepGoal steps today • ${health.connected ? 'Health Connect synced' : 'Tap to connect or log'}',
                          style: AppTypography.caption.copyWith(color: p.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  Icon(LucideIcons.chevronRight, color: p.textMuted),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Activity History', style: AppTypography.headingSmall.copyWith(color: p.text)),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'all', label: Text('All')),
                    ButtonSegment(value: 'outdoor', label: Text('Outdoor')),
                    ButtonSegment(value: 'gym', label: Text('Gym')),
                  ],
                  selected: {_filter},
                  onSelectionChanged: (s) => setState(() => _filter = s.first),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (filtered.isEmpty)
              RepsiCard(
                padding: const EdgeInsets.all(16),
                child: Text('No activities logged yet in this category.', style: AppTypography.bodySmall.copyWith(color: p.textSecondary)),
              )
            else
              for (final act in filtered)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: RepsiCard(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => ActivityDetailView(activity: act)),
                    ),
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        RouteThumbnail(
                          polyline: act['summary_polyline'] as String?,
                          size: 48,
                          icon: const {'walking', 'running', 'jogging', 'hiking', 'cycling'}.contains(act['activity_type'])
                              ? LucideIcons.mapPin
                              : LucideIcons.dumbbell,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(act['title']?.toString() ?? 'Session', style: AppTypography.labelLarge.copyWith(color: p.text)),
                              Text(
                                _activitySubtitle(context, act),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.caption.copyWith(color: p.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        if ((act['distance_meters'] as num?) != null && (act['distance_meters'] as num) > 0)
                          Text(
                            '${((act['distance_meters'] as num).toDouble() / 1000).toStringAsFixed(2)} km',
                            style: AppTypography.labelLarge.copyWith(color: AppColors.primary),
                          )
                        else if ((act['total_volume_kg'] as num?) != null && (act['total_volume_kg'] as num) > 0)
                          Text(
                            '${(act['total_volume_kg'] as num).round()} kg',
                            style: AppTypography.labelLarge.copyWith(color: AppColors.primary),
                          ),
                      ],
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _HubLink extends StatelessWidget {
  const _HubLink({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return RepsiCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      child: Column(
        children: [
          Icon(icon, size: 20, color: AppColors.primary),
          const SizedBox(height: 4),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.caption.copyWith(color: p.text, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

/// "Run · 3 Dec · 18:42 · 7:38 /km": real numbers only, seconds shown for short sessions.
String _activitySubtitle(BuildContext context, Map<String, dynamic> act) {
  final type = act['activity_type']?.toString() ?? '';
  final label = switch (type) {
    'running' || 'jogging' => 'Run',
    'walking' => 'Walk',
    'hiking' => 'Hike',
    'cycling' => 'Ride',
    'strength' => 'Gym',
    _ => type.isEmpty ? 'Activity' : type[0].toUpperCase() + type.substring(1),
  };
  final started = DateTime.tryParse(act['started_at']?.toString() ?? '')?.toLocal();
  final seconds = ((act['moving_seconds'] ?? act['duration_seconds']) as num?)?.toInt() ?? 0;
  final pace = (act['avg_pace_sec_per_km'] as num?)?.toInt();
  final dist = (act['distance_meters'] as num?) ?? 0;
  return [
    label,
    if (started != null) MaterialLocalizations.of(context).formatShortMonthDay(started),
    if (seconds > 0) formatClock(seconds),
    if (type != 'cycling' && pace != null && dist > 0) '${formatPace(pace)} /km',
  ].join(' · ');
}
