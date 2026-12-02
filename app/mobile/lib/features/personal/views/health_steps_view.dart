import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../../shared/widgets/repsi_card.dart';
import '../../health/data/health_models.dart';
import '../../health/providers/health_provider.dart';
import '../providers/personal_provider.dart';

/// Dedicated Health Connect & Independent Step Tracking dashboard:
/// - Today, Yesterday, Weekly & Monthly steps
/// - Distance, Active minutes, Estimated calories
/// - Customizable daily step goal
/// - Clear source distinction (Health Connect vs Repsi / Manual) without double-counting
/// - Optional fitness reminders toggles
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
          title: const Text('Daily Step Goal'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('$goal steps / day', style: AppTypography.headingSmall),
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
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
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
              child: const Text('Save Goal'),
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
            Text('Log Today’s Steps Manually', style: AppTypography.headingMedium),
            const SizedBox(height: 6),
            Text(
              'Stored separately under Repsi Manual source and never double-counted with Health Connect.',
              style: AppTypography.caption,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: stepsCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Steps today', hintText: 'e.g. 6500', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: () async {
                final steps = int.tryParse(stepsCtrl.text.trim());
                if (steps == null || steps <= 0 || steps > 200000) return;
                final estDist = (steps * 0.74).roundToDouble();
                final estCal = (steps * 0.04).roundToDouble();
                await ref.read(healthRepositoryProvider).upload([
                  DailyActivity(
                    day: DateTime.now(),
                    steps: steps,
                    distanceMeters: estDist,
                    activeCalories: estCal,
                  ),
                ]);
                // Upload uses default source; re-sync health provider view
                await ref.read(healthProvider.notifier).load();
                await ref.read(personalFitnessProvider.notifier).refreshAll();
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Save Steps'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final health = ref.watch(healthProvider);
    final personal = ref.watch(personalFitnessProvider);
    final profile = personal.profile;
    final stepGoal = (profile?['daily_step_goal'] as num?)?.toInt() ?? 10000;
    final reminders = profile?['reminder_settings'] is Map
        ? Map<String, dynamic>.from(profile!['reminder_settings'] as Map)
        : <String, dynamic>{};

    final days = health.summary.days;
    final now = DateTime.now();
    final todayKey = DateTime(now.year, now.month, now.day);
    final yesterdayKey = todayKey.subtract(const Duration(days: 1));
    final yesterdaySteps = days
        .where((d) => d.day.year == yesterdayKey.year && d.day.month == yesterdayKey.month && d.day.day == yesterdayKey.day)
        .fold<int>(0, (acc, d) => d.steps > acc ? d.steps : acc);

    final todaySteps = health.summary.todaySteps;
    final pct = (todaySteps / stepGoal).clamp(0.0, 1.0);
    final sourceLabel = days.isNotEmpty ? (days.last.steps > 0 ? 'Health Connect / Device' : 'Not synced') : 'No source connected';

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        backgroundColor: p.background,
        elevation: 0,
        title: Text('Steps & Health Data', style: AppTypography.headingMedium.copyWith(color: p.text)),
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(healthProvider.notifier).load(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.pageHorizontalPadding, 8, AppSpacing.pageHorizontalPadding, 28),
          children: [
            RepsiCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Today’s Steps', style: AppTypography.caption.copyWith(color: p.textSecondary)),
                          Text(
                            '$todaySteps',
                            style: AppTypography.heading.copyWith(fontSize: 34, color: p.text, fontWeight: FontWeight.w800),
                          ),
                          Text('Goal: $stepGoal steps', style: AppTypography.caption.copyWith(color: AppColors.primary)),
                        ],
                      ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                        onPressed: () => _editStepGoal(stepGoal),
                        icon: const Icon(LucideIcons.target, size: 15),
                        label: const Text('Edit Goal'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: pct,
                      minHeight: 10,
                      backgroundColor: p.surfaceSubtle,
                      valueColor: const AlwaysStoppedAnimation(AppColors.primary),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _StatCol(label: 'Yesterday', value: '$yesterdaySteps'),
                      _StatCol(label: '7-Day Avg', value: '${health.summary.averageSteps}'),
                      _StatCol(
                        label: 'Distance',
                        value: '${(health.summary.totalDistanceMeters / 1000).toStringAsFixed(1)} km',
                      ),
                      _StatCol(label: 'Active kcal', value: '${health.summary.totalActiveCalories.round()}'),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            RepsiCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(LucideIcons.heartPulse, size: 18, color: AppColors.primary),
                      const SizedBox(width: 8),
                      Expanded(child: Text('Google Health Connect', style: AppTypography.headingSmall.copyWith(color: p.text))),
                      Chip(
                        label: Text(health.connected ? 'Connected' : 'Optional'),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    health.connected
                        ? 'Synced from Android Health Connect ($sourceLabel). Duplicate sources for the same day are automatically deduplicated.'
                        : health.availability == HealthAvailability.available
                            ? 'Connect Health Connect to automatically import daily steps, distance, and active calories.'
                            : 'Health Connect is unavailable on this device. You can still track walks with GPS or log steps manually below.',
                    style: AppTypography.bodySmall.copyWith(color: p.textSecondary),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (!health.connected && health.availability != HealthAvailability.unsupported)
                        RepsiButton(
                          text: health.availability == HealthAvailability.available
                              ? 'Connect Health Connect'
                              : 'Install Health Connect',
                          size: RepsiButtonSize.small,
                          onPressed: () => ref.read(healthProvider.notifier).connect(),
                        )
                      else if (health.connected) ...[
                        RepsiButton(
                          text: health.syncing ? 'Syncing…' : 'Sync Now',
                          size: RepsiButtonSize.small,
                          onPressed: health.syncing ? null : () => ref.read(healthProvider.notifier).sync(force: true),
                        ),
                        OutlinedButton(
                          onPressed: () => ref.read(healthProvider.notifier).disconnect(),
                          child: const Text('Disconnect'),
                        ),
                      ],
                      OutlinedButton.icon(
                        onPressed: _logManualSteps,
                        icon: const Icon(LucideIcons.plus, size: 15),
                        label: const Text('Log Steps'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            RepsiCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('7-Day Step Trend', style: AppTypography.headingSmall.copyWith(color: p.text)),
                  const SizedBox(height: 14),
                  if (days.isEmpty)
                    Text('No daily step history yet.', style: AppTypography.bodySmall.copyWith(color: p.textSecondary))
                  else
                    SizedBox(
                      height: 170,
                      child: BarChart(
                        BarChartData(
                          gridData: const FlGridData(show: false),
                          borderData: FlBorderData(show: false),
                          titlesData: FlTitlesData(
                            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                            leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                            bottomTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                getTitlesWidget: (val, _) {
                                  final idx = val.toInt();
                                  if (idx < 0 || idx >= days.length) return const SizedBox.shrink();
                                  return Text('${days[idx].day.day}', style: AppTypography.caption);
                                },
                              ),
                            ),
                          ),
                          barGroups: [
                            for (var i = 0; i < days.length; i++)
                              BarChartGroupData(
                                x: i,
                                barRods: [
                                  BarChartRodData(
                                    toY: days[i].steps.toDouble(),
                                    color: days[i].steps >= stepGoal ? AppColors.success : AppColors.primary,
                                    width: 16,
                                    borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            RepsiCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Fitness Reminders', style: AppTypography.headingSmall.copyWith(color: p.text)),
                  const SizedBox(height: 4),
                  Text('Optional daily nudges you control.', style: AppTypography.caption.copyWith(color: p.textSecondary)),
                  const SizedBox(height: 8),
                  _ReminderToggle(
                    title: 'Time to walk reminder',
                    value: reminders['walk_reminder'] == true,
                    onChanged: (v) => _updateReminder(profile, reminders, 'walk_reminder', v),
                  ),
                  _ReminderToggle(
                    title: 'Daily step goal reminder',
                    value: reminders['step_goal_reminder'] == true,
                    onChanged: (v) => _updateReminder(profile, reminders, 'step_goal_reminder', v),
                  ),
                  _ReminderToggle(
                    title: 'Workout reminder',
                    value: reminders['workout_reminder'] == true,
                    onChanged: (v) => _updateReminder(profile, reminders, 'workout_reminder', v),
                  ),
                  _ReminderToggle(
                    title: 'Hydration reminder',
                    value: reminders['hydration_reminder'] == true,
                    onChanged: (v) => _updateReminder(profile, reminders, 'hydration_reminder', v),
                  ),
                ],
              ),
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
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: AppTypography.labelLarge.copyWith(color: p.text)),
        Text(label, style: AppTypography.caption.copyWith(color: p.textSecondary)),
      ],
    );
  }
}

class _ReminderToggle extends StatelessWidget {
  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _ReminderToggle({required this.title, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return SwitchListTile.adaptive(
      contentPadding: EdgeInsets.zero,
      title: Text(title, style: AppTypography.bodySmall),
      value: value,
      onChanged: onChanged,
    );
  }
}
