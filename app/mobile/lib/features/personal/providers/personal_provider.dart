import '../../../core/providers/smooth_cache.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/offline/offline_workout_queue.dart';
import '../data/personal_repository.dart';

class PersonalFitnessState {
  final bool loading;
  final Map<String, dynamic>? home;
  final Map<String, dynamic>? profile;
  final List<Map<String, dynamic>> plans;
  final List<Map<String, dynamic>> activities;
  final List<QueuedWorkoutItem> pendingOffline;
  final String? error;

  const PersonalFitnessState({
    this.loading = false,
    this.home,
    this.profile,
    this.plans = const [],
    this.activities = const [],
    this.pendingOffline = const [],
    this.error,
  });

  PersonalFitnessState copyWith({
    bool? loading,
    Map<String, dynamic>? home,
    Map<String, dynamic>? profile,
    List<Map<String, dynamic>>? plans,
    List<Map<String, dynamic>>? activities,
    List<QueuedWorkoutItem>? pendingOffline,
    String? error,
    bool clearError = false,
  }) {
    return PersonalFitnessState(
      loading: loading ?? this.loading,
      home: home ?? this.home,
      profile: profile ?? this.profile,
      plans: plans ?? this.plans,
      activities: activities ?? this.activities,
      pendingOffline: pendingOffline ?? this.pendingOffline,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class PersonalFitnessNotifier extends StateNotifier<PersonalFitnessState> {
  final PersonalRepository _repo;

  PersonalFitnessNotifier(this._repo) : super(const PersonalFitnessState());

  Future<void> refreshAll() async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      await _repo.syncPendingActivities();
      final queue = await OfflineWorkoutQueue.open();
      final results = await Future.wait([
        _repo.fetchHome(),
        _repo.fetchPlans(),
        _repo.fetchActivities(days: 90),
      ]);
      final home = results[0] as Map<String, dynamic>;
      state = state.copyWith(
        loading: false,
        home: home,
        profile: Map<String, dynamic>.from(home['profile'] as Map? ?? const {}),
        plans: results[1] as List<Map<String, dynamic>>,
        activities: results[2] as List<Map<String, dynamic>>,
        pendingOffline: queue.listPending(),
      );
    } catch (e) {
      final queue = await OfflineWorkoutQueue.open();
      state = state.copyWith(
        loading: false,
        plans: state.plans.isNotEmpty ? state.plans : queue.getCachedPlans(),
        pendingOffline: queue.listPending(),
        error: e.toString(),
      );
    }
  }

  Future<bool> saveProfile(Map<String, dynamic> payload) async {
    try {
      final updated = await _repo.updateProfile(payload);
      state = state.copyWith(profile: updated, clearError: true);
      await refreshAll();
      return true;
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return false;
    }
  }

  Future<bool> createCustomPlan(Map<String, dynamic> payload) async {
    try {
      await _repo.createPlan(payload);
      await refreshAll();
      return true;
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return false;
    }
  }

  Future<void> archivePlan(String planId) async {
    await _repo.archivePlan(planId);
    await refreshAll();
  }

  /// Logs an activity online or stores it offline with `client_ref` if disconnected.
  /// Returns true when synced online immediately, false when queued offline.
  Future<bool> logActivity(Map<String, dynamic> payload) async {
    final (entry, savedOffline) = await _repo.logActivityOfflineFirst(payload);
    final queue = await OfflineWorkoutQueue.open();
    if (savedOffline) {
      state = state.copyWith(
        activities: [entry, ...state.activities],
        pendingOffline: queue.listPending(),
      );
      return false;
    }
    await refreshAll();
    return true;
  }

  Future<int> syncOfflineQueue() async {
    final count = await _repo.syncPendingActivities();
    final queue = await OfflineWorkoutQueue.open();
    state = state.copyWith(pendingOffline: queue.listPending());
    if (count > 0) await refreshAll();
    return count;
  }
}

final personalFitnessProvider = StateNotifierProvider<PersonalFitnessNotifier, PersonalFitnessState>(
  (ref) => PersonalFitnessNotifier(ref.watch(personalRepositoryProvider)),
);

final personalProgressProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, int>((ref, days) {
  ref.smooth();
  return ref.watch(personalRepositoryProvider).fetchProgress(days: days);
});
