import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_endpoints.dart';
import '../../../core/api/api_error.dart';
import '../../../core/offline/offline_workout_queue.dart';
import '../../../core/providers/api_provider.dart';

class PersonalRepository {
  final ApiClient _api;

  PersonalRepository(this._api);

  Future<Map<String, dynamic>> fetchHome() async {
    try {
      final res = await _api.get(ApiEndpoints.personalHome);
      return Map<String, dynamic>.from(res.data as Map);
    } on DioException catch (e) {
      throw ApiError.fromDioException(e);
    }
  }

  Future<Map<String, dynamic>> fetchProfile() async {
    try {
      final res = await _api.get(ApiEndpoints.personalProfile);
      return Map<String, dynamic>.from(res.data as Map);
    } on DioException catch (e) {
      throw ApiError.fromDioException(e);
    }
  }

  Future<Map<String, dynamic>> updateProfile(Map<String, dynamic> data) async {
    try {
      final res = await _api.put(ApiEndpoints.personalProfile, data: data);
      return Map<String, dynamic>.from(res.data as Map);
    } on DioException catch (e) {
      throw ApiError.fromDioException(e);
    }
  }

  Future<List<Map<String, dynamic>>> fetchPlans() async {
    final queue = await OfflineWorkoutQueue.open();
    try {
      final res = await _api.get(ApiEndpoints.personalPlans);
      final plans = (res.data as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      await queue.cachePlans(plans);
      return plans;
    } on DioException catch (e) {
      final cached = queue.getCachedPlans();
      if (cached.isNotEmpty) return cached;
      throw ApiError.fromDioException(e);
    }
  }

  Future<Map<String, dynamic>> createPlan(Map<String, dynamic> data) async {
    try {
      final res = await _api.post(ApiEndpoints.personalPlans, data: data);
      return Map<String, dynamic>.from(res.data as Map);
    } on DioException catch (e) {
      throw ApiError.fromDioException(e);
    }
  }

  Future<void> archivePlan(String id) async {
    try {
      await _api.delete(ApiEndpoints.personalPlanDetail(id));
    } on DioException catch (e) {
      throw ApiError.fromDioException(e);
    }
  }

  Future<Map<String, dynamic>> updatePlan(String id, Map<String, dynamic> data) async {
    try {
      final res = await _api.put(ApiEndpoints.personalPlanDetail(id), data: data);
      return Map<String, dynamic>.from(res.data as Map);
    } on DioException catch (e) {
      throw ApiError.fromDioException(e);
    }
  }

  Future<List<Map<String, dynamic>>> fetchActivities({int days = 90, String? activityType}) async {
    try {
      final res = await _api.get(
        ApiEndpoints.personalActivities,
        queryParameters: {
          'days': days,
          if (activityType != null && activityType.isNotEmpty) 'activity_type': activityType,
        },
      );
      return (res.data as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    } on DioException catch (e) {
      throw ApiError.fromDioException(e);
    }
  }

  /// Saves an activity online, or queues it in [OfflineWorkoutQueue] when offline / failed.
  /// Returns `(activityData, savedOffline)`.
  Future<(Map<String, dynamic>, bool)> logActivityOfflineFirst(Map<String, dynamic> payload) async {
    final clientRef = (payload['client_ref']?.toString().isNotEmpty == true)
        ? payload['client_ref'].toString()
        : 'act-${DateTime.now().microsecondsSinceEpoch}';
    final withRef = {...payload, 'client_ref': clientRef};
    final queue = await OfflineWorkoutQueue.open();
    try {
      final res = await _api.post(ApiEndpoints.personalActivities, data: withRef);
      await queue.removeSynced([clientRef]);
      return (Map<String, dynamic>.from(res.data as Map), false);
    } on DioException catch (e) {
      if (e.response != null && (e.response!.statusCode ?? 500) < 500) {
        throw ApiError.fromDioException(e);
      }
      await queue.enqueue(withRef);
      return (withRef, true);
    } catch (_) {
      await queue.enqueue(withRef);
      return (withRef, true);
    }
  }

  /// Flushes any locally queued workouts to `/personal/activities/sync` using idempotent `client_ref`s.
  Future<int> syncPendingActivities() async {
    final queue = await OfflineWorkoutQueue.open();
    final pending = queue.listPending();
    if (pending.isEmpty) return 0;
    try {
      final res = await _api.post(
        ApiEndpoints.personalActivitiesSync,
        data: {'sessions': pending.map((e) => e.payload).toList()},
      );
      final body = Map<String, dynamic>.from(res.data as Map);
      final items = (body['items'] as List? ?? const []).whereType<Map>();
      final syncedRefs = items.map((e) => e['client_ref']?.toString()).whereType<String>().toSet();
      final toRemove = pending
          .map((e) => e.clientRef)
          .where((ref) => syncedRefs.contains(ref) || items.length == pending.length)
          .toList();
      await queue.removeSynced(toRemove);
      return pending.length;
    } on DioException catch (e) {
      await queue.markFailed(
        pending.map((p) => p.clientRef),
        ApiError.fromDioException(e).message,
      );
      return 0;
    } catch (e) {
      await queue.markFailed(pending.map((p) => p.clientRef), e.toString());
      return 0;
    }
  }

  Future<Map<String, dynamic>?> fetchPreviousExercise(String exerciseKey) async {
    try {
      final encoded = Uri.encodeComponent(exerciseKey);
      final res = await _api.get(ApiEndpoints.personalPreviousExercise(encoded));
      return Map<String, dynamic>.from(res.data as Map);
    } catch (_) {
      return null;
    }
  }

  Future<List<Map<String, dynamic>>> fetchMeasurements({String? metric, int days = 180}) async {
    try {
      final res = await _api.get(
        ApiEndpoints.personalMeasurements,
        queryParameters: {'days': days, if (metric != null) 'metric': metric},
      );
      return (res.data as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    } on DioException catch (e) {
      throw ApiError.fromDioException(e);
    }
  }

  Future<Map<String, dynamic>> addMeasurement(Map<String, dynamic> data) async {
    try {
      final res = await _api.post(ApiEndpoints.personalMeasurements, data: data);
      return Map<String, dynamic>.from(res.data as Map);
    } on DioException catch (e) {
      throw ApiError.fromDioException(e);
    }
  }

  Future<void> deleteMeasurement(String id) async {
    try {
      await _api.delete(ApiEndpoints.personalMeasurementDetail(id));
    } on DioException catch (e) {
      throw ApiError.fromDioException(e);
    }
  }

  Future<Map<String, dynamic>> fetchProgress({int days = 30}) async {
    try {
      // Special values pick a chart period: 1 = daily, 365 = monthly, 1826 = yearly; others = weekly.
      final period = switch (days) { 1 => 'day', 365 => 'month', 1826 => 'year', _ => 'week' };
      final res = await _api.get(ApiEndpoints.personalProgress,
          queryParameters: {'days': days.clamp(7, 365), 'period': period});
      return Map<String, dynamic>.from(res.data as Map);
    } on DioException catch (e) {
      throw ApiError.fromDioException(e);
    }
  }

  Future<List<Map<String, dynamic>>> fetchShoes() async {
    final res = await _api.get(ApiEndpoints.personalShoes);
    return [for (final s in res.data as List) Map<String, dynamic>.from(s as Map)];
  }

  Future<Map<String, dynamic>> addShoe(Map<String, dynamic> data) async =>
      Map<String, dynamic>.from((await _api.post(ApiEndpoints.personalShoes, data: data)).data as Map);

  Future<Map<String, dynamic>> updateShoe(String id, Map<String, dynamic> data) async =>
      Map<String, dynamic>.from((await _api.patch(ApiEndpoints.personalShoe(id), data: data)).data as Map);

  Future<Map<String, dynamic>> updateActivity(String id, Map<String, dynamic> data) async {
    try {
      final res = await _api.patch(ApiEndpoints.personalActivityDetail(id), data: data);
      return Map<String, dynamic>.from(res.data as Map);
    } on DioException catch (e) {
      throw ApiError.fromDioException(e);
    }
  }

  Future<void> deleteActivity(String id) async {
    try {
      await _api.delete(ApiEndpoints.personalActivityDetail(id));
    } on DioException catch (e) {
      throw ApiError.fromDioException(e);
    }
  }

  Future<Map<String, dynamic>> updateMeasurement(String id, Map<String, dynamic> data) async {
    try {
      final res = await _api.put(ApiEndpoints.personalMeasurementDetail(id), data: data);
      return Map<String, dynamic>.from(res.data as Map);
    } on DioException catch (e) {
      throw ApiError.fromDioException(e);
    }
  }

  // ── History from a watch or another app ──

  /// (added, already there)
  Future<(int, int)> syncActivities(List<Map<String, dynamic>> sessions) async {
    try {
      final res = await _api.post(ApiEndpoints.personalActivitiesSync, data: {'sessions': sessions});
      final body = res.data as Map;
      return ((body['synced_count'] as num).toInt(), (body['deduplicated_count'] as num).toInt());
    } on DioException catch (e) {
      throw ApiError.fromDioException(e);
    }
  }

  /// (added, already there)
  Future<(int, int)> importFoodDays(List<Map<String, dynamic>> entries) async {
    try {
      final res = await _api.post(ApiEndpoints.personalFoodImport, data: {'entries': entries});
      final body = res.data as Map;
      return ((body['added'] as num).toInt(), (body['skipped'] as num).toInt());
    } on DioException catch (e) {
      throw ApiError.fromDioException(e);
    }
  }

  // ── Six-pack goal ──

  Future<Map<String, dynamic>> _physique(Future<Response<dynamic>> Function() call) async {
    try {
      return Map<String, dynamic>.from((await call()).data as Map);
    } on DioException catch (e) {
      throw ApiError.fromDioException(e);
    }
  }

  Future<Map<String, dynamic>> fetchPhysique() => _physique(() => _api.get(ApiEndpoints.personalPhysique));
  Future<Map<String, dynamic>> savePhysiqueGoal(Map<String, dynamic> data) => _physique(() => _api.put(ApiEndpoints.personalPhysique, data: data));
  Future<Map<String, dynamic>> endPhysiqueGoal() => _physique(() => _api.delete(ApiEndpoints.personalPhysique));
  Future<Map<String, dynamic>> savePhysiqueWeek(List<Map<String, dynamic>> days) =>
      _physique(() => _api.put(ApiEndpoints.personalPhysiqueWeek, data: {'days': days}));
  Future<Map<String, dynamic>> applyPhysiqueCalories() => _physique(() => _api.post(ApiEndpoints.personalPhysiqueApplyCalories));
  Future<Map<String, dynamic>> addProgressPhoto(Uint8List bytes) => _physique(() =>
      _api.post(ApiEndpoints.personalPhysiquePhotos, data: FormData.fromMap({'file': MultipartFile.fromBytes(bytes, filename: 'progress.jpg')})));
  Future<void> deleteProgressPhoto(String id) => _physique(() => _api.delete(ApiEndpoints.personalPhysiquePhoto(id)));

  Future<Uint8List> fetchProgressPhoto(String id) async {
    try {
      final res = await _api.get<List<int>>(ApiEndpoints.personalPhysiquePhotoFile(id), options: Options(responseType: ResponseType.bytes));
      return Uint8List.fromList(res.data!);
    } on DioException catch (e) {
      throw ApiError.fromDioException(e);
    }
  }

  Future<Map<String, dynamic>> fetchAchievements() async {
    try {
      final res = await _api.get(ApiEndpoints.personalAchievements);
      return Map<String, dynamic>.from(res.data as Map);
    } on DioException catch (e) {
      throw ApiError.fromDioException(e);
    }
  }

  Future<List<Map<String, dynamic>>> searchFoods({
    String? search,
    String? region,
    String? category,
    bool customOnly = false,
    String? sort,
    int? limit,
  }) async {
    try {
      final res = await _api.get(
        ApiEndpoints.personalFoods,
        queryParameters: {
          if (sort != null) 'sort': sort,
          if (limit != null) 'limit': limit,
          if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
          if (region != null && region.isNotEmpty) 'region': region,
          if (category != null && category.isNotEmpty) 'category': category,
          if (customOnly) 'custom_only': true,
        },
      );
      return (res.data as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    } on DioException catch (e) {
      throw ApiError.fromDioException(e);
    }
  }

  Future<Map<String, dynamic>> createCustomFood(Map<String, dynamic> data) async {
    try {
      final res = await _api.post(ApiEndpoints.personalFoods, data: data);
      return Map<String, dynamic>.from(res.data as Map);
    } on DioException catch (e) {
      throw ApiError.fromDioException(e);
    }
  }

  /// A packaged food by its barcode. Throws [ApiError] 404 when nobody has its values yet.
  Future<Map<String, dynamic>> lookupBarcode(String code) async {
    try {
      final res = await _api.get(ApiEndpoints.personalFoodBarcode(code));
      return Map<String, dynamic>.from(res.data as Map);
    } on DioException catch (e) {
      throw ApiError.fromDioException(e);
    }
  }

  /// Foods logged lately, one of each. A shortcut only, so a failure gives an empty list.
  Future<List<Map<String, dynamic>>> fetchRecentFoods() async {
    try {
      final res = await _api.get(ApiEndpoints.personalRecentFoods);
      return (res.data as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<List<Map<String, dynamic>>> fetchMeals() async {
    try {
      final res = await _api.get(ApiEndpoints.personalMeals);
      return (res.data as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    } on DioException catch (e) {
      throw ApiError.fromDioException(e);
    }
  }

  Future<Map<String, dynamic>> createMeal(Map<String, dynamic> data) async {
    try {
      final res = await _api.post(ApiEndpoints.personalMeals, data: data);
      return Map<String, dynamic>.from(res.data as Map);
    } on DioException catch (e) {
      throw ApiError.fromDioException(e);
    }
  }

  /// Logs a saved meal, a recipe serving or a whole day plan into the diary.
  Future<List<Map<String, dynamic>>> logMeal(String id, Map<String, dynamic> data) async {
    try {
      final res = await _api.post(ApiEndpoints.personalMealLog(id), data: data);
      return (res.data as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    } on DioException catch (e) {
      throw ApiError.fromDioException(e);
    }
  }

  Future<void> deleteMeal(String id) async {
    try {
      await _api.delete(ApiEndpoints.personalMealDetail(id));
    } on DioException catch (e) {
      throw ApiError.fromDioException(e);
    }
  }

  Future<Map<String, dynamic>> fetchNutritionDay({String? onDate}) async {
    try {
      final res = await _api.get(
        ApiEndpoints.personalNutritionDay,
        queryParameters: {if (onDate != null) 'on': onDate},
      );
      return Map<String, dynamic>.from(res.data as Map);
    } on DioException catch (e) {
      throw ApiError.fromDioException(e);
    }
  }

  Future<Map<String, dynamic>> fetchNutritionTrends({int days = 14}) async {
    try {
      final res = await _api.get(
        ApiEndpoints.personalNutritionTrends,
        queryParameters: {'days': days},
      );
      return Map<String, dynamic>.from(res.data as Map);
    } on DioException catch (e) {
      throw ApiError.fromDioException(e);
    }
  }

  Future<Map<String, dynamic>> calculateCalorieTargets(Map<String, dynamic> data) async {
    try {
      final res = await _api.post(ApiEndpoints.personalNutritionCalculate, data: data);
      return Map<String, dynamic>.from(res.data as Map);
    } on DioException catch (e) {
      throw ApiError.fromDioException(e);
    }
  }

  Future<Map<String, dynamic>> logFood(Map<String, dynamic> data) async {
    try {
      final res = await _api.post(ApiEndpoints.personalFoodLogs, data: data);
      return Map<String, dynamic>.from(res.data as Map);
    } on DioException catch (e) {
      throw ApiError.fromDioException(e);
    }
  }

  Future<Map<String, dynamic>> updateFoodLog(String id, Map<String, dynamic> data) async {
    try {
      final res = await _api.put(ApiEndpoints.personalFoodLogDetail(id), data: data);
      return Map<String, dynamic>.from(res.data as Map);
    } on DioException catch (e) {
      throw ApiError.fromDioException(e);
    }
  }

  Future<void> deleteFoodLog(String id) async {
    try {
      await _api.delete(ApiEndpoints.personalFoodLogDetail(id));
    } on DioException catch (e) {
      throw ApiError.fromDioException(e);
    }
  }

  Future<Map<String, dynamic>> logWater(Map<String, dynamic> data) async {
    try {
      final res = await _api.post(ApiEndpoints.personalWater, data: data);
      return Map<String, dynamic>.from(res.data as Map);
    } on DioException catch (e) {
      throw ApiError.fromDioException(e);
    }
  }

  Future<void> deleteWaterLog(String id) async {
    try {
      await _api.delete(ApiEndpoints.personalWaterDetail(id));
    } on DioException catch (e) {
      throw ApiError.fromDioException(e);
    }
  }
}

final personalRepositoryProvider = Provider<PersonalRepository>(
  (ref) => PersonalRepository(ref.watch(apiClientProvider)),
);
