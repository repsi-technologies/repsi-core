import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/workouts/exercise_search.dart';

void main() {
  const names = ['Flat Bench Press', 'Incline Dumbbell Press', 'Barbell Curl', 'Lat Pulldown', 'Push-ups', 'Romanian Deadlift', 'Leg Press'];

  test('plain and prefix matches come first', () {
    expect(searchExercises('bench', names).first, 'Flat Bench Press');
    expect(searchExercises('leg', names).first, 'Leg Press');
  });

  test('typos still find the exercise', () {
    expect(searchExercises('bech pres', names), contains('Flat Bench Press'));
    expect(searchExercises('lat puldown', names).first, 'Lat Pulldown');
    expect(searchExercises('barbel crul', names).first, 'Barbell Curl');
  });

  test('gym shorthand', () {
    expect(searchExercises('db press', names).first, 'Incline Dumbbell Press');
    expect(searchExercises('rdl', names).first, 'Romanian Deadlift');
    expect(searchExercises('pushups', names).first, 'Push-ups');
  });

  test('did you mean only when there is no plain match', () {
    expect(didYouMean('barbel curll', names), 'Barbell Curl');
    expect(didYouMean('bench', names), isNull);
    expect(didYouMean('zzzzzz', names), isNull);
  });
}
