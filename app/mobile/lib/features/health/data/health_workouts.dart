import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:health/health.dart';
import 'package:intl/intl.dart';

/// A workout another app or a watch saved in Health Connect or Apple Health.
class HealthWorkout {
  const HealthWorkout({required this.id, required this.type, this.sessionType, required this.label, required this.start, required this.end, this.distanceMeters, this.calories});

  final String id;
  final String type; // the server's activity type
  final String? sessionType;
  final String label; // "Run"
  final DateTime start;
  final DateTime end;
  final int? distanceMeters;
  final int? calories;

  String get clientRef => 'health-$id';

  Map<String, dynamic> toActivity() {
    final local = start.toLocal();
    final part = local.hour < 5 || local.hour >= 21 ? 'Night' : local.hour < 12 ? 'Morning' : local.hour < 17 ? 'Afternoon' : 'Evening';
    return {
      'activity_type': type,
      if (sessionType != null) 'session_type': sessionType,
      'title': '$part ${label.toLowerCase()}',
      'started_at': start.toUtc().toIso8601String(),
      'completed_at': end.toUtc().toIso8601String(),
      'performed_on': DateFormat('yyyy-MM-dd').format(local),
      'duration_seconds': end.difference(start).inSeconds.clamp(1, 86400),
      if (distanceMeters != null && distanceMeters! > 0) 'distance_meters': distanceMeters,
      if (calories != null && calories! > 0) 'calories_kcal': calories,
      'visibility': 'private',
      'is_private': true,
      'source': 'health',
      'client_ref': clientRef,
    };
  }
}

/// Reads workouts from the phone. Abstract so syncing can be tested without a device.
abstract class HealthWorkoutSource {
  Future<bool> requestPermission();
  Future<bool> hasPermission();
  Future<List<HealthWorkout>> read(DateTime from, DateTime to);
}

(String, String?, String) _kind(HealthWorkoutActivityType t) => switch (t) {
      HealthWorkoutActivityType.RUNNING => ('running', null, 'Run'),
      HealthWorkoutActivityType.RUNNING_TREADMILL => ('running', 'indoor', 'Treadmill run'),
      HealthWorkoutActivityType.WALKING => ('walking', null, 'Walk'),
      HealthWorkoutActivityType.WALKING_TREADMILL => ('walking', 'indoor', 'Treadmill walk'),
      HealthWorkoutActivityType.HIKING => ('hiking', null, 'Hike'),
      HealthWorkoutActivityType.BIKING => ('cycling', null, 'Ride'),
      HealthWorkoutActivityType.BIKING_STATIONARY => ('cycling', 'indoor', 'Indoor ride'),
      HealthWorkoutActivityType.SWIMMING ||
      HealthWorkoutActivityType.SWIMMING_POOL ||
      HealthWorkoutActivityType.SWIMMING_OPEN_WATER =>
        ('swimming', null, 'Swim'),
      HealthWorkoutActivityType.YOGA => ('yoga', null, 'Yoga'),
      HealthWorkoutActivityType.HIGH_INTENSITY_INTERVAL_TRAINING => ('hiit', null, 'HIIT'),
      HealthWorkoutActivityType.STRENGTH_TRAINING ||
      HealthWorkoutActivityType.TRADITIONAL_STRENGTH_TRAINING ||
      HealthWorkoutActivityType.FUNCTIONAL_STRENGTH_TRAINING =>
        ('strength', null, 'Workout'),
      HealthWorkoutActivityType.OTHER => ('custom', null, 'Workout'),
      _ => () {
          final words = t.name.toLowerCase().replaceAll('_', ' ');
          final label = words[0].toUpperCase() + words.substring(1);
          return ('custom', label, label);
        }(),
    };

/// Null when a stored workout is not something to add (no length, or a slip of the finger).
HealthWorkout? workoutFromPoint(HealthDataPoint p) {
  final v = p.value;
  if (v is! WorkoutHealthValue || p.uuid.isEmpty || p.dateTo.difference(p.dateFrom).inSeconds < 60) return null;
  final (type, session, label) = _kind(v.workoutActivityType);
  return HealthWorkout(
    id: p.uuid,
    type: type,
    sessionType: session,
    label: label,
    start: p.dateFrom,
    end: p.dateTo,
    distanceMeters: v.totalDistance,
    calories: v.totalEnergyBurned,
  );
}

class PhoneHealthWorkoutSource implements HealthWorkoutSource {
  final _health = Health();
  bool _configured = false;

  static bool get _ios => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
  static bool get _supported => _ios || (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);

  // Android adds a workout's distance, calories and steps by reading each of them, so it needs all four.
  static List<HealthDataType> get _types => _ios
      ? [HealthDataType.WORKOUT]
      : [HealthDataType.WORKOUT, HealthDataType.DISTANCE_DELTA, HealthDataType.TOTAL_CALORIES_BURNED, HealthDataType.STEPS];
  static List<HealthDataAccess> get _access => List.filled(_types.length, HealthDataAccess.READ);

  Future<void> _configure() async {
    if (_configured) return;
    await _health.configure();
    _configured = true;
  }

  @override
  Future<bool> requestPermission() async {
    if (!_supported) return false;
    await _configure();
    return _health.requestAuthorization(_types, permissions: _access);
  }

  @override
  Future<bool> hasPermission() async {
    if (!_supported) return false;
    await _configure();
    // Apple never says whether reading was allowed; a refusal simply gives no workouts.
    return await _health.hasPermissions(_types, permissions: _access) ?? _ios;
  }

  @override
  Future<List<HealthWorkout>> read(DateTime from, DateTime to) async {
    await _configure();
    final points = await _health.getHealthDataFromTypes(types: [HealthDataType.WORKOUT], startTime: from, endTime: to);
    return points.map(workoutFromPoint).whereType<HealthWorkout>().toList();
  }
}
