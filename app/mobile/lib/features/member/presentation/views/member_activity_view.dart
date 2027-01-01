import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/api/api_error.dart';
import '../../../../shared/widgets/repsi_card.dart';
import '../../../../shared/widgets/repsi_error_state.dart';
import '../../../activity/views/activity_detail_view.dart';
import '../../../attendance/providers/attendance_provider.dart';
import '../../../auth/providers/auth_provider.dart';
import '../../../health/data/health_models.dart';
import '../../../health/providers/health_provider.dart';
import '../../../personal/data/personal_repository.dart';
import '../../../personal/providers/personal_provider.dart';
import '../../../personal/views/activity_logger_view.dart';
import '../../../../l10n/l10n.dart';
import '../../../../app/theme/repsi_palette.dart';

/// "Running, 25 Dec" from the raw type and date, or "Running, waiting to sync" for one still on the phone.
String _activityLine(Map act) {
  final type = (act['activity_type']?.toString() ?? '').replaceAll('_', ' ').trim();
  final name = type.isEmpty ? 'Workout' : type[0].toUpperCase() + type.substring(1);
  final day = DateTime.tryParse(act['performed_on']?.toString() ?? '');
  return day == null ? '$name, waiting to sync' : '$name, ${DateFormat('d MMM').format(day)}';
}

/// Unified Progress view combining 30/90/180-day personal analytics (consistency, volume,
/// PRs, activity history, body measurements), Health Connect activity, and gym visits when linked.
class MemberActivityView extends ConsumerStatefulWidget {
  const MemberActivityView({super.key});

  @override
  ConsumerState<MemberActivityView> createState() => _MemberActivityViewState();
}

class _MemberActivityViewState extends ConsumerState<MemberActivityView> {
  int _days = 30;

  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(healthProvider.notifier).load());
    Future.microtask(() => ref.read(personalFitnessProvider.notifier).refreshAll());
  }

  Future<void> _showLogMeasurementSheet() async {
    final valueCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    var metric = 'weight';
    var unit = 'kg';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.viewInsetsOf(ctx).bottom + 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Add a measurement', style: AppTypography.headingMedium),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: metric,
                decoration: const InputDecoration(labelText: 'What did you measure?', border: OutlineInputBorder()),
                items: const [
                  DropdownMenuItem(value: 'weight', child: Text('Body Weight (kg)')),
                  DropdownMenuItem(value: 'body_fat', child: Text('Body Fat (%)')),
                  DropdownMenuItem(value: 'waist', child: Text('Waist (cm)')),
                  DropdownMenuItem(value: 'chest', child: Text('Chest (cm)')),
                  DropdownMenuItem(value: 'arm', child: Text('Arm (cm)')),
                ],
                onChanged: (v) {
                  setModalState(() {
                    metric = v ?? 'weight';
                    unit = metric == 'weight' ? 'kg' : (metric == 'body_fat' ? '%' : 'cm');
                  });
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: valueCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: 'Value ($unit)', border: const OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(labelText: 'Notes (Optional)', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () async {
                  final parsed = double.tryParse(valueCtrl.text.trim());
                  if (parsed == null || parsed <= 0) return;
                  await ref.read(personalRepositoryProvider).addMeasurement({
                    'metric': metric,
                    'value': parsed,
                    'unit': unit,
                    if (noteCtrl.text.trim().isNotEmpty) 'notes': noteCtrl.text.trim(),
                  });
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                  ref.invalidate(personalProgressProvider(_days));
                },
                child: const Text('Save Measurement'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final hasGym = user?.hasGym ?? false;
    final health = ref.watch(healthProvider);
    final personalState = ref.watch(personalFitnessProvider);
    final progressAsync = ref.watch(personalProgressProvider(_days));
    final attendance = hasGym ? ref.watch(myAttendanceProvider) : null;

    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text('Progress', style: AppTypography.heading.copyWith(fontSize: 20, fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            tooltip: 'Add a past workout',
            onPressed: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => const ActivityLoggerView()));
              if (mounted) ref.invalidate(personalProgressProvider(_days));
            },
            icon: const Icon(LucideIcons.plus, color: AppColors.primary),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          if (hasGym) ref.invalidate(myAttendanceProvider);
          ref.invalidate(personalProgressProvider(_days));
          await Future.wait([
            ref.read(healthProvider.notifier).load(),
            ref.read(personalFitnessProvider.notifier).refreshAll(),
          ]);
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(AppSpacing.pageHorizontalPadding, 0, AppSpacing.pageHorizontalPadding, 24),
          children: [
            SegmentedButton<int>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 1, label: Text('Daily')),
                ButtonSegment(value: 30, label: Text('Weekly')),
                ButtonSegment(value: 365, label: Text('Monthly')),
                ButtonSegment(value: 1826, label: Text('Yearly')),
              ],
              selected: {_days},
              onSelectionChanged: (s) => setState(() => _days = s.first),
            ),
            const SizedBox(height: 12),
            if (personalState.pendingOffline.isNotEmpty) ...[
              RepsiCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  children: [
                    const Icon(LucideIcons.cloudOff, size: 18, color: AppColors.warning),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${personalState.pendingOffline.length} offline workout(s) pending sync',
                        style: AppTypography.caption.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                    TextButton(
                      onPressed: () async {
                        await ref.read(personalFitnessProvider.notifier).syncOfflineQueue();
                        ref.invalidate(personalProgressProvider(_days));
                      },
                      child: const Text('Sync'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            progressAsync.when(
              loading: () => const RepsiCard(
                padding: EdgeInsets.all(20),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (_, __) => RepsiCard(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const Expanded(child: Text('Progress summary unavailable offline.')),
                    TextButton(
                      onPressed: () => ref.invalidate(personalProgressProvider(_days)),
                      child: Text(context.l10n.commonRetry),
                    ),
                  ],
                ),
              ),
              data: (prog) => _PersonalProgressSection(
                progress: prog,
                activities: personalState.activities,
                onLogMeasurement: _showLogMeasurementSheet,
                onLogActivity: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => const ActivityLoggerView()));
                  if (mounted) ref.invalidate(personalProgressProvider(_days));
                },
              ),
            ),
            const SizedBox(height: 12),
            _StepsCard(health: health),
            if (attendance != null) ...[
              const SizedBox(height: 12),
              attendance.when(
                loading: () => const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
                error: (e, _) => SizedBox(
                  height: 180,
                  child: RepsiErrorState(
                    message: e is ApiError ? e.message : context.l10n.errorLoadGymVisits,
                    onRetry: () => ref.invalidate(myAttendanceProvider),
                  ),
                ),
                data: (a) => RepsiCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(context.l10n.gymVisits, style: AppTypography.sectionHeading.copyWith(fontSize: 16, color: context.palette.text)),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          _Figure(value: '${a.totalVisits}', label: context.l10n.commonTotal),
                          _Figure(value: '${a.thisMonthVisits}', label: context.l10n.commonThisMonth),
                          _Figure(value: '${a.streakDays}', label: context.l10n.commonDayStreak),
                          _Figure(value: a.averageDurationMinutes == 0 ? '–' : '${a.averageDurationMinutes}m', label: context.l10n.avgVisit),
                        ],
                      ),
                      const Divider(height: 24),
                      if (a.recentVisits.isEmpty)
                        Text(context.l10n.noVisitsStartStreak,
                            style: AppTypography.bodySecondary.copyWith(color: context.palette.textSecondary))
                      else
                        for (final v in a.recentVisits.take(8))
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              children: [
                                const Icon(Icons.fitness_center_rounded, size: 18, color: AppColors.primary),
                                const SizedBox(width: 10),
                                Expanded(child: Text(DateFormat('EEE, d MMM · h:mm a').format(v.checkInTime))),
                                Text(v.isOpen ? context.l10n.inProgress : v.durationLabel,
                                    style: AppTypography.caption.copyWith(color: context.palette.textSecondary)),
                              ],
                            ),
                          ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PersonalProgressSection extends StatelessWidget {
  final Map<String, dynamic> progress;
  final List<Map<String, dynamic>> activities;
  final VoidCallback onLogMeasurement;
  final VoidCallback onLogActivity;

  const _PersonalProgressSection({
    required this.progress,
    required this.activities,
    required this.onLogMeasurement,
    required this.onLogActivity,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final c = Map<String, dynamic>.from(progress['consistency'] as Map? ?? const {});
    final totals = Map<String, dynamic>.from(progress['totals'] as Map? ?? const {});
    final goalProg = Map<String, dynamic>.from(progress['goal_progress'] as Map? ?? const {});
    final weeklySeries = (progress['weekly_series'] as List? ?? const []).whereType<Map>().toList();
    final prs = (progress['personal_records'] as List? ?? const []).whereType<Map>().toList();
    final measurements = (progress['measurements'] as List? ?? const []).whereType<Map>().toList();

    final maxVol = weeklySeries.fold<double>(
      100,
      (prev, e) => ((e['volume_kg'] as num?)?.toDouble() ?? 0) > prev ? (e['volume_kg'] as num).toDouble() : prev,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RepsiCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Your totals', style: AppTypography.sectionHeading.copyWith(fontSize: 16, color: p.text)),
                  Chip(label: Text('${c['rate_pct'] ?? 0}% goal')),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  _Figure(value: '${c['completed_sessions'] ?? 0}', label: 'Workouts'),
                  _Figure(value: '${c['current_streak_days'] ?? 0}d', label: 'Streak'),
                  _Figure(value: '${((totals['volume_kg'] as num?) ?? 0).round()}', label: 'Lifted (kg)'),
                  _Figure(value: '${totals['duration_minutes'] ?? 0}m', label: 'Minutes'),
                ],
              ),
              const SizedBox(height: 12),
              LinearProgressIndicator(
                value: (((goalProg['completion_pct'] as num?) ?? 0) / 100.0).clamp(0.0, 1.0),
                minHeight: 6,
                borderRadius: BorderRadius.circular(4),
              ),
              const SizedBox(height: 6),
              Text(
                'This week: ${goalProg['this_week_sessions'] ?? 0} / ${goalProg['weekly_target'] ?? 3} workouts '
                '(${(goalProg['goal']?.toString() ?? 'general_fitness').replaceAll('_', ' ')})',
                style: AppTypography.caption.copyWith(color: p.textSecondary),
              ),
            ],
          ),
        ),
        // Runs and walks lift nothing: without this the card is an empty box.
        if (weeklySeries.any((e) => ((e['volume_kg'] as num?) ?? 0) > 0)) ...[
          const SizedBox(height: 12),
          RepsiCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${switch (progress['period']) { 'day' => 'Daily', 'month' => 'Monthly', 'year' => 'Yearly', _ => 'Weekly' }} weight lifted (kg)', style: AppTypography.sectionHeading.copyWith(fontSize: 16, color: p.text)),
                const SizedBox(height: 12),
                SizedBox(
                  height: 150,
                  child: BarChart(
                    BarChartData(
                      maxY: maxVol * 1.2,
                      gridData: const FlGridData(show: false),
                      borderData: FlBorderData(show: false),
                      titlesData: FlTitlesData(
                        leftTitles: const AxisTitles(),
                        topTitles: const AxisTitles(),
                        rightTitles: const AxisTitles(),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 24,
                            getTitlesWidget: (val, _) {
                              final idx = val.toInt();
                              if (idx < 0 || idx >= weeklySeries.length) return const SizedBox.shrink();
                              final raw = weeklySeries[idx]['week_start']?.toString() ?? '';
                              final label = raw.length < 10
                                  ? raw
                                  : switch (progress['period']) {
                                      'year' => raw.substring(0, 4),
                                      'month' => '${raw.substring(5, 7)}/${raw.substring(2, 4)}',
                                      _ => raw.substring(5, 10),
                                    };
                              return Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(label, style: AppTypography.caption),
                              );
                            },
                          ),
                        ),
                      ),
                      barGroups: [
                        for (var i = 0; i < weeklySeries.length; i++)
                          BarChartGroupData(
                            x: i,
                            barRods: [
                              BarChartRodData(
                                toY: ((weeklySeries[i]['volume_kg'] as num?)?.toDouble() ?? 0),
                                width: 16,
                                color: AppColors.primary,
                                borderRadius: const BorderRadius.vertical(top: Radius.circular(AppSpacing.radiusSheet)),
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
        ],
        const SizedBox(height: 12),
        RepsiCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Best lifts', style: AppTypography.sectionHeading.copyWith(fontSize: 16, color: p.text)),
              const SizedBox(height: 8),
              if (prs.isEmpty)
                Text(
                  'Do a workout with weights and your best lifts show up here.',
                  style: AppTypography.bodySecondary.copyWith(color: p.textSecondary),
                )
              else
                for (final pr in prs.take(6))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        const Icon(LucideIcons.trophy, size: 16, color: AppColors.warning),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(pr['exercise_name']?.toString() ?? '',
                              style: AppTypography.bodySmall.copyWith(fontWeight: FontWeight.w600, color: p.text)),
                        ),
                        Text(
                          '${pr['weight_kg']} kg × ${pr['reps']} (1RM ~${pr['estimated_1rm_kg']} kg)',
                          style: AppTypography.caption.copyWith(color: p.textSecondary),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        RepsiCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Weight and measurements',
                      style: AppTypography.sectionHeading.copyWith(fontSize: 16, color: p.text)),
                  TextButton.icon(
                    onPressed: onLogMeasurement,
                    icon: const Icon(LucideIcons.plus, size: 15),
                    label: const Text('Add'),
                  ),
                ],
              ),
              if (measurements.isEmpty)
                Text('Only you can see these. Tap Add to save your weight or a tape measurement.',
                    style: AppTypography.bodySecondary.copyWith(color: p.textSecondary))
              else
                for (final m in measurements.take(6))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        const Icon(LucideIcons.scale, size: 16, color: AppColors.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text('${m['metric']}: ${m['value']} ${m['unit']}',
                              style: AppTypography.bodySmall.copyWith(fontWeight: FontWeight.w600, color: p.text)),
                        ),
                        Text(m['measured_on']?.toString() ?? '',
                            style: AppTypography.caption.copyWith(color: p.textSecondary)),
                      ],
                    ),
                  ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        RepsiCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Past activities', style: AppTypography.sectionHeading.copyWith(fontSize: 16, color: p.text)),
                  TextButton.icon(
                    onPressed: onLogActivity,
                    icon: const Icon(LucideIcons.plus, size: 15),
                    label: const Text('Add'),
                  ),
                ],
              ),
              if (activities.isEmpty)
                Text('Nothing yet. Start a workout or a run and it shows up here.',
                    style: AppTypography.bodySecondary.copyWith(color: p.textSecondary))
              else
                for (final act in activities.take(10))
                  InkWell(
                    // One still waiting to sync has no id, so there is nothing to open yet.
                    onTap: act['id'] == null
                        ? null
                        : () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ActivityDetailView(activity: act))),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          Icon(LucideIcons.activity, size: 16, color: AppColors.primary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(act['title']?.toString() ?? 'Workout',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.bodySmall.copyWith(fontWeight: FontWeight.w600, color: p.text)),
                                Text(
                                  _activityLine(act),
                                  style: AppTypography.caption.copyWith(color: p.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            (act['distance_meters'] as num?) != null && (act['distance_meters'] as num) > 0
                                ? '${((act['distance_meters'] as num) / 1000).toStringAsFixed(1)} km'
                                : '${((act['duration_seconds'] as num?)?.toInt() ?? 0) ~/ 60}m',
                            style: AppTypography.caption.copyWith(color: p.textSecondary, fontWeight: FontWeight.w600),
                          ),
                          if (act['id'] != null) ...[
                            const SizedBox(width: 6),
                            Icon(LucideIcons.chevronRight, size: 16, color: p.textMuted),
                          ],
                        ],
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StepsCard extends StatelessWidget {
  final HealthState health;

  const _StepsCard({required this.health});

  /// Seven calendar days ending today, with zero for days that have no reading.
  List<DailyActivity> _lastSevenDays() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final byDay = {for (final d in health.summary.days) DateTime(d.day.year, d.day.month, d.day.day): d};
    return [
      for (var i = 6; i >= 0; i--)
        byDay[today.subtract(Duration(days: i))] ?? DailyActivity(day: today.subtract(Duration(days: i))),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final nf = NumberFormat.decimalPattern();
    if (!health.connected) {
      return RepsiCard(
        padding: const EdgeInsets.all(16),
        child: Text(
          health.availability == HealthAvailability.unsupported
              ? context.l10n.healthStepsAndroidOnly
              : context.l10n.healthConnectFromHome,
          style: AppTypography.bodySecondary.copyWith(color: context.palette.textSecondary),
        ),
      );
    }

    final days = _lastSevenDays();
    final maxSteps = days.map((d) => d.steps).fold<int>(0, (a, b) => a > b ? a : b);
    return RepsiCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.l10n.stepsThisWeek, style: AppTypography.sectionHeading.copyWith(fontSize: 16, color: context.palette.text)),
          const SizedBox(height: 4),
          Text(context.l10n.healthStepsSummary(nf.format(health.summary.totalSteps), nf.format(health.summary.averageSteps)),
              style: AppTypography.caption.copyWith(color: context.palette.textSecondary)),
          const SizedBox(height: 16),
          SizedBox(
            height: 160,
            child: Semantics(
              label: context.l10n.stepsChartSemantics,
              child: BarChart(
                BarChartData(
                  maxY: (maxSteps == 0 ? 1000 : maxSteps * 1.2).toDouble(),
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    leftTitles: const AxisTitles(),
                    topTitles: const AxisTitles(),
                    rightTitles: const AxisTitles(),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 24,
                        getTitlesWidget: (value, meta) {
                          final day = days[value.toInt()].day;
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(DateFormat('E').format(day).substring(0, 1), style: AppTypography.caption),
                          );
                        },
                      ),
                    ),
                  ),
                  barTouchData: BarTouchData(
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipItem: (group, _, rod, __) => BarTooltipItem(
                        nf.format(rod.toY.round()),
                        const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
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
                            width: 18,
                            color: i == days.length - 1 ? AppColors.primary : AppColors.primary.withValues(alpha: 0.45),
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(AppSpacing.radiusSheet)),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  final String value;
  final String label;

  const _Figure({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: AppTypography.heading.copyWith(fontSize: 20, color: context.palette.text))),
          Text(label, textAlign: TextAlign.center, style: AppTypography.caption.copyWith(color: context.palette.textSecondary)),
        ],
      ),
    );
  }
}
