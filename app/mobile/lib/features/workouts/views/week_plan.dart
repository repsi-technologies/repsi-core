import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../shared/widgets/dash_widgets.dart';
import '../../personal/data/personal_repository.dart';
import '../../personal/providers/personal_provider.dart';
import '../routine_library.dart';
import '../routines_data.dart';
import '../../../app/theme/app_spacing.dart';

const weekdayNames = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const _short = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// Weekday (1 = Mon) → routine plan ids, from the profile. Ids of removed days are dropped.
Map<int, List<String>> weekScheduleFrom(Map<String, dynamic>? profile, List<Routine> routines) {
  final raw = (profile?['weekly_schedule'] as Map?) ?? const {};
  final live = {for (final r in routines) r.id};
  return {
    for (var d = 1; d <= 7; d++)
      d: [for (final id in (raw['$d'] as List? ?? const [])) if (live.contains(id.toString())) id.toString()],
  };
}

Future<void> saveWeekSchedule(WidgetRef ref, Map<int, List<String>> schedule) =>
    ref.read(personalFitnessProvider.notifier).saveProfile({
      'weekly_schedule': {for (final e in schedule.entries) '${e.key}': e.value},
    });

/// Proven splits by training days per week, as routine keys per training day.
const _splits = <int, List<(int, List<String>)>>{
  2: [(1, ['full']), (4, ['full'])],
  3: [(1, ['push']), (3, ['pull']), (5, ['legs'])],
  4: [(1, ['chest', 'arms']), (2, ['back']), (4, ['legs', 'abs']), (5, ['shoulders'])],
  5: [(1, ['chest']), (2, ['back']), (3, ['legs']), (4, ['shoulders', 'abs']), (5, ['arms'])],
  6: [(1, ['push']), (2, ['pull']), (3, ['legs']), (4, ['push']), (5, ['pull']), (6, ['legs', 'abs'])],
};

/// "My week": what's planned each weekday. Several workouts can share a day (chest + biceps).
class WeekPlanCard extends ConsumerWidget {
  const WeekPlanCard({super.key, required this.routines, required this.selectedWeekday, required this.onAddDays});

  final List<Routine> routines;
  final int selectedWeekday;
  final VoidCallback onAddDays;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final profile = ref.watch(personalFitnessProvider.select((s) => s.profile));
    final schedule = weekScheduleFrom(profile, routines);
    final byId = {for (final r in routines) r.id: r};
    final planned = schedule.values.any((v) => v.isNotEmpty);
    final today = DateTime.now().weekday;

    return DashCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Icon(LucideIcons.calendarRange, size: 18, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(child: Text('My week', style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w800))),
          TextButton.icon(
            onPressed: () => _suggest(context, ref, routines),
            icon: const Icon(LucideIcons.wandSparkles, size: 16),
            label: Text(planned ? 'Re-plan' : 'Suggest'),
          ),
        ]),
        if (!planned)
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 0, 8, 6),
            child: Text(
              'Plan what you train each day, e.g. Monday chest + biceps. Tap a day to choose, or let REPSI suggest a week.',
              style: AppTypography.caption.copyWith(color: p.textSecondary),
            ),
          ),
        for (var d = 1; d <= 7; d++)
          InkWell(
            borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
            onTap: () => _editDay(context, ref, d, routines, schedule),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
              margin: const EdgeInsets.only(right: 6),
              decoration: BoxDecoration(
                color: d == selectedWeekday ? p.primarySoft : null,
                borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
              ),
              child: Row(children: [
                SizedBox(
                  width: 44,
                  child: Text(_short[d - 1],
                      style: AppTypography.caption.copyWith(
                        color: d == today ? AppColors.primary : p.textSecondary,
                        fontWeight: d == today ? FontWeight.w800 : FontWeight.w600,
                      )),
                ),
                Expanded(
                  child: schedule[d]!.isEmpty
                      ? Text('Rest', style: AppTypography.caption.copyWith(color: p.textMuted))
                      : Wrap(spacing: 6, runSpacing: 4, children: [
                          for (final id in schedule[d]!)
                            if (byId[id] != null)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: p.surfaceSubtle,
                                  borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                                  border: Border.all(color: p.border),
                                ),
                                child: Row(mainAxisSize: MainAxisSize.min, children: [
                                  Icon(routineIcon(byId[id]!.key, byId[id]!.name), size: 12, color: AppColors.primary),
                                  const SizedBox(width: 4),
                                  Text(byId[id]!.name,
                                      style: AppTypography.caption.copyWith(color: p.text, fontWeight: FontWeight.w600, fontSize: 12)),
                                ]),
                              ),
                        ]),
                ),
                Icon(LucideIcons.pencil, size: 14, color: p.textMuted),
              ]),
            ),
          ),
      ]),
    );
  }

  Future<void> _editDay(BuildContext context, WidgetRef ref, int day, List<Routine> routines, Map<int, List<String>> schedule) async {
    final picked = await showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _DayPicker(day: day, routines: routines, initial: schedule[day]!, onAddDays: onAddDays),
    );
    if (picked == null) return;
    await saveWeekSchedule(ref, {...schedule, day: picked});
  }

  Future<void> _suggest(BuildContext context, WidgetRef ref, List<Routine> routines) async {
    final days = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        final p = ctx.palette;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('How many days a week?', style: AppTypography.headingSmall.copyWith(color: p.text, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text('REPSI plans a balanced split. You can change any day after.',
                  style: AppTypography.caption.copyWith(color: p.textSecondary)),
              const SizedBox(height: 12),
              for (final (n, label) in const [
                (2, 'Full body twice'),
                (3, 'Push · Pull · Legs'),
                (4, 'Chest + arms · Back · Legs + abs · Shoulders'),
                (5, 'One muscle group a day'),
                (6, 'Push · Pull · Legs, twice'),
              ])
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor: p.primarySoft,
                    child: Text('$n', style: TextStyle(color: context.palette.primaryDark, fontWeight: FontWeight.w800)),
                  ),
                  title: Text('$n days', style: TextStyle(color: p.text, fontWeight: FontWeight.w700)),
                  subtitle: Text(label, style: TextStyle(color: p.textSecondary)),
                  onTap: () => Navigator.pop(ctx, n),
                ),
            ]),
          ),
        );
      },
    );
    if (days == null) return;
    HapticFeedback.mediumImpact();
    final repo = ref.read(personalRepositoryProvider);
    // Reuse the person's own days (by key or name); create any missing ones from the library.
    final byKey = <String, String>{};
    for (final r in routines) {
      final k = (r.key ?? '').replaceFirst('routine-', '');
      if (k.isNotEmpty) byKey[k] = r.id;
      for (final s in suggestedRoutines) {
        if (s.name.toLowerCase() == r.name.toLowerCase()) byKey.putIfAbsent(s.key, () => r.id);
      }
    }
    try {
      final schedule = {for (var d = 1; d <= 7; d++) d: <String>[]};
      for (final (day, keys) in _splits[days]!) {
        for (final k in keys) {
          var id = byKey[k];
          if (id == null) {
            final s = suggestedRoutines.firstWhere((r) => r.key == k);
            final created = await repo.createPlan(newRoutinePayload('routine-${s.key}', s.name, s.exercises, level: s.blurb));
            id = created['id'].toString();
            byKey[k] = id;
          }
          schedule[day]!.add(id);
        }
      }
      await saveWeekSchedule(ref, schedule);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Your $days-day week is planned. Tap any day to change it.')));
      }
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not plan: $e')));
    }
  }
}

class _DayPicker extends StatefulWidget {
  const _DayPicker({required this.day, required this.routines, required this.initial, required this.onAddDays});
  final int day;
  final List<Routine> routines;
  final List<String> initial;
  final VoidCallback onAddDays;

  @override
  State<_DayPicker> createState() => _DayPickerState();
}

class _DayPickerState extends State<_DayPicker> {
  late final List<String> _picked = [...widget.initial];

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(weekdayNames[widget.day - 1], style: AppTypography.headingSmall.copyWith(color: p.text, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text('Pick one or more. Combine them as you like, e.g. Chest Day + Arm Day.',
              style: AppTypography.caption.copyWith(color: p.textSecondary)),
          const SizedBox(height: 12),
          if (widget.routines.isEmpty)
            Text('You have no workout days yet. Add some first.', style: TextStyle(color: p.textSecondary))
          else
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final r in widget.routines)
                FilterChip(
                  avatar: Icon(routineIcon(r.key, r.name), size: 15, color: _picked.contains(r.id) ? AppColors.primary : p.textSecondary),
                  label: Text(r.name),
                  selected: _picked.contains(r.id),
                  showCheckmark: false,
                  selectedColor: p.primarySoft,
                  side: BorderSide(color: _picked.contains(r.id) ? AppColors.primary : p.border),
                  onSelected: (on) => setState(() => on ? _picked.add(r.id) : _picked.remove(r.id)),
                ),
            ]),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () {
                Navigator.pop(context);
                widget.onAddDays();
              },
              icon: const Icon(LucideIcons.plus, size: 16),
              label: const Text('Add or create a workout day'),
            ),
          ),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.pop(context, <String>[]),
                child: const Text('Rest day'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                onPressed: () => Navigator.pop(context, _picked),
                child: const Text('Save'),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}
