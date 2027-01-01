import 'exercise_guides.g.dart';

/// Extra guides for training at home. Photos: free-exercise-db (public domain), like the generated ones.
const Map<String, ExerciseGuide> homeGuides = {
  'Bodyweight Squat': ExerciseGuide('Bodyweight_Squat', 'beginner', ['quadriceps', 'glutes'], [
    'Stand with your feet shoulder-width apart, toes slightly out.',
    'Sit back and down as if onto a chair, keeping your heels on the floor and your chest up.',
    'Go as low as is comfortable, then push through your heels to stand up.',
  ]),
  'Bodyweight Lunge': ExerciseGuide('Bodyweight_Walking_Lunge', 'beginner', ['quadriceps', 'glutes'], [
    'Stand tall, then take a long step forward.',
    'Lower your back knee towards the floor. Keep your front knee over your foot.',
    'Push off the front foot to stand up and change legs. Short of space? Step back to where you started.',
  ]),
  'Floor Glute Bridge': ExerciseGuide('Butt_Lift_Bridge', 'beginner', ['glutes'], [
    'Lie on your back with your knees bent and feet flat on the floor.',
    'Squeeze your glutes and lift your hips until your body is straight from knees to shoulders.',
    'Hold for a second, then lower slowly.',
  ]),
  'Split Squat': ExerciseGuide('Split_Squats', 'beginner', ['quadriceps', 'glutes'], [
    'Take a long step forward and stay there, one foot in front and one behind.',
    'Bend both knees and lower straight down, then push back up.',
    'Do all the reps on one leg, then change. The number is for each leg.',
  ]),
  'Donkey Kick': ExerciseGuide('Glute_Kickback', 'beginner', ['glutes'], [
    'Start on your hands and knees.',
    'Keep the knee bent and lift one leg until the thigh is level with your back.',
    'Lower slowly. The number is for each leg.',
  ]),
  'Incline Push-ups': ExerciseGuide('Incline_Push-Up', 'beginner', ['chest', 'triceps'], [
    'Put your hands on a steady table, sofa edge or wall, a little wider than your shoulders.',
    'Walk your feet back until your body is straight from head to heels.',
    'Bend your elbows to bring your chest to the edge, then push back. Higher is easier.',
  ]),
  'Close-hand Push-ups': ExerciseGuide('Push-Ups_-_Close_Triceps_Position', 'intermediate', ['triceps', 'chest'], [
    'Start in a push-up position with your hands under your chest, close together.',
    'Lower your chest with your elbows close to your body, then push up.',
    'Too hard? Put your knees on the floor.',
  ]),
  'Chair Dips': ExerciseGuide('Bench_Dips', 'beginner', ['triceps'], [
    'Use a steady chair against a wall. Sit on the edge, hands next to your hips.',
    'Slide forward off the chair with your feet on the floor.',
    'Bend your elbows to lower your hips, then press back up. Stop if your shoulders hurt.',
  ]),
  'Superman': ExerciseGuide('Superman', 'beginner', ['lower back'], [
    'Lie face down with your arms stretched out in front of you.',
    'Lift your arms, chest and legs a little off the floor together.',
    'Hold for two seconds and lower slowly.',
  ]),
  'Reverse Crunch': ExerciseGuide('Reverse_Crunch', 'beginner', ['abdominals'], [
    'Lie on your back with your knees bent over your hips and your arms by your sides.',
    'Curl your hips off the floor, bringing your knees towards your chest.',
    'Lower slowly without letting your back arch.',
  ]),
};
