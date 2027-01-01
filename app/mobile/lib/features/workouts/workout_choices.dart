import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../shared/widgets/dash_widgets.dart';
import '../../shared/widgets/repsi_button.dart';
import '../personal/providers/personal_provider.dart';
import '../personal/views/activity_logger_view.dart';
import 'start_workout.dart';
import 'views/pick_workout_view.dart';

/// The top of the Workouts tab: the three things people come here to do.
class WorkoutChoices extends ConsumerWidget {
  const WorkoutChoices({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final planned = plannedToday(ref.watch(personalFitnessProvider), DateTime.now());
    void open(Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      RepsiButton(
        text: planned.length == 1 ? 'Start ${planned.single.name}' : 'Start workout',
        isFullWidth: true,
        size: RepsiButtonSize.large,
        leadingIcon: const Icon(LucideIcons.play, size: 20),
        onPressed: () => startWorkout(context, ref),
      ),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: DashChoiceTile(icon: LucideIcons.house, label: 'Home workouts', onTap: () => open(const PickWorkoutView(home: true)))),
        const SizedBox(width: 10),
        Expanded(child: DashChoiceTile(icon: LucideIcons.calendarPlus, label: 'Add a past workout', onTap: () => open(const ActivityLoggerView()))),
      ]),
    ]);
  }
}
