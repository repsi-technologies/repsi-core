import 'package:flutter/material.dart' show DateUtils;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../personal/data/personal_repository.dart';
import '../personal/providers/personal_provider.dart';
import 'routine_library.dart';

/// A workout "day" the person owns (Leg Day, Chest Day…). Stored as a personal plan with
/// `goal: "routine"` and one day of exercises, so it syncs and survives gym changes.
class Routine {
  final String id;
  final String? key; // client_ref, e.g. routine-legs (custom days get routine-custom-…)
  final String name;
  final List<RoutineExercise> exercises;
  const Routine({required this.id, required this.key, required this.name, required this.exercises});

  static bool isRoutine(Map<String, dynamic> plan) => plan['goal'] == 'routine' && plan['is_archived'] != true;

  factory Routine.fromPlan(Map<String, dynamic> plan) {
    final days = (plan['days'] as List?)?.whereType<Map>().toList() ?? const [];
    final exs = days.isEmpty ? const <Map>[] : ((days.first['exercises'] as List?)?.whereType<Map>().toList() ?? const <Map>[]);
    return Routine(
      id: plan['id'].toString(),
      key: plan['client_ref']?.toString(),
      name: plan['title']?.toString() ?? 'Workout',
      exercises: [for (final e in exs) RoutineExercise.fromJson(Map<String, dynamic>.from(e))],
    );
  }

  Map<String, dynamic> toPlanUpdate() => {
        'title': name,
        'goal': 'routine',
        'days': [
          {
            'day_index': 1,
            'name': name,
            'exercises': [for (final e in exercises) e.toJson()],
          }
        ],
      };

  Routine copyWith({String? name, List<RoutineExercise>? exercises}) =>
      Routine(id: id, key: key, name: name ?? this.name, exercises: exercises ?? this.exercises);
}

class RoutineExercise {
  final String name;
  final int sets;
  final String reps;
  final double? weightKg;
  const RoutineExercise({required this.name, this.sets = 3, this.reps = '10', this.weightKg});

  factory RoutineExercise.fromJson(Map<String, dynamic> j) => RoutineExercise(
        name: j['name']?.toString() ?? 'Exercise',
        sets: (j['sets'] as num?)?.toInt() ?? 3,
        reps: j['reps']?.toString() ?? '10',
        weightKg: (j['target_weight_kg'] as num?)?.toDouble(),
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'sets': sets.clamp(1, 20),
        'reps': reps.isEmpty ? '10' : reps,
        'rest_seconds': 60,
        if (weightKg != null) 'target_weight_kg': weightKg,
      };

  RoutineExercise copyWith({int? sets, String? reps, double? weightKg, bool clearWeight = false}) => RoutineExercise(
        name: name,
        sets: sets ?? this.sets,
        reps: reps ?? this.reps,
        weightKg: clearWeight ? null : (weightKg ?? this.weightKg),
      );
}

Map<String, dynamic> newRoutinePayload(String key, String name, List<LibraryExercise> exercises, {String? level}) => {
      'title': name,
      'goal': 'routine',
      'client_ref': key,
      'description': level == null || level.isEmpty ? 'My $name' : '$level · $name',
      'days': [
        {
          'day_index': 1,
          'name': name,
          'exercises': [
            for (final e in exercises) {'name': e.name, 'sets': e.sets, 'reps': e.reps, 'rest_seconds': 60}
          ],
        }
      ],
    };

/// Strength sessions of the last year, plus anything still waiting offline.
final strengthHistoryProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final repo = ref.watch(personalRepositoryProvider);
  final pending = ref.watch(personalFitnessProvider.select((s) => s.pendingOffline));
  List<Map<String, dynamic>> online;
  try {
    online = await repo.fetchActivities(days: 365, activityType: 'strength');
  } catch (_) {
    online = ref.read(personalFitnessProvider).activities.where((a) => a['activity_type'] == 'strength').toList();
  }
  final queued = [
    for (final q in pending)
      if (q.payload['activity_type'] == 'strength') {...q.payload, '_offline': true}
  ];
  return [...queued, ...online];
});

final _day = DateFormat('yyyy-MM-dd');
String dayKey(DateTime d) => _day.format(d);

class LoggedValues {
  final int sets;
  final String reps;
  final double? weightKg;
  const LoggedValues(this.sets, this.reps, this.weightKg);
}

/// Everything the Workouts tab derives from history: calendar ticks, last values, PRs, streak.
class WorkoutInsights {
  final Map<String, List<Map<String, dynamic>>> byDay; // yyyy-MM-dd -> sessions
  final Map<String, Map<String, dynamic>> lastByRoutine; // routine id or lower-case name -> session
  final Map<String, LoggedValues> lastByExercise; // lower-case name
  final Map<String, double> prByExercise; // lower-case name -> heaviest kg
  final int streakDays;
  final int thisWeek;

  const WorkoutInsights({
    required this.byDay,
    required this.lastByRoutine,
    required this.lastByExercise,
    required this.prByExercise,
    required this.streakDays,
    required this.thisWeek,
  });

  static WorkoutInsights from(List<Map<String, dynamic>> sessions, {DateTime? now}) {
    final today = DateUtils.dateOnly(now ?? DateTime.now());
    final sorted = [...sessions]..sort((a, b) => (b['performed_on']?.toString() ?? '').compareTo(a['performed_on']?.toString() ?? ''));
    final byDay = <String, List<Map<String, dynamic>>>{};
    final lastByRoutine = <String, Map<String, dynamic>>{};
    final lastByExercise = <String, LoggedValues>{};
    final pr = <String, double>{};
    for (final s in sorted) {
      final day = s['performed_on']?.toString();
      if (day == null) continue;
      byDay.putIfAbsent(day, () => []).add(s);
      final planId = s['plan_id']?.toString();
      if (planId != null) lastByRoutine.putIfAbsent(planId, () => s);
      lastByRoutine.putIfAbsent((s['title']?.toString() ?? '').toLowerCase(), () => s);
      final sets = (s['sets'] as List?)?.whereType<Map>().toList() ?? const [];
      final grouped = <String, List<Map>>{};
      for (final set in sets) {
        final n = (set['exercise_name']?.toString() ?? '').toLowerCase();
        if (n.isEmpty) continue;
        grouped.putIfAbsent(n, () => []).add(set);
        final w = (set['weight_kg'] as num?)?.toDouble() ?? 0;
        if (w > (pr[n] ?? 0)) pr[n] = w;
      }
      grouped.forEach((n, list) {
        if (lastByExercise.containsKey(n)) return;
        final first = list.first;
        final reps = (first['reps'] as num?)?.toInt() ?? 0;
        final dur = (first['duration_seconds'] as num?)?.toInt();
        final w = (first['weight_kg'] as num?)?.toDouble();
        lastByExercise[n] = LoggedValues(
          list.length,
          reps > 0 ? '$reps' : (dur != null && dur > 0 ? '${dur}s' : '10'),
          (w ?? 0) > 0 ? w : null,
        );
      });
    }
    // Streak: consecutive days with a workout, ending today (or yesterday if today isn't done yet).
    var streak = 0;
    var cursor = byDay.containsKey(dayKey(today)) ? today : today.subtract(const Duration(days: 1));
    while (byDay.containsKey(dayKey(cursor))) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    final monday = today.subtract(Duration(days: today.weekday - 1));
    var week = 0;
    for (var i = 0; i < 7; i++) {
      week += byDay[dayKey(monday.add(Duration(days: i)))]?.length ?? 0;
    }
    return WorkoutInsights(
      byDay: byDay,
      lastByRoutine: lastByRoutine,
      lastByExercise: lastByExercise,
      prByExercise: pr,
      streakDays: streak,
      thisWeek: week,
    );
  }

  Map<String, dynamic>? lastFor(Routine r) => lastByRoutine[r.id] ?? lastByRoutine[r.name.toLowerCase()];

  /// What to pre-fill: last time's values, else the routine's own target.
  RoutineExercise prefill(RoutineExercise e) {
    final last = lastByExercise[e.name.toLowerCase()];
    if (last == null) return e;
    return e.copyWith(sets: last.sets, reps: last.reps, weightKg: last.weightKg ?? e.weightKg);
  }

  bool routineDoneOn(Routine r, DateTime day) => (byDay[dayKey(day)] ?? const [])
      .any((s) => s['plan_id']?.toString() == r.id || (s['title']?.toString() ?? '').toLowerCase() == r.name.toLowerCase());
}

/// The activity payload for "I did Leg Day" on [day] with these values.
Map<String, dynamic> routineLogPayload(Routine r, List<RoutineExercise> values, DateTime day) {
  final now = DateTime.now();
  final isToday = DateUtils.isSameDay(day, now);
  final started = isToday ? now.subtract(const Duration(minutes: 60)) : DateTime(day.year, day.month, day.day, 18);
  final sets = <Map<String, dynamic>>[];
  for (final e in values) {
    final repsNum = int.tryParse(RegExp(r'\d+').firstMatch(e.reps)?.group(0) ?? '') ?? 0;
    final isTime = RegExp(r'(s|sec|min)\b', caseSensitive: false).hasMatch(e.reps);
    final seconds = isTime ? (e.reps.toLowerCase().contains('min') ? repsNum * 60 : repsNum) : null;
    for (var i = 1; i <= e.sets.clamp(1, 20); i++) {
      sets.add({
        'exercise_name': e.name,
        'set_number': i,
        'reps': isTime ? 0 : repsNum,
        'weight_kg': e.weightKg ?? 0,
        if (seconds != null) 'duration_seconds': seconds,
        'completed': true,
      });
    }
  }
  return {
    'activity_type': 'strength',
    'title': r.name,
    'plan_id': r.id,
    'performed_on': dayKey(day),
    'started_at': started.toUtc().toIso8601String(),
    'completed_at': started.add(const Duration(minutes: 60)).toUtc().toIso8601String(),
    'duration_seconds': 3600,
    'source': 'manual',
    'sets': sets,
    'metadata': {'routine_key': r.key},
    'client_ref': 'routine-${r.id}-${dayKey(day)}-${now.millisecondsSinceEpoch}',
  };
}
