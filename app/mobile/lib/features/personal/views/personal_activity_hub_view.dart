import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/api/api_time.dart';
import '../../../app/theme/app_colors.dart';
import '../../../l10n/l10n.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../shared/widgets/dash_widgets.dart';
import '../../health/providers/health_provider.dart';
import '../../health/providers/workout_sync_provider.dart';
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
import '../providers/physique_provider.dart';
import 'health_steps_view.dart';
import 'history_import_view.dart';
import 'physique_today_card.dart';

/// Independent Activity Tab: unifies Strava-style GPS tracking (Walk/Run/Hike/Cycle),
/// Health Connect & Step tracking, and complete Activity History & Progress.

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
    Future.microtask(_addWatchWorkouts);
  }

  Future<void> _addWatchWorkouts({bool force = false}) async {
    final added = await ref.read(workoutSyncProvider.notifier).sync(force: force);
    if (added == 0 || !mounted) return;
    ref.read(personalFitnessProvider.notifier).refreshAll();
    ref.invalidate(physiqueProvider);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Added $added ${added == 1 ? 'activity' : 'activities'} from your watch.')));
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

    void open(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    final goal = stepGoal <= 0 ? 10000 : stepGoal;

    return Scaffold(
      backgroundColor: p.background,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            await _addWatchWorkouts(force: true);
            await Future.wait([
              ref.read(healthProvider.notifier).load(),
              ref.read(personalFitnessProvider.notifier).refreshAll(),
            ]);
            ref.invalidate(physiqueProvider);
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(AppSpacing.pageHorizontalPadding, 12, AppSpacing.pageHorizontalPadding, 28),
            children: [
              DashPageHeader('Activity & GPS', actions: [
                DashHeaderAction(
                  icon: LucideIcons.trendingUp,
                  tooltip: 'Analytics',
                  label: 'Analytics',
                  onTap: () => open(const MemberActivityView()),
                ),
              ]),
              const OutboxBanner(),
              DashCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Record an activity', style: AppTypography.headingSmall.copyWith(color: p.text, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text('Track routes, pace, distance and personal bests.', style: AppTypography.caption.copyWith(color: p.textSecondary)),
                    const SizedBox(height: 14),
                    Row(children: [
                      Expanded(child: DashChoiceTile(icon: LucideIcons.footprints, label: 'Run', filled: true, onTap: () => open(const RecordView(initialKind: ActivityKind.run)))),
                      const SizedBox(width: 8),
                      Expanded(child: DashChoiceTile(icon: LucideIcons.personStanding, label: 'Walk', onTap: () => open(const RecordView(initialKind: ActivityKind.walk)))),
                      const SizedBox(width: 8),
                      Expanded(child: DashChoiceTile(icon: LucideIcons.bike, label: 'Ride', onTap: () => open(const RecordView(initialKind: ActivityKind.ride)))),
                    ]),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const PhysiqueTodayCard(),
              _ActivityStreakCard(activities: personal.activities),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: _HubLink(icon: LucideIcons.chartColumn, label: 'Progress', onTap: () => open(const ActivityProgressView()))),
                  const SizedBox(width: 10),
                  Expanded(child: _HubLink(icon: LucideIcons.medal, label: 'Records', onTap: () => open(const PersonalRecordsView()))),
                  const SizedBox(width: 10),
                  Expanded(child: _HubLink(icon: LucideIcons.history, label: 'History', onTap: () => open(const ActivityHistoryView()))),
                ],
              ),
              const SizedBox(height: 12),
              DashCard(
                onTap: () => open(const HealthStepsView()),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Expanded(child: Text(context.l10n.stepsToday, style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w700))),
                    if (health.connected) DashPill(context.l10n.healthConnected, icon: LucideIcons.check, active: true),
                  ]),
                  const SizedBox(height: 10),
                  Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                    if (todaySteps > 0) ...[
                      AnimatedCount(value: todaySteps, style: AppTypography.heading.copyWith(fontSize: 28, fontWeight: FontWeight.w800, color: p.text)),
                      const SizedBox(width: 6),
                      Text(context.l10n.stepsOfGoal('$goal'), style: AppTypography.bodySmall.copyWith(color: p.textSecondary)),
                    ] else
                      Expanded(child: Text(context.l10n.stepsNoneHint, style: AppTypography.body.copyWith(color: p.textSecondary))),
                  ]),
                  if (todaySteps > 0) ...[const SizedBox(height: 10), DashBar(value: todaySteps / goal, height: 6)],
                ]),
              ),
              const SizedBox(height: 20),
              DashSectionHeader('Activity History', action: 'See All', onAction: () => open(const ActivityHistoryView())),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  for (final (v, l) in const [('all', 'All'), ('outdoor', 'Outdoor'), ('gym', 'Gym')])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(l),
                        selected: _filter == v,
                        showCheckmark: false,
                        onSelected: (_) => setState(() => _filter = v),
                        selectedColor: AppColors.primary,
                        labelStyle: AppTypography.caption.copyWith(
                            color: _filter == v ? AppColors.onPrimary : p.text, fontWeight: FontWeight.w700),
                        backgroundColor: p.surface,
                        side: BorderSide(color: _filter == v ? AppColors.primary : p.border),
                        shape: AppSpacing.buttonShape,
                      ),
                    ),
                ]),
              ),
              const SizedBox(height: 10),
              if (filtered.isEmpty)
                DashCard(
                  child: Text('No activities logged yet in this category.', style: AppTypography.bodySmall.copyWith(color: p.textSecondary)),
                )
              else
                for (final act in filtered)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: DashCard(
                      padding: const EdgeInsets.all(12),
                      onTap: () => open(ActivityDetailView(activity: act)),
                      child: Row(
                        children: [
                          RouteThumbnail(
                            polyline: act['summary_polyline'] as String?,
                            size: 52,
                            icon: const {'walking', 'running', 'jogging', 'hiking', 'cycling'}.contains(act['activity_type'])
                                ? LucideIcons.mapPin
                                : LucideIcons.dumbbell,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(act['title']?.toString() ?? 'Session',
                                    maxLines: 1, overflow: TextOverflow.ellipsis,
                                    style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w700)),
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
                              style: AppTypography.labelLarge.copyWith(color: context.palette.primaryDark, fontWeight: FontWeight.w800),
                            )
                          else if ((act['total_volume_kg'] as num?) != null && (act['total_volume_kg'] as num) > 0)
                            Text(
                              '${(act['total_volume_kg'] as num).round()} kg',
                              style: AppTypography.labelLarge.copyWith(color: context.palette.primaryDark, fontWeight: FontWeight.w800),
                            ),
                        ],
                      ),
                    ),
                  ),
              const SizedBox(height: 4),
              DashCard(
                onTap: () => open(const HistoryImportView()),
                child: Row(children: [
                  Icon(LucideIcons.fileUp, size: 22, color: p.primaryDark),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Bring your history', style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w700)),
                      Text('From Strava or MyFitnessPal', style: AppTypography.caption.copyWith(color: p.textSecondary)),
                    ]),
                  ),
                  Icon(LucideIcons.chevronRight, size: 18, color: p.textMuted),
                ]),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Consecutive active days (any logged activity) plus the last 7 days as dots. Today not yet
/// done keeps yesterday's streak alive until midnight.
class _ActivityStreakCard extends StatelessWidget {
  final List<Map<String, dynamic>> activities;
  const _ActivityStreakCard({required this.activities});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final days = <DateTime>{};
    for (final a in activities) {
      final t = parseApiDateTime(a['started_at']);
      if (t != null) days.add(DateUtils.dateOnly(t));
    }
    final today = DateUtils.dateOnly(DateTime.now());
    var cursor = days.contains(today) ? today : today.subtract(const Duration(days: 1));
    var streak = 0;
    while (days.contains(cursor)) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    final week = [for (var i = 6; i >= 0; i--) today.subtract(Duration(days: i))];
    final active7 = week.where(days.contains).length;
    const letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return DashCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(LucideIcons.flame, size: 22, color: streak > 0 ? AppColors.primary : p.textMuted),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              streak == 0 ? 'Start a streak today' : '$streak-day streak',
              style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w800),
            ),
          ),
          Text('$active7 of 7 days', style: AppTypography.caption.copyWith(color: p.textSecondary)),
        ]),
        const SizedBox(height: 12),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          for (final d in week)
            Column(children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: days.contains(d) ? AppColors.primary : p.surfaceSecondary,
                  border: d == today ? Border.all(color: AppColors.primary, width: 2) : null,
                ),
                child: days.contains(d) ? const Icon(LucideIcons.check, size: 16, color: AppColors.onPrimary) : null,
              ),
              const SizedBox(height: 4),
              Text(letters[d.weekday - 1], style: AppTypography.caption.copyWith(color: p.textSecondary, fontSize: 11)),
            ]),
        ]),
        if (streak > 0 && !days.contains(today)) ...[
          const SizedBox(height: 10),
          Text('Move today to keep your streak going.', style: AppTypography.caption.copyWith(color: p.textSecondary)),
        ],
      ]),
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
    return DashCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      child: Column(
        children: [
          Icon(icon, size: 22, color: AppColors.primary),
          const SizedBox(height: 6),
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
  final started = parseApiDateTime(act['started_at']);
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
