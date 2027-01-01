import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../shared/widgets/dash_widgets.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../coaching/views/workout_runner_view.dart';
import '../../personal/providers/personal_provider.dart';
import '../../personal/views/activity_logger_view.dart';
import '../exercise_demo.dart';
import '../home_workouts.dart';
import '../routine_library.dart';
import '../routines_data.dart';
import '../start_workout.dart';

/// Choose a workout to do now: without equipment at home, or the person's own and ready-made gym days.
class PickWorkoutView extends ConsumerWidget {
  const PickWorkoutView({super.key, required this.home});
  final bool home;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final state = ref.watch(personalFitnessProvider);
    final mine = [
      for (final plan in state.plans)
        if (Routine.isRoutine(plan)) Routine.fromPlan(plan)
    ].where((r) => r.exercises.isNotEmpty).toList();
    final level = WorkoutLevel.values.asNameMap()[state.profile?['experience']] ?? WorkoutLevel.beginner;

    Widget card(IconData icon, String name, String detail, WorkoutPreview preview) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: DashCard(
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => preview)),
            child: Row(children: [
              DashIconBox(icon: icon),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(name, style: AppTypography.labelLarge.copyWith(color: p.text, fontSize: 17, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(detail, style: AppTypography.bodySmall.copyWith(color: p.textSecondary)),
                ]),
              ),
              Icon(LucideIcons.chevronRight, size: 18, color: p.textMuted),
            ]),
          ),
        );

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        backgroundColor: p.background,
        title: Text(home ? 'Home workouts' : 'Gym workouts', style: AppTypography.heading.copyWith(color: p.text, fontSize: 22)),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 28), children: [
              if (home) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Text('No gym, no equipment. Pick one and press start.', style: AppTypography.body.copyWith(color: p.textSecondary)),
                ),
                for (final w in homeWorkouts)
                  card(w.icon, w.name, ['${w.minutes} min', w.blurb, if (w.needs != null) w.needs!].join(' · '),
                      WorkoutPreview(name: w.name, minutes: w.minutes, restSeconds: w.restSeconds, note: w.needs, exercises: _own(w.exercises))),
              ] else ...[
                if (mine.isNotEmpty) ...[
                  const DashSectionHeader('My workouts'),
                  const SizedBox(height: 10),
                  for (final r in mine)
                    card(routineIcon(r.key, r.name), r.name, '${r.exercises.length} ${r.exercises.length == 1 ? 'exercise' : 'exercises'}',
                        WorkoutPreview(name: r.name, planId: r.id, exercises: r.exercises)),
                  const SizedBox(height: 10),
                ],
                DashSectionHeader(mine.isEmpty ? 'Ready to go' : 'Ready-made'),
                const SizedBox(height: 10),
                for (final s in suggestedRoutines.where((s) => !mine.any((r) => r.name.toLowerCase() == s.name.toLowerCase())))
                  card(s.icon, s.name, '${estimatedMinutes(exercisesFor(s, level))} min · ${s.blurb}',
                      WorkoutPreview(name: s.name, minutes: estimatedMinutes(exercisesFor(s, level)), exercises: _own(exercisesFor(s, level)))),
                OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ActivityLoggerView())),
                  icon: const Icon(LucideIcons.pencil, size: 18),
                  label: const Text('Choose my own exercises'),
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50), shape: AppSpacing.buttonShape),
                ),
              ],
            ]),
          ),
        ),
      ),
    );
  }

  static List<RoutineExercise> _own(List<LibraryExercise> list) =>
      [for (final e in list) RoutineExercise(name: e.name, sets: e.sets, reps: e.reps)];
}

/// What is in a workout, with a demo for each exercise, and one button to start it.
class WorkoutPreview extends StatelessWidget {
  const WorkoutPreview({super.key, required this.name, required this.exercises, this.minutes, this.restSeconds = 60, this.note, this.planId});
  final String name;
  final List<RoutineExercise> exercises;
  final int? minutes;
  final int restSeconds;
  final String? note;
  final String? planId;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        backgroundColor: p.background,
        title: Text(name, style: AppTypography.heading.copyWith(color: p.text, fontSize: 22)),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 20), children: [
            Text(
              [if (minutes != null) 'About $minutes min', '${exercises.length} exercises', '$restSeconds s rest'].join(' · '),
              style: AppTypography.body.copyWith(color: p.textSecondary),
            ),
            if (note != null)
              Padding(padding: const EdgeInsets.only(top: 4), child: Text(note!, style: AppTypography.body.copyWith(color: p.text))),
            const SizedBox(height: 14),
            for (final e in exercises)
              InkWell(
                onTap: () => showExerciseGuide(context, e.name),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(children: [
                    ExerciseDemo(name: e.name, size: 64),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(e.name, style: AppTypography.labelLarge.copyWith(color: p.text, fontSize: 16)),
                        Text('${e.sets} × ${e.reps}${timedSeconds(e.reps) == null ? ' reps' : ''}', style: AppTypography.bodySmall.copyWith(color: p.textSecondary)),
                      ]),
                    ),
                    Icon(LucideIcons.circleHelp, size: 18, color: p.textMuted, semanticLabel: 'How to do it'),
                  ]),
                ),
              ),
          ]),
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: RepsiButton(
          text: 'Start',
          isFullWidth: true,
          leadingIcon: const Icon(LucideIcons.play, size: 20, color: AppColors.onPrimary),
          onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute(
            fullscreenDialog: true,
            builder: (_) => WorkoutRunnerView(
                day: dayFromExercises(name, exercises, restSeconds: restSeconds, minutes: minutes ?? 45), planId: planId),
          )),
        ),
      ),
    );
  }
}
