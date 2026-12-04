import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Workout "days" people actually say: "Leg day", "Chest day"… Each one is a list of exercises
/// the person owns and edits. These are only the starting suggestions.

class LibraryExercise {
  final String name;
  final int sets;
  final String reps;
  const LibraryExercise(this.name, {this.sets = 3, this.reps = '10'});
}

class SuggestedRoutine {
  final String key;
  final String name;
  final IconData icon;
  final String blurb;
  final List<LibraryExercise> exercises;
  const SuggestedRoutine(this.key, this.name, this.icon, this.blurb, this.exercises);
}

/// Exercise library by muscle group: what "Add exercise" offers. People can type their own too.
const Map<String, List<String>> exerciseLibrary = {
  'Legs': [
    'Barbell Squat', 'Leg Press', 'Romanian Deadlift', 'Walking Lunges', 'Bulgarian Split Squat',
    'Leg Extension', 'Lying Leg Curl', 'Seated Leg Curl', 'Hack Squat', 'Goblet Squat',
    'Standing Calf Raise', 'Seated Calf Raise', 'Hip Thrust', 'Glute Bridge', 'Step-ups', 'Sumo Squat',
  ],
  'Chest': [
    'Flat Bench Press', 'Incline Bench Press', 'Decline Bench Press', 'Dumbbell Bench Press',
    'Incline Dumbbell Press', 'Dumbbell Fly', 'Cable Crossover', 'Pec Deck', 'Push-ups', 'Chest Dips',
    'Machine Chest Press',
  ],
  'Back': [
    'Deadlift', 'Pull-ups', 'Lat Pulldown', 'Barbell Row', 'Dumbbell Row', 'Seated Cable Row',
    'T-Bar Row', 'Straight-arm Pulldown', 'Face Pull', 'Hyperextension', 'Chin-ups',
  ],
  'Shoulders': [
    'Overhead Press', 'Dumbbell Shoulder Press', 'Arnold Press', 'Lateral Raise', 'Front Raise',
    'Rear Delt Fly', 'Upright Row', 'Barbell Shrug', 'Dumbbell Shrug', 'Cable Lateral Raise',
  ],
  'Arms': [
    'Barbell Curl', 'Dumbbell Curl', 'Hammer Curl', 'Preacher Curl', 'Cable Curl', 'Concentration Curl',
    'Tricep Pushdown', 'Overhead Tricep Extension', 'Skull Crushers', 'Close-grip Bench Press',
    'Tricep Dips', 'Wrist Curl',
  ],
  'Abs & Core': [
    'Plank', 'Crunches', 'Hanging Leg Raise', 'Lying Leg Raise', 'Russian Twist', 'Cable Crunch',
    'Bicycle Crunch', 'Mountain Climbers', 'Ab Wheel Rollout', 'Side Plank', 'Dead Bug',
  ],
  'Cardio & Conditioning': [
    'Treadmill Run', 'Cycling', 'Rowing Machine', 'Skipping Rope', 'Burpees', 'Jumping Jacks',
    'Stair Climber', 'Elliptical', 'Battle Ropes', 'Kettlebell Swing', 'Box Jumps',
  ],
};

const suggestedRoutines = <SuggestedRoutine>[
  SuggestedRoutine('legs', 'Leg Day', LucideIcons.footprints, 'Quads, hamstrings, glutes, calves', [
    LibraryExercise('Barbell Squat', sets: 4, reps: '8'),
    LibraryExercise('Leg Press', sets: 3, reps: '12'),
    LibraryExercise('Romanian Deadlift', sets: 3, reps: '10'),
    LibraryExercise('Leg Extension', sets: 3, reps: '12'),
    LibraryExercise('Lying Leg Curl', sets: 3, reps: '12'),
    LibraryExercise('Standing Calf Raise', sets: 4, reps: '15'),
  ]),
  SuggestedRoutine('chest', 'Chest Day', LucideIcons.shield, 'Chest with a little triceps', [
    LibraryExercise('Flat Bench Press', sets: 4, reps: '8'),
    LibraryExercise('Incline Dumbbell Press', sets: 3, reps: '10'),
    LibraryExercise('Cable Crossover', sets: 3, reps: '12'),
    LibraryExercise('Chest Dips', sets: 3, reps: '10'),
    LibraryExercise('Push-ups', sets: 2, reps: '15'),
  ]),
  SuggestedRoutine('back', 'Back Day', LucideIcons.arrowDownToLine, 'Lats, upper back, a little biceps', [
    LibraryExercise('Deadlift', sets: 3, reps: '5'),
    LibraryExercise('Lat Pulldown', sets: 4, reps: '10'),
    LibraryExercise('Barbell Row', sets: 3, reps: '8'),
    LibraryExercise('Seated Cable Row', sets: 3, reps: '12'),
    LibraryExercise('Face Pull', sets: 3, reps: '15'),
  ]),
  SuggestedRoutine('shoulders', 'Shoulder Day', LucideIcons.mountain, 'Front, side and rear delts', [
    LibraryExercise('Overhead Press', sets: 4, reps: '8'),
    LibraryExercise('Lateral Raise', sets: 4, reps: '12'),
    LibraryExercise('Arnold Press', sets: 3, reps: '10'),
    LibraryExercise('Rear Delt Fly', sets: 3, reps: '15'),
    LibraryExercise('Dumbbell Shrug', sets: 3, reps: '12'),
  ]),
  SuggestedRoutine('arms', 'Arm Day', LucideIcons.bicepsFlexed, 'Biceps and triceps', [
    LibraryExercise('Barbell Curl', sets: 3, reps: '10'),
    LibraryExercise('Hammer Curl', sets: 3, reps: '12'),
    LibraryExercise('Preacher Curl', sets: 3, reps: '10'),
    LibraryExercise('Tricep Pushdown', sets: 3, reps: '12'),
    LibraryExercise('Overhead Tricep Extension', sets: 3, reps: '12'),
    LibraryExercise('Skull Crushers', sets: 3, reps: '10'),
  ]),
  SuggestedRoutine('abs', 'Abs Day', LucideIcons.grid3x3, 'Core strength and stability', [
    LibraryExercise('Plank', sets: 3, reps: '45s'),
    LibraryExercise('Hanging Leg Raise', sets: 3, reps: '12'),
    LibraryExercise('Cable Crunch', sets: 3, reps: '15'),
    LibraryExercise('Russian Twist', sets: 3, reps: '20'),
    LibraryExercise('Mountain Climbers', sets: 3, reps: '30s'),
  ]),
  SuggestedRoutine('push', 'Push Day', LucideIcons.arrowUpFromLine, 'Chest, shoulders, triceps', [
    LibraryExercise('Flat Bench Press', sets: 4, reps: '8'),
    LibraryExercise('Overhead Press', sets: 3, reps: '8'),
    LibraryExercise('Incline Dumbbell Press', sets: 3, reps: '10'),
    LibraryExercise('Lateral Raise', sets: 3, reps: '12'),
    LibraryExercise('Tricep Pushdown', sets: 3, reps: '12'),
  ]),
  SuggestedRoutine('pull', 'Pull Day', LucideIcons.arrowDownFromLine, 'Back, rear delts, biceps', [
    LibraryExercise('Pull-ups', sets: 4, reps: '8'),
    LibraryExercise('Barbell Row', sets: 3, reps: '8'),
    LibraryExercise('Lat Pulldown', sets: 3, reps: '10'),
    LibraryExercise('Face Pull', sets: 3, reps: '15'),
    LibraryExercise('Barbell Curl', sets: 3, reps: '10'),
  ]),
  SuggestedRoutine('full', 'Full Body', LucideIcons.personStanding, 'Everything in one session', [
    LibraryExercise('Barbell Squat', sets: 3, reps: '8'),
    LibraryExercise('Flat Bench Press', sets: 3, reps: '8'),
    LibraryExercise('Barbell Row', sets: 3, reps: '8'),
    LibraryExercise('Overhead Press', sets: 3, reps: '10'),
    LibraryExercise('Plank', sets: 3, reps: '45s'),
  ]),
  SuggestedRoutine('cardio', 'Cardio Day', LucideIcons.heartPulse, 'Conditioning and stamina', [
    LibraryExercise('Treadmill Run', sets: 1, reps: '20 min'),
    LibraryExercise('Cycling', sets: 1, reps: '15 min'),
    LibraryExercise('Skipping Rope', sets: 3, reps: '2 min'),
    LibraryExercise('Burpees', sets: 3, reps: '12'),
  ]),
];

/// Icon for a routine by its key (`routine-legs`) or name, for custom days too.
IconData routineIcon(String? key, String name) {
  final k = (key ?? '').replaceFirst('routine-', '');
  for (final r in suggestedRoutines) {
    if (r.key == k) return r.icon;
  }
  final n = name.toLowerCase();
  if (n.contains('leg')) return LucideIcons.footprints;
  if (n.contains('chest')) return LucideIcons.shield;
  if (n.contains('back')) return LucideIcons.arrowDownToLine;
  if (n.contains('shoulder')) return LucideIcons.mountain;
  if (n.contains('arm') || n.contains('bicep')) return LucideIcons.bicepsFlexed;
  if (n.contains('abs') || n.contains('core')) return LucideIcons.grid3x3;
  if (n.contains('cardio') || n.contains('run')) return LucideIcons.heartPulse;
  return LucideIcons.dumbbell;
}

/// How hard the suggested days are. Intermediate is the base list above; the others adapt it.
enum WorkoutLevel { beginner, intermediate, advanced }

extension WorkoutLevelText on WorkoutLevel {
  String get label => switch (this) {
        WorkoutLevel.beginner => 'Beginner',
        WorkoutLevel.intermediate => 'Intermediate',
        WorkoutLevel.advanced => 'Advanced',
      };

  String get blurb => switch (this) {
        WorkoutLevel.beginner => 'New or returning: machines and dumbbells, 3 sets of 12, about 35 min.',
        WorkoutLevel.intermediate => '6+ months of training: free weights, 3–4 sets of 8–12, about 50 min.',
        WorkoutLevel.advanced => 'Years of training: heavier compounds, more volume, about 65 min.',
      };
}

/// Easier versions beginners can learn safely; the harder lift comes back once they're ready.
const _beginnerSwaps = <String, String>{
  'Barbell Squat': 'Goblet Squat',
  'Deadlift': 'Hyperextension',
  'Romanian Deadlift': 'Glute Bridge',
  'Flat Bench Press': 'Machine Chest Press',
  'Incline Dumbbell Press': 'Dumbbell Bench Press',
  'Chest Dips': 'Push-ups',
  'Pull-ups': 'Lat Pulldown',
  'Barbell Row': 'Seated Cable Row',
  'Overhead Press': 'Dumbbell Shoulder Press',
  'Arnold Press': 'Dumbbell Shoulder Press',
  'Skull Crushers': 'Overhead Tricep Extension',
  'Hanging Leg Raise': 'Lying Leg Raise',
  'Russian Twist': 'Dead Bug',
  'Burpees': 'Jumping Jacks',
  'Preacher Curl': 'Dumbbell Curl',
};

/// One extra movement per day for advanced lifters.
const _advancedExtras = <String, LibraryExercise>{
  'legs': LibraryExercise('Bulgarian Split Squat', sets: 3, reps: '10'),
  'chest': LibraryExercise('Dumbbell Fly', sets: 3, reps: '12'),
  'back': LibraryExercise('Pull-ups', sets: 4, reps: '8'),
  'shoulders': LibraryExercise('Upright Row', sets: 3, reps: '10'),
  'arms': LibraryExercise('Close-grip Bench Press', sets: 3, reps: '8'),
  'abs': LibraryExercise('Ab Wheel Rollout', sets: 3, reps: '10'),
  'push': LibraryExercise('Chest Dips', sets: 3, reps: '10'),
  'pull': LibraryExercise('Hammer Curl', sets: 3, reps: '12'),
  'full': LibraryExercise('Romanian Deadlift', sets: 3, reps: '8'),
  'cardio': LibraryExercise('Battle Ropes', sets: 4, reps: '30s'),
};

/// The suggested exercises for [r] at [level].
List<LibraryExercise> exercisesFor(SuggestedRoutine r, WorkoutLevel level) {
  switch (level) {
    case WorkoutLevel.intermediate:
      return r.exercises;
    case WorkoutLevel.beginner:
      final seen = <String>{};
      final out = <LibraryExercise>[];
      for (final e in r.exercises) {
        final name = _beginnerSwaps[e.name] ?? e.name;
        if (!seen.add(name)) continue;
        final n = int.tryParse(e.reps);
        final reps = n == null ? (e.reps == '45s' ? '30s' : e.reps) : (n < 12 ? '12' : e.reps);
        out.add(LibraryExercise(name, sets: e.sets > 3 ? 3 : e.sets, reps: reps));
        if (out.length == 4) break;
      }
      return out;
    case WorkoutLevel.advanced:
      final out = <LibraryExercise>[
        for (final (i, e) in r.exercises.indexed)
          if (i < 2 && int.tryParse(e.reps) != null)
            LibraryExercise(e.name, sets: e.sets >= 5 ? 5 : e.sets + 1, reps: '${(int.parse(e.reps) - 2).clamp(5, 20)}')
          else
            e,
      ];
      final extra = _advancedExtras[r.key];
      if (extra != null && !out.any((e) => e.name == extra.name)) out.add(extra);
      return out;
  }
}

/// Rough session length: about 2.5 minutes per set including rest, or the stated minutes.
int estimatedMinutes(List<LibraryExercise> exercises) {
  var total = 0.0;
  for (final e in exercises) {
    final mins = RegExp(r'^(\d+) min$').firstMatch(e.reps);
    total += mins != null ? int.parse(mins.group(1)!) * e.sets : e.sets * 2.5;
  }
  return (total / 5).round() * 5;
}
