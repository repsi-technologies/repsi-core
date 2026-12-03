import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../engine/track_point.dart';

enum LocationAccess { granted, denied, deniedForever, serviceOff }

/// Where fixes come from. The recorder only sees [TrackPoint]s, so tests feed a fake.
abstract class LocationSource {
  Future<LocationAccess> ensureAccess();
  Stream<TrackPoint> positions();
  Future<void> openSettings(LocationAccess access);
}

/// Real GPS through geolocator.
///
/// Android: the stream runs inside geolocator's foreground service (ongoing notification), so
/// it keeps delivering with the screen off or the app in the background.
/// iOS: needs `UIBackgroundModes: location` + "when in use" permission; the blue status-bar pill
/// shows while recording in the background.
class GeolocatorLocationSource implements LocationSource {
  const GeolocatorLocationSource();

  @override
  Future<LocationAccess> ensureAccess() async {
    if (!await Geolocator.isLocationServiceEnabled()) return LocationAccess.serviceOff;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    return switch (permission) {
      LocationPermission.always || LocationPermission.whileInUse => LocationAccess.granted,
      LocationPermission.deniedForever => LocationAccess.deniedForever,
      _ => LocationAccess.denied,
    };
  }

  @override
  Future<void> openSettings(LocationAccess access) async {
    if (access == LocationAccess.serviceOff) {
      await Geolocator.openLocationSettings();
    } else {
      await Geolocator.openAppSettings();
    }
  }

  LocationSettings _settings() {
    if (kIsWeb) return const LocationSettings(accuracy: LocationAccuracy.best);
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return AndroidSettings(
          accuracy: LocationAccuracy.bestForNavigation,
          distanceFilter: 0,
          intervalDuration: const Duration(seconds: 1),
          foregroundNotificationConfig: const ForegroundNotificationConfig(
            notificationTitle: 'Recording your activity',
            notificationText: 'REPSI is tracking your route. Open the app to pause or finish.',
            notificationChannelName: 'Activity recording',
            enableWakeLock: true,
            setOngoing: true,
          ),
        );
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
        return AppleSettings(
          accuracy: LocationAccuracy.bestForNavigation,
          activityType: ActivityType.fitness,
          distanceFilter: 0,
          pauseLocationUpdatesAutomatically: false,
          showBackgroundLocationIndicator: true,
          allowBackgroundLocationUpdates: true,
        );
      default:
        return const LocationSettings(accuracy: LocationAccuracy.best);
    }
  }

  @override
  Stream<TrackPoint> positions() => Geolocator.getPositionStream(locationSettings: _settings()).map(
        (p) => TrackPoint(
          lat: p.latitude,
          lng: p.longitude,
          time: p.timestamp.toUtc(),
          accuracy: p.accuracy,
          altitude: p.altitude == 0 ? null : p.altitude,
          altitudeAccuracy: p.altitudeAccuracy > 0 ? p.altitudeAccuracy : null,
          speed: p.speed >= 0 && p.speedAccuracy > 0 && p.speedAccuracy < 2 ? p.speed : null,
        ),
      );
}
