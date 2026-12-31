import '../../../core/providers/smooth_cache.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_error.dart';

import '../../../core/api/api_endpoints.dart';
import '../../../core/providers/api_provider.dart';
import '../data/activity_outbox.dart';
import '../data/local_store.dart';
import '../recording/activity_recorder.dart';
import '../recording/location_source.dart';
import '../recording/recording_journal.dart';

final locationSourceProvider = Provider<LocationSource>((_) => const GeolocatorLocationSource());

final activityStoreProvider = FutureProvider<LocalTextStore>((_) => LocalTextStore.open('activity'));

/// App-wide (not auto-disposed): a recording must survive leaving the record screen.
final activityRecorderProvider = StateNotifierProvider<ActivityRecorder, RecorderState>((ref) {
  return ActivityRecorder(
    location: ref.watch(locationSourceProvider),
    journal: ref.watch(activityStoreProvider.future).then(RecordingJournal.new),
  );
});

final activityOutboxProvider = FutureProvider<ActivityOutbox>((ref) async {
  final store = await ref.watch(activityStoreProvider.future);
  final api = ref.watch(apiClientProvider);
  return ActivityOutbox(store, (payload) async {
    final res = await api.post(ApiEndpoints.personalActivities, data: payload);
    return Map<String, dynamic>.from(res.data as Map);
  });
});

// ── Phase 3: history, stats, records ────────────────────────────────────

/// One page-at-a-time list of the user's activities for a sport filter (null = all).
class ActivityHistoryState {
  final List<Map<String, dynamic>> items;
  final String? nextBefore;
  final bool loading;
  final bool loadedOnce;
  final String? error;

  const ActivityHistoryState({
    this.items = const [],
    this.nextBefore,
    this.loading = false,
    this.loadedOnce = false,
    this.error,
  });

  bool get hasMore => nextBefore != null;
}

class ActivityHistoryNotifier extends StateNotifier<ActivityHistoryState> {
  ActivityHistoryNotifier(this._api, this.sport) : super(const ActivityHistoryState()) {
    refresh();
  }

  final ApiClient _api;
  final String? sport;

  Future<void> refresh() => _load(reset: true);

  Future<void> loadMore() async {
    if (state.loading || !state.hasMore) return;
    await _load(reset: false);
  }

  Future<void> _load({required bool reset}) async {
    state = ActivityHistoryState(
      items: reset ? const [] : state.items,
      nextBefore: reset ? null : state.nextBefore,
      loading: true,
      loadedOnce: state.loadedOnce,
    );
    try {
      final res = await _api.get(ApiEndpoints.personalActivityHistory, queryParameters: {
        'limit': 20,
        if (sport != null) 'sport': sport,
        if (!reset && state.nextBefore != null) 'before': state.nextBefore,
      });
      final body = Map<String, dynamic>.from(res.data as Map);
      final page = [for (final e in body['items'] as List) Map<String, dynamic>.from(e as Map)];
      if (!mounted) return;
      state = ActivityHistoryState(
        items: [...(reset ? const <Map<String, dynamic>>[] : state.items), ...page],
        nextBefore: body['next_before'] as String?,
        loadedOnce: true,
      );
    } catch (e) {
      if (!mounted) return;
      state = ActivityHistoryState(
        items: state.items,
        nextBefore: state.nextBefore,
        loadedOnce: true,
        error: e is DioException ? ApiError.fromDioException(e).message : 'Could not load activities.',
      );
    }
  }
}

final activityHistoryProvider =
    StateNotifierProvider.autoDispose.family<ActivityHistoryNotifier, ActivityHistoryState, String?>(
  (ref, sport) => ActivityHistoryNotifier(ref.watch(apiClientProvider), sport),
);

typedef StatsQuery = ({String period, String sport});

final activityStatsProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, StatsQuery>((ref, q) async {
  ref.smooth();
  final res = await ref.watch(apiClientProvider).get(
    ApiEndpoints.personalActivityStats,
    queryParameters: {'period': q.period, 'sport': q.sport},
  );
  return Map<String, dynamic>.from(res.data as Map);
});

final personalRecordsProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  ref.smooth();
  final res = await ref.watch(apiClientProvider).get(ApiEndpoints.personalRecords);
  return Map<String, dynamic>.from((res.data as Map)['sports'] as Map? ?? const {});
});

final activityRecordsProvider = FutureProvider.autoDispose.family<List<Map<String, dynamic>>, String>((ref, id) async {
  ref.smooth();
  final res = await ref.watch(apiClientProvider).get(ApiEndpoints.personalActivityRecords(id));
  return [for (final r in (res.data as Map)['records'] as List) Map<String, dynamic>.from(r as Map)];
});

/// The last and the fastest earlier activity on the same route.
final sameRouteProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, String>((ref, id) async {
  ref.smooth();
  final res = await ref.watch(apiClientProvider).get(ApiEndpoints.personalActivitySameRoute(id));
  return Map<String, dynamic>.from(res.data as Map);
});

final activityByIdProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, String>((ref, id) async {
  ref.smooth();
  final res = await ref.watch(apiClientProvider).get(ApiEndpoints.personalActivityDetail(id));
  return Map<String, dynamic>.from(res.data as Map);
});
