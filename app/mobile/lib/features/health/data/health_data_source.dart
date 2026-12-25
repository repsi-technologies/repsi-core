import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;

import 'package:health/health.dart';

import 'health_models.dart';

/// Reads daily activity from the phone. Abstract so the sync logic can be tested without a device.
abstract class HealthDataSource {
  Future<HealthAvailability> availability();
  Future<bool> hasPermission();
  Future<bool> requestPermission();

  /// Daily totals, newest last. Days the phone has no data for are left out, never sent as 0.
  Future<List<DailyActivity>> readDays(int days);

  /// Steps the phone counted between two times, or null when it has none. Never estimated.
  Future<int?> stepsBetween(DateTime start, DateTime end);

  /// Which phone store this is, as the server names it.
  String get sourceKey;
  Future<void> openInstall();
  Future<void> revoke();
}

/// Health Connect on Android, Apple Health on iPhone. Google Fit's own API is deprecated; Fit and
/// most fitness apps write into Health Connect, so reading it covers Google Fit data too.
class PhoneHealthDataSource implements HealthDataSource {
  final Health _health = Health();
  bool _configured = false;

  static bool get _ios => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  static HealthDataType get _distance => _ios ? HealthDataType.DISTANCE_WALKING_RUNNING : HealthDataType.DISTANCE_DELTA;
  static List<HealthDataType> get _types => [HealthDataType.STEPS, _distance, HealthDataType.ACTIVE_ENERGY_BURNED];
  static List<HealthDataAccess> get _access => List.filled(_types.length, HealthDataAccess.READ);

  @override
  String get sourceKey => _ios ? 'apple_health' : 'health_connect';

  Future<void> _configure() async {
    if (_configured) return;
    await _health.configure();
    _configured = true;
  }

  @override
  Future<HealthAvailability> availability() async {
    // A browser can't read the phone's health store.
    if (_ios) return HealthAvailability.available;
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return HealthAvailability.unsupported;
    await _configure();
    switch (await _health.getHealthConnectSdkStatus()) {
      case HealthConnectSdkStatus.sdkAvailable:
        return HealthAvailability.available;
      case HealthConnectSdkStatus.sdkUnavailableProviderUpdateRequired:
        return HealthAvailability.updateRequired;
      case HealthConnectSdkStatus.sdkUnavailable:
        return HealthAvailability.notInstalled;
      default:
        return HealthAvailability.unsupported;
    }
  }

  @override
  Future<bool> hasPermission() async {
    await _configure();
    final granted = await _health.hasPermissions(_types, permissions: _access);
    // Apple never says whether reading was allowed (it answers null). We only get here after the
    // user connected, so read anyway: a refusal simply gives no data.
    return granted ?? _ios;
  }

  @override
  Future<bool> requestPermission() async {
    await _configure();
    return _health.requestAuthorization(_types, permissions: _access);
  }

  @override
  Future<void> openInstall() async {
    if (_ios) return;
    await _configure();
    await _health.installHealthConnect();
  }

  @override
  Future<void> revoke() async {
    if (_ios) return; // Apple only lets the user do this, in the Health app
    await _configure();
    await _health.revokePermissions();
  }

  @override
  Future<int?> stepsBetween(DateTime start, DateTime end) async {
    await _configure();
    final steps = await _health.getTotalStepsInInterval(start, end);
    return steps == null || steps <= 0 ? null : steps;
  }

  @override
  Future<List<DailyActivity>> readDays(int days) async {
    await _configure();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final result = <DailyActivity>[];
    for (var i = days - 1; i >= 0; i--) {
      final start = today.subtract(Duration(days: i));
      final end = i == 0 ? now : start.add(const Duration(days: 1));
      final steps = await _health.getTotalStepsInInterval(start, end) ?? 0;
      final points = await _health.getHealthDataFromTypes(
        types: [_distance, HealthDataType.ACTIVE_ENERGY_BURNED],
        startTime: start,
        endTime: end,
      );
      var distance = 0.0;
      var calories = 0.0;
      for (final p in points) {
        final value = p.value;
        if (value is! NumericHealthValue) continue;
        if (p.type == _distance) {
          distance += value.numericValue.toDouble();
        }
        if (p.type == HealthDataType.ACTIVE_ENERGY_BURNED) {
          calories += value.numericValue.toDouble();
        }
      }
      if (steps == 0 && distance == 0 && calories == 0) continue;
      result.add(DailyActivity(
          day: start,
          steps: steps,
          distanceMeters: distance,
          activeCalories: calories));
    }
    return result;
  }
}
