import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Today's status of each planned workout day: not started, in progress or completed.
/// Kept on the device per calendar day so the plan shows "Completed" instead of "Start" again.
enum WorkoutDayStatus { notStarted, inProgress, completed }

class WorkoutDayStatusNotifier extends StateNotifier<Map<String, WorkoutDayStatus>> {
  WorkoutDayStatusNotifier() : super(const {}) {
    _restore();
  }

  static const _key = 'workout_day_status_v1';

  static String _today() {
    final n = DateTime.now();
    return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  /// Status for a plan day (identified by its name/focus) for today.
  WorkoutDayStatus statusOf(String dayKey) => state['${_today()}|$dayKey'] ?? WorkoutDayStatus.notStarted;

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null) return;
      final today = _today();
      final map = <String, WorkoutDayStatus>{};
      (jsonDecode(raw) as Map).forEach((k, v) {
        if (k.toString().startsWith('$today|')) {
          map[k.toString()] = WorkoutDayStatus.values.firstWhere((s) => s.name == v, orElse: () => WorkoutDayStatus.notStarted);
        }
      });
      if (mounted) state = {...map, ...state};
    } catch (_) {}
  }

  Future<void> mark(String dayKey, WorkoutDayStatus status) async {
    final key = '${_today()}|$dayKey';
    // Never downgrade a finished workout back to "in progress" today.
    if (state[key] == WorkoutDayStatus.completed && status != WorkoutDayStatus.completed) return;
    state = {...state, key: status};
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode(state.map((k, v) => MapEntry(k, v.name))));
    } catch (_) {}
  }
}

final workoutDayStatusProvider =
    StateNotifierProvider<WorkoutDayStatusNotifier, Map<String, WorkoutDayStatus>>((ref) => WorkoutDayStatusNotifier());

/// Stable key for a planned day.
String workoutDayKey(int index, String focus, String? name) => '$index|$focus|${name ?? ''}';
