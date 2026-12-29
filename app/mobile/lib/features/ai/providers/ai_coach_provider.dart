import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api/api_client.dart';
import '../../../core/api/api_endpoints.dart';
import '../../../core/api/api_error.dart';
import '../../../core/providers/api_provider.dart';
import '../models/workout_plan_model.dart';
import '../../../l10n/l10n.dart';

class AiCoachState {
  final bool isLoading;
  final bool isPersonalizingAi;
  final AiWorkoutSuggestion? suggestion;
  final String? error;
  final Map<String, dynamic> answers;

  // Diet additions
  final bool isDietLoading;
  final AiDietResult diet;
  final Map<String, dynamic> dietAnswers;

  // Interactive Coach Q&A + Quotas
  final bool isAskingCoach;
  final Map<String, dynamic>? coachResponse;
  final Map<String, dynamic>? quotaStatus;

  const AiCoachState({
    this.isLoading = false,
    this.isPersonalizingAi = false,
    this.suggestion,
    this.error,
    this.answers = const {
      'goal': 'hypertrophy',
      'experience': 'intermediate',
      'days_per_week': 4,
      'equipment': 'full_gym',
      'muscle_focus': 'chest',
      'duration_minutes': 45,
      'limitations': <String>[],
      'health_flags': <String>[],
    },
    this.isDietLoading = false,
    this.diet = const AiDietResult(),
    this.dietAnswers = const {
      'goal': 'muscle_gain',
      'diet_type': 'non_vegetarian',
      'meals_per_day': 4,
      'weight_kg': 70,
    },
    this.isAskingCoach = false,
    this.coachResponse,
    this.quotaStatus,
  });

  AiCoachState copyWith({
    bool? isLoading,
    bool? isPersonalizingAi,
    AiWorkoutSuggestion? suggestion,
    String? error,
    Map<String, dynamic>? answers,
    bool? isDietLoading,
    AiDietResult? diet,
    Map<String, dynamic>? dietAnswers,
    bool? isAskingCoach,
    Map<String, dynamic>? coachResponse,
    Map<String, dynamic>? quotaStatus,
  }) {
    return AiCoachState(
      isLoading: isLoading ?? this.isLoading,
      isPersonalizingAi: isPersonalizingAi ?? this.isPersonalizingAi,
      suggestion: suggestion ?? this.suggestion,
      error: error,
      answers: answers ?? this.answers,
      isDietLoading: isDietLoading ?? this.isDietLoading,
      diet: diet ?? this.diet,
      dietAnswers: dietAnswers ?? this.dietAnswers,
      isAskingCoach: isAskingCoach ?? this.isAskingCoach,
      coachResponse: coachResponse ?? this.coachResponse,
      quotaStatus: quotaStatus ?? this.quotaStatus,
    );
  }
}

class AiCoachNotifier extends StateNotifier<AiCoachState> {
  final ApiClient _api;

  AiCoachNotifier(this._api) : super(const AiCoachState());

  void updateAnswer(String key, dynamic value) {
    final updated = Map<String, dynamic>.from(state.answers);
    updated[key] = value;
    state = state.copyWith(answers: updated);
  }

  void updateDietAnswer(String key, dynamic value) {
    final updated = Map<String, dynamic>.from(state.dietAnswers);
    updated[key] = value;
    // A plan made for other answers must not stay on screen (a new vegan would see chicken).
    state = state.copyWith(dietAnswers: updated, diet: const AiDietResult());
  }

  Future<void> generatePlan({bool useAi = false}) async {
    state = state.copyWith(
      isLoading: !useAi,
      isPersonalizingAi: useAi,
      error: null,
    );

    try {
      final response = await _api.post(
        ApiEndpoints.aiWorkoutSuggest,
        data: {
          'answers': state.answers,
          'use_ai': useAi,
        },
      );

      final data = response.data as Map<String, dynamic>;
      final suggestion = AiWorkoutSuggestion.fromJson(data);
      state = state.copyWith(
        isLoading: false,
        isPersonalizingAi: false,
        suggestion: suggestion,
      );
    } catch (e) {
      // Curated offline/local fallback routine tailored to user's selected answers
      final fallback = _generateCuratedFallback(state.answers, useAi: useAi);
      state = state.copyWith(
        isLoading: false,
        isPersonalizingAi: false,
        suggestion: fallback,
      );
    }
  }

  Future<void> generateDietPlan({bool useAi = false}) async {
    final answers = state.dietAnswers;
    state = state.copyWith(isDietLoading: true, diet: state.diet.withError(null));
    AiDietResult result;
    try {
      final response = await _api.post('/ai/diet/suggest', data: {'answers': answers, 'use_ai': useAi});
      final data = Map<String, dynamic>.from(response.data as Map);
      final plan = data['plan'];
      result = AiDietResult(
        plan: plan is Map ? AiDietPlan.fromJson(Map<String, dynamic>.from(plan)) : null,
        safetyMessage: data['safety_message']?.toString(),
        notice: data['notice']?.toString(),
        madeByAi: data['source'] == 'ai',
      );
    } catch (e) {
      result = state.diet.withError(e is ApiError ? e.message : L10n.current.errorGeneric);
    }
    // The answers changed while waiting: this result belongs to the old ones.
    final stale = !identical(answers, state.dietAnswers);
    state = state.copyWith(isDietLoading: false, diet: stale ? const AiDietResult() : result);
  }

  Future<void> loadQuotaStatus() async {
    try {
      final res = await _api.get(ApiEndpoints.aiStatus);
      state = state.copyWith(quotaStatus: Map<String, dynamic>.from(res.data as Map));
    } catch (_) {}
  }

  Future<void> askCoach({
    required String mode,
    String? question,
    String? exerciseName,
    int days = 30,
  }) async {
    state = state.copyWith(isAskingCoach: true, error: null);
    try {
      final res = await _api.post(
        ApiEndpoints.aiCoachAsk,
        data: {
          'mode': mode,
          if (question != null && question.trim().isNotEmpty) 'question': question.trim(),
          if (exerciseName != null && exerciseName.trim().isNotEmpty) 'exercise_name': exerciseName.trim(),
          'days': days,
        },
      );
      state = state.copyWith(
        isAskingCoach: false,
        coachResponse: Map<String, dynamic>.from(res.data as Map),
      );
      await loadQuotaStatus();
    } catch (e) {
      state = state.copyWith(
        isAskingCoach: false,
        coachResponse: {
          'answer': 'AI Coach is currently offline. Stay consistent with progressive overload and balanced recovery.',
          'tips': ['Aim for 7-9 hours of sleep', 'Log sets cleanly to track volume over time'],
          'source': 'fallback',
        },
      );
    }
  }

  AiWorkoutSuggestion _generateCuratedFallback(
    Map<String, dynamic> answers, {
    bool useAi = false,
  }) {
    final goal = answers['goal']?.toString() ?? 'hypertrophy';
    final focus = answers['muscle_focus']?.toString() ?? 'chest';
    final days = (answers['days_per_week'] as num?)?.toInt() ?? 4;

    String title;
    String overview;

    if (focus == 'chest') {
      title = 'Chest Hypertrophy & Sculpt Blast';
      overview =
          'Specialized routine targeting clavicular (upper) and sternal chest fibers with compound presses, superset cable flys, and bodyweight dips.';
    } else if (goal == 'fat_loss') {
      title = L10n.current.aiPlanFatLossTitle;
      overview = L10n.current.aiPlanFatLossBody;
    } else if (goal == 'strength') {
      title = L10n.current.aiPlanStrengthTitle;
      overview = L10n.current.aiPlanStrengthBody;
    } else {
      title = L10n.current.aiPlanUpperLowerTitle;
      overview = L10n.current.aiPlanUpperLowerBody;
    }

    List<AiWorkoutDay> planDays;

    if (focus == 'chest') {
      planDays = [
        const AiWorkoutDay(
          name: 'Day 1: Heavy Chest Power & Density',
          exercises: [
            AiExercise(
              exerciseId: 'ex_1',
              name: 'Barbell Bench Press',
              sets: 4,
              reps: '6-8 reps',
              restSeconds: 120,
              note: 'Drive feet into floor, retract scapula, 3-0-1-0 tempo.',
            ),
            AiExercise(
              exerciseId: 'ex_2',
              name: 'Incline Dumbbell Press',
              sets: 3,
              reps: '8-10 reps',
              restSeconds: 90,
              note: '30-degree incline, full stretch at the bottom.',
            ),
            AiExercise(
              exerciseId: 'ex_3',
              name: 'Cable Chest Fly',
              sets: 3,
              reps: '12-15 reps',
              restSeconds: 30,
              note: '⚡ Superset A: Squeeze inner pecs 1 sec at peak.',
            ),
            AiExercise(
              exerciseId: 'ex_4',
              name: 'Push-Ups (Burnout)',
              sets: 3,
              reps: 'To Failure',
              restSeconds: 90,
              note: '⚡ Superset A: Immediate burnout, maintain tight plank.',
            ),
            AiExercise(
              exerciseId: 'ex_5',
              name: 'Parallel Bar Dips (Chest Lean)',
              sets: 3,
              reps: '10-12 reps',
              restSeconds: 90,
              note: 'Lean torso 30° forward to emphasize lower/outer chest.',
            ),
          ],
        ),
        const AiWorkoutDay(
          name: 'Day 2: Back & Posterior Chain Pull',
          exercises: [
            AiExercise(
              exerciseId: 'ex_6',
              name: 'Conventional Deadlift',
              sets: 4,
              reps: '5 reps',
              restSeconds: 150,
              note: 'Brace core, explode hips through the lockout.',
            ),
            AiExercise(
              exerciseId: 'ex_7',
              name: 'Barbell Bent-Over Row',
              sets: 3,
              reps: '8-10 reps',
              restSeconds: 90,
              note: 'Pull towards lower ribcage, control eccentric.',
            ),
            AiExercise(
              exerciseId: 'ex_8',
              name: 'Wide-Grip Lat Pulldown',
              sets: 3,
              reps: '10-12 reps',
              restSeconds: 60,
              note: 'Depress shoulders before initiating arm pull.',
            ),
            AiExercise(
              exerciseId: 'ex_9',
              name: 'Barbell Bicep Curls',
              sets: 3,
              reps: '10-12 reps',
              restSeconds: 60,
              note: 'Keep elbows locked at sides.',
            ),
          ],
        ),
        if (days >= 3)
          const AiWorkoutDay(
            name: 'Day 3: Legs & Core Power',
            exercises: [
              AiExercise(
                exerciseId: 'ex_10',
                name: 'Barbell Back Squat',
                sets: 4,
                reps: '6-8 reps',
                restSeconds: 120,
                note: 'Break at hips and knees simultaneously, depth below parallel.',
              ),
              AiExercise(
                exerciseId: 'ex_11',
                name: 'Romanian Deadlift (Dumbbell)',
                sets: 3,
                reps: '8-10 reps',
                restSeconds: 90,
                note: 'Hinge back deeply until hamstring stretch is felt.',
              ),
              AiExercise(
                exerciseId: 'ex_12',
                name: 'Leg Press',
                sets: 3,
                reps: '12-15 reps',
                restSeconds: 75,
                note: 'Smooth tempo without locking knees at lockout.',
              ),
              AiExercise(
                exerciseId: 'ex_13',
                name: 'Standing Calf Raises',
                sets: 4,
                reps: '15 reps',
                restSeconds: 45,
                note: '2 second pause at top contraction.',
              ),
            ],
          ),
        if (days >= 4)
          const AiWorkoutDay(
            name: 'Day 4: Upper Body Sculpt & Delts',
            exercises: [
              AiExercise(
                exerciseId: 'ex_14',
                name: 'Overhead Standing Barbell Press',
                sets: 4,
                reps: '6-8 reps',
                restSeconds: 120,
                note: 'Clear head path, lock out directly over spine.',
              ),
              AiExercise(
                exerciseId: 'ex_15',
                name: 'Incline Dumbbell Fly',
                sets: 3,
                reps: '10-12 reps',
                restSeconds: 75,
                note: 'Focus on upper clavicular stretch.',
              ),
              AiExercise(
                exerciseId: 'ex_16',
                name: 'Lateral Dumbbell Raises',
                sets: 4,
                reps: '12-15 reps',
                restSeconds: 60,
                note: 'Pour the pitcher slightly at the apex.',
              ),
              AiExercise(
                exerciseId: 'ex_17',
                name: 'Rope Tricep Pushdowns',
                sets: 3,
                reps: '12-15 reps',
                restSeconds: 60,
                note: 'Flare rope outward at the bottom of movement.',
              ),
            ],
          ),
      ];
    } else {
      planDays = [
        const AiWorkoutDay(
          name: 'Day 1: Upper Body Strength & Hypertrophy',
          exercises: [
            AiExercise(
              exerciseId: 'ex_1',
              name: 'Barbell Bench Press',
              sets: 4,
              reps: '6-8 reps',
              restSeconds: 90,
              note: 'Focus on explosive concentric drive.',
            ),
            AiExercise(
              exerciseId: 'ex_7',
              name: 'Bent-Over Barbell Row',
              sets: 4,
              reps: '8-10 reps',
              restSeconds: 75,
              note: 'Torso angled 45 degrees, pull to hip.',
            ),
            AiExercise(
              exerciseId: 'ex_14',
              name: 'Overhead Press',
              sets: 3,
              reps: '8-10 reps',
              restSeconds: 60,
              note: 'Full overhead extension.',
            ),
          ],
        ),
        const AiWorkoutDay(
          name: 'Day 2: Lower Body Power & Core',
          exercises: [
            AiExercise(
              exerciseId: 'ex_10',
              name: 'Barbell Back Squat',
              sets: 4,
              reps: '6-8 reps',
              restSeconds: 120,
              note: 'Solid core brace, drive out of the hole.',
            ),
            AiExercise(
              exerciseId: 'ex_11',
              name: 'Romanian Deadlift',
              sets: 3,
              reps: '8-10 reps',
              restSeconds: 90,
              note: 'Controlled eccentric lowering.',
            ),
          ],
        ),
      ];
    }

    // Always honour the chosen number of days: repeat the template days (A/B rotation) if needed.
    if (planDays.isNotEmpty && planDays.length != days) {
      final base = planDays;
      planDays = [
        for (var i = 0; i < days; i++)
          AiWorkoutDay(
            name: 'Day ${i + 1}: ${base[i % base.length].name.replaceFirst(RegExp(r'^Day \d+:\s*'), '')}',
            exercises: base[i % base.length].exercises,
          ),
      ];
    }
    return AiWorkoutSuggestion(
      source: useAi ? 'ai' : 'rules',
      plan: AiWorkoutPlan(
        title: title,
        overview: overview,
        days: planDays,
        tips: const [
          'Maintain 1-2 reps in reserve on compound lifts.',
          'Consume 20-30g protein within 90 minutes post session.',
          'Hydrate with minimum 500ml water before training.',
        ],
      ),
      disclaimer: L10n.current.aiDisclaimerShort,
    );
  }
}

final aiCoachProvider =
    StateNotifierProvider<AiCoachNotifier, AiCoachState>((ref) {
  final api = ref.watch(apiClientProvider);
  return AiCoachNotifier(api);
});
