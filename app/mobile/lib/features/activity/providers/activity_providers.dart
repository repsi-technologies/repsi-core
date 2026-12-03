import 'package:flutter_riverpod/flutter_riverpod.dart';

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
