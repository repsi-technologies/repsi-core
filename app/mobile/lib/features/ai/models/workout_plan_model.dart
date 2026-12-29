
import '../../../l10n/l10n.dart';class AiExercise {
  final String exerciseId;
  final String name;
  final int sets;
  final String reps;
  final int? restSeconds;
  final String? note;

  const AiExercise({
    required this.exerciseId,
    required this.name,
    required this.sets,
    required this.reps,
    this.restSeconds,
    this.note,
  });

  factory AiExercise.fromJson(Map<String, dynamic> json) {
    return AiExercise(
      exerciseId: json['exercise_id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Exercise',
      sets: (json['sets'] as num?)?.toInt() ?? 3,
      reps: json['reps']?.toString() ?? '10-12 reps',
      restSeconds: (json['rest_seconds'] as num?)?.toInt(),
      note: json['note']?.toString(),
    );
  }
}

class AiWorkoutDay {
  final String name;
  final List<AiExercise> exercises;

  const AiWorkoutDay({
    required this.name,
    required this.exercises,
  });

  factory AiWorkoutDay.fromJson(Map<String, dynamic> json) {
    final rawExercises = json['exercises'] as List<dynamic>? ?? [];
    return AiWorkoutDay(
      name: json['name']?.toString() ?? L10n.current.aiWorkoutDay,
      exercises: rawExercises
          .whereType<Map<String, dynamic>>()
          .map((e) => AiExercise.fromJson(e))
          .toList(),
    );
  }
}

class AiWorkoutPlan {
  final String title;
  final String overview;
  final List<AiWorkoutDay> days;
  final List<String> tips;

  const AiWorkoutPlan({
    required this.title,
    required this.overview,
    required this.days,
    required this.tips,
  });

  factory AiWorkoutPlan.fromJson(Map<String, dynamic> json) {
    final rawDays = json['days'] as List<dynamic>? ?? [];
    final rawTips = json['tips'] as List<dynamic>? ?? [];
    return AiWorkoutPlan(
      title: json['title']?.toString() ?? L10n.current.aiPersonalPlan,
      overview: json['overview']?.toString() ?? '',
      days: rawDays
          .whereType<Map<String, dynamic>>()
          .map((d) => AiWorkoutDay.fromJson(d))
          .toList(),
      tips: rawTips.map((t) => t.toString()).toList(),
    );
  }
}

class AiWorkoutSuggestion {
  final AiWorkoutPlan? plan;
  final String source; // "ai", "rules", "cached"
  final String? safetyMessage;
  final String? notice;
  final String disclaimer;

  const AiWorkoutSuggestion({
    this.plan,
    required this.source,
    this.safetyMessage,
    this.notice,
    required this.disclaimer,
  });

  factory AiWorkoutSuggestion.fromJson(Map<String, dynamic> json) {
    return AiWorkoutSuggestion(
      plan: json['plan'] != null
          ? AiWorkoutPlan.fromJson(json['plan'] as Map<String, dynamic>)
          : null,
      source: json['source']?.toString() ?? 'rules',
      safetyMessage: json['safety_message']?.toString(),
      notice: json['notice']?.toString(),
      disclaimer: json['disclaimer']?.toString() ??
          L10n.current.aiDisclaimerShort,
    );
  }
}

class AiDietMealItem {
  final String food;
  final String? portion;
  final int? calories;
  final int? protein;
  final int? carbs;
  final int? fat;

  const AiDietMealItem({required this.food, this.portion, this.calories, this.protein, this.carbs, this.fat});

  factory AiDietMealItem.fromJson(Map<String, dynamic> json) => AiDietMealItem(
        food: json['food']?.toString() ?? '',
        portion: json['portion']?.toString(),
        calories: (json['calories'] as num?)?.round(),
        protein: (json['protein'] as num?)?.round(),
        carbs: (json['carbs'] as num?)?.round(),
        fat: (json['fat'] as num?)?.round(),
      );
}

class AiDietMealSlot {
  final String slot;
  final String title;
  final List<AiDietMealItem> items;

  const AiDietMealSlot({required this.slot, required this.title, required this.items});

  int get calories => items.fold(0, (sum, it) => sum + (it.calories ?? 0));

  factory AiDietMealSlot.fromJson(Map<String, dynamic> json) {
    final slot = json['slot']?.toString() ?? 'meal';
    return AiDietMealSlot(
      slot: slot,
      title: json['title']?.toString() ?? slot,
      items: [
        for (final i in (json['items'] as List? ?? const []).whereType<Map>())
          AiDietMealItem.fromJson(Map<String, dynamic>.from(i)),
      ],
    );
  }
}

/// A one-day plan from `POST /ai/diet/suggest`. [raw] is the server's own copy, which is what gets saved.
class AiDietPlan {
  final Map<String, dynamic> raw;
  final String name;
  final int calories;
  final int protein;
  final int carbs;
  final int fat;
  final int waterMl;
  final List<AiDietMealSlot> meals;
  final String notes;

  AiDietPlan.fromJson(this.raw)
      : name = raw['name']?.toString() ?? '',
        calories = _whole(raw['calories_target']),
        protein = _whole(raw['protein_target']),
        carbs = _whole(raw['carbs_target']),
        fat = _whole(raw['fat_target']),
        waterMl = _whole(raw['water_ml_target']),
        notes = raw['notes']?.toString() ?? '',
        meals = [
          for (final m in (raw['meals'] as List? ?? const []).whereType<Map>())
            AiDietMealSlot.fromJson(Map<String, dynamic>.from(m)),
        ];

  static int _whole(dynamic v) => (v as num?)?.round() ?? 0;

  /// The same plan as a personal day plan (`POST /personal/meals`), for people without a gym.
  Map<String, dynamic> toDayPlan() {
    String cut(String s, int max) => s.length <= max ? s : s.substring(0, max);
    return {
      'name': cut(name, 150),
      'kind': 'day_plan',
      if (notes.isNotEmpty) 'notes': notes,
      'items': [
        for (final m in meals)
          for (final it in m.items)
            {
              'food_name': cut('${it.food}${it.portion == null ? '' : ' (${it.portion})'}', 160),
              'calories': it.calories ?? 0,
              'protein_g': it.protein ?? 0,
              'carbs_g': it.carbs ?? 0,
              'fat_g': it.fat ?? 0,
              'meal_slot': const {'breakfast', 'lunch', 'dinner'}.contains(m.slot) ? m.slot : 'snacks',
            },
      ],
    };
  }
}

/// What the diet tab has to show: a plan, a safety message in its place, or why there is none.
class AiDietResult {
  final AiDietPlan? plan;
  final String? safetyMessage;
  final String? notice;
  final String? error;
  final bool madeByAi;

  const AiDietResult({this.plan, this.safetyMessage, this.notice, this.error, this.madeByAi = false});

  AiDietResult withError(String? message) =>
      AiDietResult(plan: plan, safetyMessage: safetyMessage, notice: notice, madeByAi: madeByAi, error: message);
}
