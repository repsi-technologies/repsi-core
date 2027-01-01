import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/theme/app_typography.dart';
import '../../app/theme/repsi_palette.dart';
import '../../shared/widgets/dash_widgets.dart';
import '../auth/providers/auth_provider.dart';
import '../coaching/data/coaching_models.dart';
import '../coaching/views/workout_plan_view.dart';
import '../coaching/views/workout_runner_view.dart';
import '../personal/providers/personal_provider.dart';
import 'home_workouts.dart';
import 'routines_data.dart';
import 'views/pick_workout_view.dart';
import 'views/week_plan.dart' show weekScheduleFrom;

/// "45s" and "2 min" are held for that long; anything else is a number of reps.
int? timedSeconds(String reps) {
  final m = RegExp(r'^\s*(\d+)\s*(s|sec|secs|min|mins)\s*$', caseSensitive: false).firstMatch(reps);
  if (m == null) return null;
  final n = int.parse(m.group(1)!);
  return m.group(2)!.toLowerCase().startsWith('m') ? n * 60 : n;
}

/// A list of exercises as a day the live workout screen can run.
PlannedDay dayFromExercises(String name, List<RoutineExercise> exercises, {int restSeconds = 60, int minutes = 45}) => PlannedDay(
      index: 0,
      focus: '',
      name: name,
      estimatedMinutes: minutes,
      exercises: [
        for (final e in exercises)
          PlannedExercise(
            exerciseId: '',
            name: e.name,
            category: '',
            sets: e.sets.clamp(1, 20),
            reps: timedSeconds(e.reps) == null ? e.reps : null,
            durationSeconds: timedSeconds(e.reps),
            restSeconds: restSeconds,
            primaryMuscles: const [],
            equipment: [if (usesNoWeight(e.name) && e.weightKg == null) 'bodyweight'],
            instructions: const [],
            targetWeightKg: e.weightKg,
          ),
      ],
    );

/// The person's own days planned for this weekday that are not done yet.
List<Routine> plannedToday(PersonalFitnessState s, DateTime now) {
  final routines = [
    for (final plan in s.plans)
      if (Routine.isRoutine(plan)) Routine.fromPlan(plan)
  ];
  final ids = weekScheduleFrom(s.profile, routines)[now.weekday] ?? const <String>[];
  final today = dayKey(now);
  bool done(Routine r) => s.activities.any((a) =>
      a['performed_on']?.toString() == today &&
      (a['plan_id']?.toString() == r.id || a['title']?.toString().toLowerCase() == r.name.toLowerCase()));
  return [
    for (final id in ids) ...routines.where((r) => r.id == id && r.exercises.isNotEmpty && !done(r))
  ];
}

Future<void> runRoutine(BuildContext context, Routine r) => Navigator.of(context).push(MaterialPageRoute(
    fullscreenDialog: true, builder: (_) => WorkoutRunnerView(day: dayFromExercises(r.name, r.exercises), planId: r.id)));

/// What every "Start workout" button does: today's planned day straight away, otherwise one question.
Future<void> startWorkout(BuildContext context, WidgetRef ref) async {
  HapticFeedback.mediumImpact();
  final planned = plannedToday(ref.read(personalFitnessProvider), DateTime.now());
  if (planned.length == 1) return runRoutine(context, planned.single);
  final hasGym = ref.read(authProvider).user?.hasGym ?? false;
  final next = await showModalBottomSheet<Future<void> Function(BuildContext)>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _WhereSheet(planned: planned, hasGym: hasGym),
  );
  if (next != null && context.mounted) await next(context);
}

class _WhereSheet extends StatelessWidget {
  const _WhereSheet({required this.planned, required this.hasGym});
  final List<Routine> planned;
  final bool hasGym;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget choice(IconData icon, String title, String subtitle, Future<void> Function(BuildContext) go) => Padding(
          padding: const EdgeInsets.only(top: 10),
          child: DashCard(
            padding: EdgeInsets.zero,
            child: DashListRow(
              icon: icon,
              title: title,
              subtitle: subtitle,
              onTap: () => Navigator.pop(context, go),
            ),
          ),
        );
    Future<void> open(BuildContext c, Widget page) => Navigator.of(c).push(MaterialPageRoute(builder: (_) => page));
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(planned.isEmpty ? 'Where are you training?' : 'What are you training?',
              style: AppTypography.headingMedium.copyWith(color: p.text)),
          for (final r in planned) choice(LucideIcons.play, r.name, 'Planned for today', (c) => runRoutine(c, r)),
          if (hasGym) choice(LucideIcons.clipboardList, 'My gym plan', 'From your trainer or your goal', (c) => open(c, const WorkoutPlanView())),
          choice(LucideIcons.house, 'At home', 'No equipment needed', (c) => open(c, const PickWorkoutView(home: true))),
          choice(LucideIcons.dumbbell, 'At the gym', 'Your days and ready-made ones', (c) => open(c, const PickWorkoutView(home: false))),
        ]),
      ),
    );
  }
}
