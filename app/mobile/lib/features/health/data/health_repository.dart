import '../../../core/api/api_client.dart';
import '../../../core/api/api_endpoints.dart';
import 'health_models.dart';

class HealthRepository {
  final ApiClient _api;

  HealthRepository(this._api);

  /// Idempotent: re-sending a day replaces it on the server, so retries are safe.
  Future<void> upload(List<DailyActivity> days, {String source = 'health_connect'}) async {
    if (days.isEmpty) return;
    await _api.put(
      ApiEndpoints.healthDaily,
      data: {
        'source': source,
        'days': [for (final d in days) d.toJson()],
      },
    );
  }

  Future<HealthSummary> summary({int days = 7}) async {
    // The phone's own date: just after midnight the server can still be on the day before.
    final today = DateTime.now().toIso8601String().substring(0, 10);
    final response = await _api.get(ApiEndpoints.healthDaily, queryParameters: {'days': days, 'today': today});
    return HealthSummary.fromJson(response.data as Map<String, dynamic>);
  }

  Future<void> deleteAll() async {
    await _api.delete(ApiEndpoints.healthDaily);
  }
}
