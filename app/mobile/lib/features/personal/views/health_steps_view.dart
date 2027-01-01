import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../../shared/widgets/repsi_card.dart';
import '../../../shared/widgets/track_progress.dart';
import '../../activity/views/share_cards_view.dart';
import '../../activity/widgets/activity_format.dart';
import '../../health/data/health_models.dart';
import '../../health/providers/health_provider.dart';
import '../../health/providers/workout_sync_provider.dart';
import '../providers/personal_provider.dart';

/// Steps counted by the phone (Health Connect or Apple Health), the daily goal and reminders.
/// With no reading the page says so and how to fix it; it never shows a guess or a bare 0.
class HealthStepsView extends ConsumerStatefulWidget {
  const HealthStepsView({super.key});

  @override
  ConsumerState<HealthStepsView> createState() => _HealthStepsViewState();
}

class _HealthStepsViewState extends ConsumerState<HealthStepsView> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(healthProvider.notifier).load());
    Future.microtask(() => ref.read(personalFitnessProvider.notifier).refreshAll());
  }

  Future<void> _editStepGoal(int currentGoal) async {
    var goal = currentGoal;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(context.l10n.stepsDailyGoal),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(context.l10n.stepsPerDay('$goal'), style: AppTypography.headingSmall),
              Slider(
                value: goal.toDouble(),
                min: 2000,
                max: 25000,
                divisions: 23,
                onChanged: (v) => setDlg(() => goal = (v / 1000).round() * 1000),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(context.l10n.commonCancel)),
            FilledButton(
              onPressed: () async {
                final existing = Map<String, dynamic>.from(ref.read(personalFitnessProvider).profile ?? const {});
                await ref.read(personalFitnessProvider.notifier).saveProfile({
                  'goal': existing['goal'] ?? 'general_fitness',
                  'experience': existing['experience'] ?? 'beginner',
                  'activity_level': existing['activity_level'] ?? 'moderately_active',
                  'preferred_activities': existing['preferred_activities'] ?? ['walking', 'strength'],
                  'available_equipment': existing['available_equipment'] ?? ['bodyweight'],
                  'preferred_days': existing['preferred_days'] ?? [0, 2, 4],
                  'workout_days_per_week': existing['workout_days_per_week'] ?? 3,
                  'workout_duration_minutes': existing['workout_duration_minutes'] ?? 45,
                  'daily_step_goal': goal,
                  'onboarding_completed': true,
                });
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: Text(context.l10n.commonSave),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _logManualSteps() async {
    final stepsCtrl = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.viewInsetsOf(ctx).bottom + 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(context.l10n.stepsTypeIn, style: AppTypography.headingMedium),
            const SizedBox(height: 6),
            Text(
              context.l10n.stepsTypeInHelp,
              style: AppTypography.caption,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: stepsCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: context.l10n.stepsToday, hintText: '6500'),
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: () async {
                final steps = int.tryParse(stepsCtrl.text.trim());
                if (steps == null || steps <= 0 || steps > 200000) return;
                await ref.read(healthRepositoryProvider).upload([
                  DailyActivity(day: DateTime.now(), steps: steps),
                ], source: 'manual');
                await ref.read(healthProvider.notifier).load();
                await ref.read(personalFitnessProvider.notifier).refreshAll();
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: Text(context.l10n.stepsSave),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = context.l10n;
    final health = ref.watch(healthProvider);
    final profile = ref.watch(personalFitnessProvider).profile;
    final stepGoal = (profile?['daily_step_goal'] as num?)?.toInt() ?? 10000;
    final reminders = profile?['reminder_settings'] is Map
        ? Map<String, dynamic>.from(profile!['reminder_settings'] as Map)
        : <String, dynamic>{};

    final summary = health.summary;
    final days = summary.days;
    final now = DateTime.now();
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    final yesterdaySteps = days.where((d) => DateUtils.isSameDay(d.day, yesterday)).fold<int>(0, (m, d) => d.steps > m ? d.steps : m);
    final today = summary.stepsToday;
    final number = NumberFormat.decimalPattern();
    final title = AppTypography.headingMedium.copyWith(color: p.text, fontSize: 20);

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        backgroundColor: p.background,
        elevation: 0,
        title: Text(l.stepsTitle, style: AppTypography.headingMedium.copyWith(color: p.text)),
        actions: [
          IconButton(tooltip: l.stepsEditGoal, onPressed: () => _editStepGoal(stepGoal), icon: const Icon(LucideIcons.target, size: 20)),
          const SizedBox(width: 8),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(healthProvider.notifier).load(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.pageHorizontalPadding, 8, AppSpacing.pageHorizontalPadding, 28),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: AppColors.ink, borderRadius: BorderRadius.circular(AppSpacing.radiusCard)),
              child: Column(children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: TrackProgress(
                    lanes: [TrackLane.of(done: today ?? 0, goal: stepGoal, color: AppColors.primary, label: l.stepsTitle)],
                    child: today == null
                        ? Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 28),
                            child: Text(l.stepsNoneYet,
                                textAlign: TextAlign.center, style: AppTypography.headingMedium.copyWith(color: Colors.white, fontSize: 22)),
                          )
                        : FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Column(mainAxisSize: MainAxisSize.min, children: [
                              Text(number.format(today),
                                  style: AppTypography.display.copyWith(
                                      fontSize: 48, height: 1.05, color: Colors.white, fontFeatures: const [FontFeature.tabularFigures()])),
                              Text(l.stepsOfGoal(number.format(stepGoal)),
                                  style: AppTypography.bodySmall.copyWith(color: AppColors.inkTextSecondary)),
                            ]),
                          ),
                  ),
                ),
                if (today == null) ...[
                  const SizedBox(height: 14),
                  Text('${l.stepsNoData}. ${l.stepsNoDataHelp}',
                      textAlign: TextAlign.center, style: AppTypography.bodySmall.copyWith(color: AppColors.inkTextSecondary)),
                ],
                if (days.any((d) => d.steps > 0)) ...[
                  const SizedBox(height: 18),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    _StatCol(label: l.stepsYesterday, value: yesterdaySteps == 0 ? '–' : number.format(yesterdaySteps)),
                    _StatCol(label: l.stepsAverage, value: number.format(summary.averageSteps)),
                    if (summary.totalDistanceMeters > 0)
                      _StatCol(label: l.stepsWeekDistance, value: '${(summary.totalDistanceMeters / 1000).toStringAsFixed(1)} km'),
                  ]),
                ],
                if (today != null && today > 0) ...[
                  const SizedBox(height: 16),
                  RepsiButton(
                    text: l.stepsShare,
                    leadingIcon: const Icon(LucideIcons.share2, size: 18),
                    isFullWidth: true,
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => ShareCardsView(
                        cards: statCards(
                          title: l.stepsToday,
                          date: DateFormat('EEE, d MMM yyyy').format(now),
                          stats: [
                            (l.stepsTitle, number.format(today)),
                            if ((summary.today?.distanceMeters ?? 0) >= 100) ('Distance', '${formatKm(summary.today!.distanceMeters)} km'),
                            if (today >= stepGoal) (l.stepsDailyGoal, number.format(stepGoal)),
                          ],
                        ),
                      ),
                    )),
                  ),
                ],
              ]),
            ),
            const SizedBox(height: 14),
            _SourceCard(health: health, onTypeIn: _logManualSteps),
            const SizedBox(height: 14),
            if (health.availability == HealthAvailability.available) ...[const _WatchWorkoutsCard(), const SizedBox(height: 14)],
            RepsiCard(
              padding: const EdgeInsets.all(18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l.stepsLastWeek, style: title),
                const SizedBox(height: 14),
                if (days.every((d) => d.steps == 0))
                  Text(l.stepsNoHistory, style: AppTypography.body.copyWith(color: p.textSecondary))
                else
                  SizedBox(height: 170, child: _WeekChart(days: days, goal: stepGoal)),
              ]),
            ),
            const SizedBox(height: 14),
            RepsiCard(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l.remindersTitle, style: title),
                const SizedBox(height: 6),
                for (final (key, label) in [
                  ('walk_reminder', l.remindWalk),
                  ('step_goal_reminder', l.remindSteps),
                  ('workout_reminder', l.remindWorkout),
                  ('hydration_reminder', l.remindWater),
                ])
                  _ReminderToggle(title: label, value: reminders[key] == true, onChanged: (v) => _updateReminder(profile, reminders, key, v)),
              ]),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _updateReminder(
    Map<String, dynamic>? profile,
    Map<String, dynamic> current,
    String key,
    bool value,
  ) async {
    final next = {...current, key: value};
    await ref.read(personalFitnessProvider.notifier).saveProfile({
      'goal': profile?['goal'] ?? 'general_fitness',
      'experience': profile?['experience'] ?? 'beginner',
      'activity_level': profile?['activity_level'] ?? 'moderately_active',
      'preferred_activities': profile?['preferred_activities'] ?? ['strength'],
      'available_equipment': profile?['available_equipment'] ?? ['bodyweight'],
      'preferred_days': profile?['preferred_days'] ?? [0, 2, 4],
      'workout_days_per_week': profile?['workout_days_per_week'] ?? 3,
      'workout_duration_minutes': profile?['workout_duration_minutes'] ?? 45,
      'daily_step_goal': profile?['daily_step_goal'] ?? 10000,
      'reminder_settings': next,
      'onboarding_completed': true,
    });
  }
}

class _StatCol extends StatelessWidget {
  final String label;
  final String value;
  const _StatCol({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(children: [
          Text(value, style: AppTypography.headingSmall.copyWith(color: Colors.white, fontFeatures: const [FontFeature.tabularFigures()])),
          Text(label, textAlign: TextAlign.center, style: AppTypography.caption.copyWith(color: AppColors.inkTextSecondary)),
        ]),
      );
}

/// Where steps come from on this phone, and exactly what to do when none arrive.
/// Opt-in: add runs and workouts recorded on a watch.
class _WatchWorkoutsCard extends ConsumerWidget {
  const _WatchWorkoutsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final sync = ref.watch(workoutSyncProvider);
    final notifier = ref.read(workoutSyncProvider.notifier);
    return RepsiCard(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          value: sync.enabled,
          activeTrackColor: AppColors.primary,
          onChanged: sync.busy
              ? null
              : (on) async {
                  on ? await notifier.enable() : await notifier.disable();
                  if (context.mounted && on) ref.read(personalFitnessProvider.notifier).refreshAll();
                },
          title: Text('Watch workouts', style: AppTypography.headingSmall.copyWith(color: p.text)),
        ),
        Text(
          sync.busy
              ? 'Adding your workouts…'
              : sync.enabled
                  ? 'Runs and workouts from your watch are added when you open Repsi.'
                  : 'Add runs and workouts from your watch. A run you also recorded here is not added twice.',
          style: AppTypography.body.copyWith(color: p.textSecondary),
        ),
        if (sync.added > 0)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('Added ${sync.added} ${sync.added == 1 ? 'activity' : 'activities'}.', style: AppTypography.bodySmall.copyWith(color: p.success)),
          ),
        if (sync.error != null)
          Padding(padding: const EdgeInsets.only(top: 6), child: Text(sync.error!, style: AppTypography.bodySmall.copyWith(color: p.error))),
      ]),
    );
  }
}

class _SourceCard extends ConsumerWidget {
  final HealthState health;
  final VoidCallback onTypeIn;
  const _SourceCard({required this.health, required this.onTypeIn});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final l = context.l10n;
    final apple = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
    final source = apple ? l.healthAppleName : l.healthGoogleName;
    final canConnect = health.availability != HealthAvailability.unsupported;
    final empty = health.connected && !health.syncing && health.summary.stepsToday == null;
    final body = AppTypography.body.copyWith(color: p.textSecondary);
    final notifier = ref.read(healthProvider.notifier);

    return RepsiCard(
      padding: const EdgeInsets.all(18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(health.connected ? LucideIcons.circleCheck : LucideIcons.heartPulse, size: 22, color: health.connected ? p.success : p.primaryDark),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              health.connected ? '$source: ${l.healthConnected}' : (canConnect ? l.healthSetupTitle : l.stepsTypeIn),
              style: AppTypography.headingSmall.copyWith(color: p.text),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        if (health.connected)
          Text(empty ? (apple ? l.healthAppleEmpty : l.healthAndroidEmpty) : l.healthSyncedFrom(source), style: body)
        else if (canConnect)
          for (final (i, step) in [l.healthSetup1, l.healthSetup2, apple ? l.healthSetup3Apple : l.healthSetup3].indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                CircleAvatar(
                  radius: 12,
                  backgroundColor: p.primarySoft,
                  child: Text('${i + 1}', style: AppTypography.caption.copyWith(color: p.primaryDark, fontWeight: FontWeight.w700)),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(step, style: body)),
              ]),
            )
        else
          Text(l.healthWebOnly, style: body),
        if (health.error != null) ...[
          const SizedBox(height: 8),
          Text(health.error!, style: AppTypography.bodySmall.copyWith(color: p.error)),
        ],
        const SizedBox(height: 14),
        Wrap(spacing: 8, runSpacing: 8, children: [
          if (!health.connected && canConnect)
            FilledButton(
              onPressed: notifier.connect,
              child: Text(apple
                  ? l.healthConnectApple
                  : switch (health.availability) {
                      HealthAvailability.notInstalled => l.healthInstall,
                      HealthAvailability.updateRequired => l.healthUpdate,
                      _ => l.healthConnect,
                    }),
            ),
          if (health.connected)
            FilledButton(
              onPressed: health.syncing ? null : () => notifier.sync(force: true),
              child: Text(health.syncing ? l.healthSyncing : l.healthSyncNow),
            ),
          OutlinedButton(onPressed: onTypeIn, child: Text(l.stepsTypeIn)),
          if (health.connected) TextButton(onPressed: notifier.disconnect, child: Text(l.healthDisconnect)),
        ]),
      ]),
    );
  }
}

class _WeekChart extends StatelessWidget {
  final List<DailyActivity> days;
  final int goal;
  const _WeekChart({required this.days, required this.goal});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    const hide = AxisTitles(sideTitles: SideTitles(showTitles: false));
    return BarChart(BarChartData(
      gridData: const FlGridData(show: false),
      borderData: FlBorderData(show: false),
      titlesData: FlTitlesData(
        topTitles: hide,
        rightTitles: hide,
        leftTitles: hide,
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 26,
            getTitlesWidget: (v, _) {
              final i = v.toInt();
              if (i < 0 || i >= days.length) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(DateFormat.E().format(days[i].day), style: AppTypography.caption.copyWith(color: p.textSecondary)),
              );
            },
          ),
        ),
      ),
      barGroups: [
        for (var i = 0; i < days.length; i++)
          BarChartGroupData(x: i, barRods: [
            BarChartRodData(
              toY: days[i].steps.toDouble(),
              color: days[i].steps >= goal ? AppColors.success : AppColors.primary,
              width: 18,
              borderRadius: BorderRadius.circular(9),
            ),
          ]),
      ],
    ));
  }
}

class _ReminderToggle extends StatelessWidget {
  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _ReminderToggle({required this.title, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency, // the tap effect paints on this, above the card
      child: SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        title: Text(title, style: AppTypography.bodySmall),
        value: value,
        onChanged: onChanged,
      ),
    );
  }
}
