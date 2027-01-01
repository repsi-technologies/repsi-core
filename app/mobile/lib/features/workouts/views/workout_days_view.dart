import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../shared/widgets/dash_widgets.dart';
import '../../ai/views/ai_workout_coach_view.dart';
import '../../personal/data/personal_repository.dart';
import '../../personal/providers/personal_provider.dart';
import '../exercise_demo.dart';
import '../routine_library.dart';
import '../workout_choices.dart';
import '../routines_data.dart';
import 'routine_detail_view.dart';
import 'week_plan.dart';

/// Workouts, the way people talk about them: "Today I did leg day." Pick the day on the calendar,
/// tap the workout, done. Each day type (Leg Day, Chest Day…) is the person's own list of
/// exercises; last time's weights come back automatically and PRs are tracked.
class WorkoutDaysView extends ConsumerStatefulWidget {
  const WorkoutDaysView({super.key});

  @override
  ConsumerState<WorkoutDaysView> createState() => _WorkoutDaysViewState();
}

class _WorkoutDaysViewState extends ConsumerState<WorkoutDaysView> {
  DateTime _selected = DateUtils.dateOnly(DateTime.now());
  late DateTime _month = DateTime(_selected.year, _selected.month);
  final Set<String> _busy = {};

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (ref.read(personalFitnessProvider).plans.isEmpty) ref.read(personalFitnessProvider.notifier).refreshAll();
    });
  }

  Future<void> _refresh() async {
    await ref.read(personalFitnessProvider.notifier).refreshAll();
    ref.invalidate(strengthHistoryProvider);
  }

  Future<void> _quickLog(Routine r, WorkoutInsights ins) async {
    if (_busy.contains(r.id)) return;
    HapticFeedback.mediumImpact();
    setState(() => _busy.add(r.id));
    final values = [for (final e in r.exercises) ins.prefill(e)];
    try {
      final online =
          await ref.read(personalFitnessProvider.notifier).logActivity(routineLogPayload(r, values, _selected));
      ref.invalidate(strengthHistoryProvider);
      if (!mounted) return;
      final when = DateUtils.isSameDay(_selected, DateTime.now()) ? 'today' : DateFormat.MMMd().format(_selected);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content:
            Text(online ? '${r.name} done $when ✓' : '${r.name} saved offline. It syncs when you are back online.'),
        action: SnackBarAction(label: 'Edit', onPressed: () => _open(r)),
      ));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save: $e')));
    } finally {
      if (mounted) setState(() => _busy.remove(r.id));
    }
  }

  Future<void> _undo(Routine r, WorkoutInsights ins) async {
    final sessions = (ins.byDay[dayKey(_selected)] ?? const [])
        .where((s) =>
            s['plan_id']?.toString() == r.id || (s['title']?.toString() ?? '').toLowerCase() == r.name.toLowerCase())
        .toList();
    final online = sessions.where((s) => s['_offline'] != true && s['id'] != null).toList();
    if (online.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Remove ${r.name}?'),
        content: Text('This removes it from ${DateFormat.MMMEd().format(_selected)}.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remove')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(personalRepositoryProvider).deleteActivity(online.first['id'].toString());
      ref.invalidate(strengthHistoryProvider);
      await ref.read(personalFitnessProvider.notifier).refreshAll();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not remove: $e')));
    }
  }

  void _open(Routine r) => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => RoutineDetailView(routineId: r.id, day: _selected)),
      ).then((_) => ref.invalidate(strengthHistoryProvider));

  Future<void> _addDays(List<Routine> existing) async {
    final picked = await showModalBottomSheet<List<SuggestedRoutine>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _PickDaysSheet(
          existingKeys: {for (final r in existing) r.key ?? ''},
          existingNames: {for (final r in existing) r.name.toLowerCase()}),
    );
    if (picked == null || picked.isEmpty) return;
    final repo = ref.read(personalRepositoryProvider);
    try {
      for (final s in picked) {
        await repo.createPlan(newRoutinePayload(
          s.key.startsWith('custom-') ? 'routine-${s.key}' : 'routine-${s.key}',
          s.name,
          s.exercises,
          level: s.blurb,
        ));
      }
      await ref.read(personalFitnessProvider.notifier).refreshAll();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not add: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final state = ref.watch(personalFitnessProvider);
    final routines = [
      for (final pl in state.plans)
        if (Routine.isRoutine(pl)) Routine.fromPlan(pl)
    ];
    final history = ref.watch(strengthHistoryProvider);
    final ins = WorkoutInsights.from(history.valueOrNull ?? const []);
    final selectedSessions = ins.byDay[dayKey(_selected)] ?? const [];
    final isToday = DateUtils.isSameDay(_selected, DateTime.now());
    final plannedIds = weekScheduleFrom(state.profile, routines)[_selected.weekday] ?? const <String>[];
    final planned = [for (final id in plannedIds) ...routines.where((r) => r.id == id)];
    // Planned days first, in plan order, so today's workout is the first card.
    final ordered = [...planned, ...routines.where((r) => !plannedIds.contains(r.id))];

    return Scaffold(
      backgroundColor: p.background,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            padding:
                const EdgeInsets.fromLTRB(AppSpacing.pageHorizontalPadding, 12, AppSpacing.pageHorizontalPadding, 28),
            children: [
              DashPageHeader('Workouts', actions: [
                DashHeaderAction(
                  icon: LucideIcons.trophy,
                  tooltip: 'Personal records',
                  onTap: () => _showRecords(context, ins),
                ),
                DashHeaderAction(
                  icon: LucideIcons.botMessageSquare,
                  tooltip: 'AI Coach',
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AiWorkoutCoachView())),
                ),
              ]),
              const WorkoutChoices(),
              const SizedBox(height: 16),
              _StreakRow(streak: ins.streakDays, thisWeek: ins.thisWeek),
              const SizedBox(height: 12),
              _MonthCalendar(
                month: _month,
                selected: _selected,
                doneDays: ins.byDay.keys.toSet(),
                onMonth: (m) => setState(() => _month = m),
                onSelect: (d) => setState(() => _selected = d),
              ),
              const SizedBox(height: 12),
              if (!state.loading || routines.isNotEmpty) ...[
                WeekPlanCard(routines: routines, selectedWeekday: _selected.weekday, onAddDays: () => _addDays(routines)),
                const SizedBox(height: 16),
              ],
              Text(
                isToday
                    ? 'My workouts'
                    : 'What did you train on ${DateFormat.MMMEd().format(_selected)}?',
                style: AppTypography.sectionHeading.copyWith(fontSize: 17, color: p.text),
              ),
              const SizedBox(height: 4),
              Text(
                selectedSessions.isEmpty
                    ? (planned.isNotEmpty
                        ? 'Planned for ${weekdayNames[_selected.weekday - 1]}: ${planned.map((r) => r.name).join(' + ')}.'
                        : 'Tap a workout to see it or start it. Already done? Tap its tick.')
                    : 'Done: ${selectedSessions.map((s) => s['title']).toSet().join(', ')}',
                style: AppTypography.caption.copyWith(
                    color: selectedSessions.isEmpty ? p.textSecondary : AppColors.primary, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              if (state.loading && routines.isEmpty)
                const Padding(
                    padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator(strokeWidth: 2)))
              else if (routines.isEmpty)
                _FirstRun(onPick: () => _addDays(routines))
              else
                LayoutBuilder(builder: (context, c) {
                  final cols = c.maxWidth >= 640 ? 3 : 2;
                  const gap = 10.0;
                  final w = (c.maxWidth - gap * (cols - 1)) / cols;
                  return Wrap(spacing: gap, runSpacing: gap, children: [
                    for (final r in ordered)
                      SizedBox(
                        width: w,
                        child: _RoutineCard(
                          routine: r,
                          done: ins.routineDoneOn(r, _selected),
                          busy: _busy.contains(r.id),
                          last: ins.lastFor(r),
                          onOpen: () => _open(r),
                          onTick: () => ins.routineDoneOn(r, _selected) ? _undo(r, ins) : _quickLog(r, ins),
                        ),
                      ),
                    SizedBox(width: w, child: _AddDayCard(onTap: () => _addDays(routines))),
                  ]);
                }),
            ],
          ),
        ),
      ),
    );
  }

  void _showRecords(BuildContext context, WorkoutInsights ins) {
    final p = context.palette;
    final rows = ins.prByExercise.entries.where((e) => e.value > 0).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        builder: (_, scroll) =>
            ListView(controller: scroll, padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [
          Text('Personal records',
              style: AppTypography.headingSmall.copyWith(color: p.text, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text('Heaviest weight you have logged for each exercise.',
              style: AppTypography.caption.copyWith(color: p.textSecondary)),
          const SizedBox(height: 12),
          if (rows.isEmpty)
            Text('Do a workout with weights and your best lifts show up here.',
                style: AppTypography.bodySmall.copyWith(color: p.textSecondary))
          else
            for (final e in rows)
              DashListRow(
                icon: LucideIcons.trophy,
                title: _titleCase(e.key),
                trailing: Text('${_kg(e.value)} kg',
                    style: AppTypography.labelLarge.copyWith(color: context.palette.primaryDark, fontWeight: FontWeight.w800)),
              ),
        ]),
      ),
    );
  }
}

String _kg(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
String _titleCase(String s) => s.split(' ').map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1)).join(' ');

class _StreakRow extends StatelessWidget {
  final int streak;
  final int thisWeek;
  const _StreakRow({required this.streak, required this.thisWeek});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget tile(IconData icon, String value, String label, {bool hot = false}) => Expanded(
          child: DashCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(children: [
              Icon(icon, size: 22, color: hot ? AppColors.primary : p.textSecondary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w800, fontSize: 16)),
                  Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.caption.copyWith(color: p.textSecondary, fontSize: 11)),
                ]),
              ),
            ]),
          ),
        );
    return Row(children: [
      tile(LucideIcons.flame, streak > 0 ? '$streak day${streak == 1 ? '' : 's'}' : 'Start today', 'Workout streak',
          hot: streak > 0),
      const SizedBox(width: 10),
      tile(LucideIcons.calendarCheck, '$thisWeek', 'This week', hot: thisWeek > 0),
    ]);
  }
}

class _MonthCalendar extends StatelessWidget {
  final DateTime month;
  final DateTime selected;
  final Set<String> doneDays;
  final ValueChanged<DateTime> onMonth;
  final ValueChanged<DateTime> onSelect;
  const _MonthCalendar(
      {required this.month,
      required this.selected,
      required this.doneDays,
      required this.onMonth,
      required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final today = DateUtils.dateOnly(DateTime.now());
    final first = DateTime(month.year, month.month);
    final daysIn = DateUtils.getDaysInMonth(month.year, month.month);
    final lead = first.weekday - 1; // Monday first
    final canNext = DateTime(month.year, month.month + 1).isBefore(DateTime(today.year, today.month + 1));
    return DashCard(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: Column(children: [
        Row(children: [
          IconButton(
            tooltip: 'Previous month',
            icon: Icon(LucideIcons.chevronLeft, color: p.text, size: 20),
            onPressed: () => onMonth(DateTime(month.year, month.month - 1)),
          ),
          Expanded(
            child: Text(DateFormat.yMMMM().format(month),
                textAlign: TextAlign.center,
                style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w800)),
          ),
          IconButton(
            tooltip: 'Next month',
            icon: Icon(LucideIcons.chevronRight, color: canNext ? p.text : p.textDisabled, size: 20),
            onPressed: canNext ? () => onMonth(DateTime(month.year, month.month + 1)) : null,
          ),
        ]),
        Row(children: [
          for (final d in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
            Expanded(
                child: Center(
                    child: Text(d,
                        style: AppTypography.caption.copyWith(color: p.textMuted, fontWeight: FontWeight.w700)))),
        ]),
        const SizedBox(height: 6),
        for (var week = 0; week * 7 < lead + daysIn; week++)
          Row(children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Builder(builder: (context) {
                  final n = week * 7 + i - lead + 1;
                  if (n < 1 || n > daysIn) return const SizedBox(height: 40);
                  final d = DateTime(month.year, month.month, n);
                  final done = doneDays.contains(dayKey(d));
                  final isSel = DateUtils.isSameDay(d, selected);
                  final isToday = DateUtils.isSameDay(d, today);
                  final future = d.isAfter(today);
                  return Semantics(
                    button: true,
                    selected: isSel,
                    label: '${DateFormat.MMMEd().format(d)}${done ? ', workout done' : ''}',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                      onTap: future ? null : () => onSelect(d),
                      child: SizedBox(
                        height: 40,
                        child: Center(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: done ? AppColors.primary : (isSel ? p.primarySoft : null),
                              border: Border.all(
                                color: isSel ? AppColors.primary : (isToday ? p.borderStrong : Colors.transparent),
                                width: isSel ? 2 : 1,
                              ),
                            ),
                            child: Center(
                              child: done
                                  ? const Icon(LucideIcons.check, size: 16, color: AppColors.onPrimary)
                                  : Text('$n',
                                      style: AppTypography.caption.copyWith(
                                        color: future ? p.textDisabled : p.text,
                                        fontWeight: isToday || isSel ? FontWeight.w800 : FontWeight.w500,
                                      )),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
          ]),
      ]),
    );
  }
}

class _RoutineCard extends StatelessWidget {
  final Routine routine;
  final bool done;
  final bool busy;
  final Map<String, dynamic>? last;
  final VoidCallback onOpen;
  final VoidCallback onTick;
  const _RoutineCard(
      {required this.routine,
      required this.done,
      required this.busy,
      required this.last,
      required this.onOpen,
      required this.onTick});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final lastDay = DateTime.tryParse(last?['performed_on']?.toString() ?? '');
    final ago = lastDay == null ? 'Not done yet' : _ago(lastDay);
    return Material(
      color: done ? AppColors.primary.withValues(alpha: 0.12) : p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusTile),
        side: BorderSide(color: done ? AppColors.primary : p.border, width: done ? 1.5 : 1),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.radiusTile),
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 10, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: p.primarySoft, borderRadius: BorderRadius.circular(AppSpacing.radiusTile)),
                child: Icon(routineIcon(routine.key, routine.name), size: 20, color: AppColors.primary),
              ),
              const Spacer(),
              Semantics(
                button: true,
                label: done ? '${routine.name} done. Tap to remove' : 'Mark ${routine.name} done',
                child: InkResponse(
                  onTap: busy ? null : onTick,
                  radius: 26,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: done ? AppColors.primary : Colors.transparent,
                      border: Border.all(color: done ? AppColors.primary : p.borderStrong, width: 2),
                    ),
                    child: busy
                        ? const Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator(strokeWidth: 2))
                        : Icon(LucideIcons.check, size: 18, color: done ? AppColors.onPrimary : p.textMuted),
                  ),
                ),
              ),
            ]),
            const SizedBox(height: 12),
            Text(routine.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 2),
            Text('${routine.exercises.length} exercises · $ago',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.caption.copyWith(color: p.textSecondary, fontSize: 11)),
          ]),
        ),
      ),
    );
  }

  static String _ago(DateTime d) {
    final days = DateUtils.dateOnly(DateTime.now()).difference(DateUtils.dateOnly(d)).inDays;
    if (days <= 0) return 'Today';
    if (days == 1) return 'Yesterday';
    if (days < 7) return '$days days ago';
    return DateFormat.MMMd().format(d);
  }
}

class _AddDayCard extends StatelessWidget {
  final VoidCallback onTap;
  const _AddDayCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      child: Container(
        height: 124,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          border: Border.all(color: p.borderStrong, style: BorderStyle.solid),
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(LucideIcons.plus, color: AppColors.primary),
          const SizedBox(height: 6),
          Text('Add a day', style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w700)),
          Text('Leg, chest, your own…', style: AppTypography.caption.copyWith(color: p.textSecondary, fontSize: 11)),
        ]),
      ),
    );
  }
}

class _FirstRun extends StatelessWidget {
  final VoidCallback onPick;
  const _FirstRun({required this.onPick});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return DashCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const DashIconBox(icon: LucideIcons.dumbbell),
        const SizedBox(height: 12),
        Text('What do you train?',
            style: AppTypography.headingSmall.copyWith(color: p.text, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(
          'Pick your days: Leg Day, Chest Day, Back Day… Each comes with suggested exercises you can change, '
          'remove or add to. Then just tick the day you trained.',
          style: AppTypography.bodySmall.copyWith(color: p.textSecondary),
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: onPick,
          icon: const Icon(LucideIcons.plus, size: 18),
          label: const Text('Pick my workout days'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        ),
      ]),
    );
  }
}

/// Choose suggested days (multi-select) or name your own.
class _PickDaysSheet extends StatefulWidget {
  final Set<String> existingKeys;
  final Set<String> existingNames;
  const _PickDaysSheet({required this.existingKeys, required this.existingNames});

  @override
  State<_PickDaysSheet> createState() => _PickDaysSheetState();
}

class _PickDaysSheetState extends State<_PickDaysSheet> {
  final _picked = <String>{};
  var _level = WorkoutLevel.beginner;
  final _custom = TextEditingController();

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final available = suggestedRoutines
        .where((s) =>
            !widget.existingKeys.contains('routine-${s.key}') && !widget.existingNames.contains(s.name.toLowerCase()))
        .toList();
    void done() {
      final out = [
        for (final s in available)
          if (_picked.contains(s.key)) SuggestedRoutine(s.key, s.name, s.icon, _level.label, exercisesFor(s, _level)),
      ];
      final name = _custom.text.trim();
      if (name.length >= 2) {
        out.add(SuggestedRoutine(
            'custom-${DateTime.now().millisecondsSinceEpoch}', name, LucideIcons.dumbbell, '', const []));
      }
      Navigator.pop(context, out);
    }

    final pickedRoutines = [
      for (final s in available)
        if (_picked.contains(s.key)) s
    ];
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Add workout days',
              style: AppTypography.headingSmall.copyWith(color: p.text, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text('Pick your level, then the days you train. Change any exercise later.',
              style: AppTypography.caption.copyWith(color: p.textSecondary)),
          const SizedBox(height: 14),
          SegmentedButton<WorkoutLevel>(
            segments: [
              for (final l in WorkoutLevel.values) ButtonSegment(
                  value: l,
                  label: FittedBox(fit: BoxFit.scaleDown, child: Text(l.label, maxLines: 1, softWrap: false)),
                ),
            ],
            selected: {_level},
            showSelectedIcon: false,
            onSelectionChanged: (v) => setState(() => _level = v.first),
            style: SegmentedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              selectedBackgroundColor: AppColors.primary,
              selectedForegroundColor: Colors.white,
            ),
          ),
          const SizedBox(height: 6),
          Text(_level.blurb, style: AppTypography.caption.copyWith(color: p.textSecondary)),
          const SizedBox(height: 14),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final s in available)
              FilterChip(
                avatar: Icon(s.icon, size: 16, color: _picked.contains(s.key) ? AppColors.onPrimary : AppColors.primary),
                label: Text(s.name),
                selected: _picked.contains(s.key),
                showCheckmark: false,
                selectedColor: AppColors.primary,
                labelStyle: AppTypography.caption
                    .copyWith(color: _picked.contains(s.key) ? AppColors.onPrimary : p.text, fontWeight: FontWeight.w700),
                onSelected: (v) => setState(() => v ? _picked.add(s.key) : _picked.remove(s.key)),
              ),
          ]),
          for (final s in pickedRoutines) ...[
            const SizedBox(height: 12),
            _LevelPreview(routine: s, level: _level),
          ],
          const SizedBox(height: 16),
          TextField(
            controller: _custom,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
                labelText: 'Or name your own (e.g. Glutes & Hams)', prefixIcon: Icon(LucideIcons.pencil, size: 18)),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => done(),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _picked.isEmpty && _custom.text.trim().length < 2 ? null : done,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            child: Text(_picked.isEmpty && _custom.text.trim().length < 2
                ? 'Pick at least one'
                : 'Add ${_picked.length + (_custom.text.trim().length >= 2 ? 1 : 0)}'),
          ),
        ]),
      ),
    );
  }
}

/// What a picked day looks like at the chosen level: exercises with demos, sets × reps, time.
class _LevelPreview extends StatelessWidget {
  final SuggestedRoutine routine;
  final WorkoutLevel level;
  const _LevelPreview({required this.routine, required this.level});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final list = exercisesFor(routine, level);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: p.cardBorder,
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(routine.icon, size: 16, color: AppColors.primary),
          const SizedBox(width: 6),
          Expanded(
            child: Text(routine.name,
                style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w800)),
          ),
          Text('${level.label} · ${list.length} exercises · ~${estimatedMinutes(list)} min',
              style: AppTypography.caption.copyWith(color: p.textSecondary, fontSize: 11)),
        ]),
        const SizedBox(height: 8),
        for (final e in list)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: InkWell(
              onTap: () => showExerciseGuide(context, e.name),
              borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
              child: Row(children: [
                ExerciseDemo(name: e.name, size: 36, animate: false, radius: BorderRadius.circular(AppSpacing.radiusLg)),
                const SizedBox(width: 10),
                Expanded(
                    child: Text(e.name,
                        style: AppTypography.bodySmall.copyWith(color: p.text, fontWeight: FontWeight.w600))),
                Text('${e.sets} × ${e.reps}', style: AppTypography.caption.copyWith(color: p.textSecondary)),
              ]),
            ),
          ),
      ]),
    );
  }
}
