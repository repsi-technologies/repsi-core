import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'routine_library.dart';

/// Ready-made workouts that need no gym. Anything more than floor space is named in [needs].
class HomeWorkout extends SuggestedRoutine {
  const HomeWorkout(super.key, super.name, super.icon, super.blurb, super.exercises,
      {required this.minutes, this.restSeconds = 40, this.needs});
  final int minutes;
  final int restSeconds;
  final String? needs;
}

const homeWorkouts = <HomeWorkout>[
  HomeWorkout('home-quick', 'Quick 10 minutes', LucideIcons.timer, 'Short on time? Move everything once', [
    LibraryExercise('Jumping Jacks', sets: 2, reps: '30s'),
    LibraryExercise('Bodyweight Squat', sets: 2, reps: '12'),
    LibraryExercise('Push-ups', sets: 2, reps: '8'),
    LibraryExercise('Mountain Climbers', sets: 2, reps: '20s'),
    LibraryExercise('Plank', sets: 2, reps: '30s'),
  ], minutes: 10, restSeconds: 20),
  HomeWorkout('home-full', 'Home full body', LucideIcons.personStanding, 'Legs, chest, back and core', [
    LibraryExercise('Jumping Jacks', sets: 2, reps: '30s'),
    LibraryExercise('Bodyweight Squat', sets: 3, reps: '12'),
    LibraryExercise('Push-ups', sets: 3, reps: '10'),
    LibraryExercise('Floor Glute Bridge', sets: 3, reps: '12'),
    LibraryExercise('Superman', sets: 2, reps: '10'),
    LibraryExercise('Plank', sets: 2, reps: '30s'),
  ], minutes: 20),
  HomeWorkout('home-legs', 'Home legs', LucideIcons.footprints, 'Thighs, glutes and hamstrings', [
    LibraryExercise('Bodyweight Squat', sets: 3, reps: '15'),
    LibraryExercise('Bodyweight Lunge', sets: 3, reps: '12'),
    LibraryExercise('Floor Glute Bridge', sets: 3, reps: '15'),
    LibraryExercise('Split Squat', sets: 2, reps: '10'),
    LibraryExercise('Donkey Kick', sets: 2, reps: '12'),
  ], minutes: 20),
  HomeWorkout('home-upper', 'Home upper body', LucideIcons.bicepsFlexed, 'Chest, shoulders, arms and back', [
    LibraryExercise('Incline Push-ups', sets: 3, reps: '10'),
    LibraryExercise('Push-ups', sets: 3, reps: '8'),
    LibraryExercise('Chair Dips', sets: 3, reps: '10'),
    LibraryExercise('Superman', sets: 3, reps: '10'),
    LibraryExercise('Close-hand Push-ups', sets: 2, reps: '6'),
  ], minutes: 20, needs: 'Needs a steady chair'),
  HomeWorkout('home-abs', 'Home abs', LucideIcons.grid3x3, 'Core strength on the floor', [
    LibraryExercise('Crunches', sets: 3, reps: '15'),
    LibraryExercise('Reverse Crunch', sets: 3, reps: '12'),
    LibraryExercise('Dead Bug', sets: 2, reps: '10'),
    LibraryExercise('Bicycle Crunch', sets: 2, reps: '16'),
    LibraryExercise('Plank', sets: 2, reps: '30s'),
  ], minutes: 15),
];

/// Done with your own body: the live workout asks for reps only, never a weight.
final _noWeight = {
  for (final w in homeWorkouts)
    for (final e in w.exercises) e.name.toLowerCase(),
  'pull-ups', 'chin-ups', 'glute bridge', 'walking lunges', 'hanging leg raise', 'lying leg raise', 'russian twist',
  'side plank', 'burpees', 'box jumps', 'skipping rope', 'ab wheel rollout', 'treadmill run', 'cycling',
  'rowing machine', 'stair climber', 'elliptical', 'battle ropes', 'tricep dips', 'chest dips',
};

bool usesNoWeight(String exercise) => _noWeight.contains(exercise.trim().toLowerCase());
