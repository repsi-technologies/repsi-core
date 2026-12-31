import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/providers/storage_provider.dart';
import '../../personal/data/personal_repository.dart';
import '../data/health_workouts.dart';

class WorkoutSyncState {
  const WorkoutSyncState({this.enabled = false, this.busy = false, this.added = 0, this.error});
  final bool enabled;
  final bool busy;
  final int added; // by the last sync
  final String? error;
}

/// Adds runs and workouts from a watch (through Health Connect or Apple Health). Its own opt-in:
/// people who only share steps keep doing just that.
class WorkoutSyncNotifier extends StateNotifier<WorkoutSyncState> {
  WorkoutSyncNotifier(this._source, this._repo, this._prefs, {DateTime Function()? now})
      : _now = now ?? DateTime.now,
        super(WorkoutSyncState(enabled: _prefs?.getBool(enabledKey) ?? false));

  final HealthWorkoutSource _source;
  final PersonalRepository _repo;
  final SharedPreferences? _prefs;
  final DateTime Function() _now;

  static const enabledKey = 'repsi_workout_sync_enabled';
  static const seenKey = 'repsi_workout_sync_seen';
  static const _gap = Duration(minutes: 10);
  DateTime? _last;

  Future<void> enable() async {
    if (state.busy) return;
    state = const WorkoutSyncState(busy: true);
    try {
      if (!await _source.requestPermission() || !await _source.hasPermission()) {
        if (mounted) state = const WorkoutSyncState(error: 'Repsi was not given access to your workouts. Allow exercise, distance, calories and steps, then try again.');
        return;
      }
      await _prefs?.setBool(enabledKey, true);
      if (!mounted) return;
      state = const WorkoutSyncState(enabled: true);
      await sync(force: true, days: 30);
    } catch (_) {
      if (mounted) state = const WorkoutSyncState(error: 'Could not reach your phone\'s health app. Please try again.');
    }
  }

  /// Stops adding new ones. Activities already added stay.
  Future<void> disable() async {
    await _prefs?.setBool(enabledKey, false);
    if (mounted) state = const WorkoutSyncState();
  }

  /// Returns how many activities were added.
  Future<int> sync({bool force = false, int days = 7}) async {
    if (!state.enabled || state.busy) return 0;
    final now = _now();
    if (!force && _last != null && now.difference(_last!) < _gap) return 0;
    _last = now;
    state = const WorkoutSyncState(enabled: true, busy: true);
    try {
      if (!await _source.hasPermission()) {
        if (mounted) state = const WorkoutSyncState(enabled: true, error: 'Access to your workouts was turned off in your phone settings.');
        return 0;
      }
      // Remembered here so an activity the person deletes in Repsi doesn't come back.
      final seen = _prefs?.getStringList(seenKey) ?? const [];
      final fresh = [
        for (final w in await _source.read(now.subtract(Duration(days: days)), now))
          if (!seen.contains(w.clientRef)) w,
      ];
      var added = 0;
      for (var i = 0; i < fresh.length; i += 50) {
        final part = fresh.sublist(i, (i + 50).clamp(0, fresh.length));
        added += (await _repo.syncActivities([for (final w in part) w.toActivity()])).$1;
        final all = [...?_prefs?.getStringList(seenKey), for (final w in part) w.clientRef];
        await _prefs?.setStringList(seenKey, all.length > 600 ? all.sublist(all.length - 600) : all);
      }
      if (mounted) state = WorkoutSyncState(enabled: true, added: added);
      return added;
    } catch (_) {
      _last = null; // let the next refresh try again
      if (mounted) state = const WorkoutSyncState(enabled: true, error: 'Could not add your watch workouts. Pull down to try again.');
      return 0;
    }
  }
}

final healthWorkoutSourceProvider = Provider<HealthWorkoutSource>((_) => PhoneHealthWorkoutSource());

final workoutSyncProvider = StateNotifierProvider<WorkoutSyncNotifier, WorkoutSyncState>((ref) => WorkoutSyncNotifier(
      ref.watch(healthWorkoutSourceProvider),
      ref.watch(personalRepositoryProvider),
      ref.watch(sharedPreferencesProvider),
    ));
