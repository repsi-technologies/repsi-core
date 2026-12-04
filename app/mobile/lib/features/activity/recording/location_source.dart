import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../engine/track_point.dart';

enum LocationAccess { granted, denied, deniedForever, serviceOff }

/// Where fixes come from. The recorder only sees [TrackPoint]s, so tests feed a fake.
abstract class LocationSource {
  Future<LocationAccess> ensureAccess();

  /// Continuous fixes. [rawGps] asks Android for the satellite receiver directly instead of
  /// Google's fused provider; the recorder alternates between the two when one goes quiet.
  Stream<TrackPoint> positions({bool rawGps = false});

  /// One fresh high-accuracy fix, used when the stream stalls. Null on timeout.
  Future<TrackPoint?> currentFix();
  Future<void> openSettings(LocationAccess access);

  /// A fast first position (cached last-known, then a quick network/GPS fix) so the map can
  /// centre on the user right away. Never added to a track. Null when nothing is available.
  Stream<TrackPoint> quickFixes();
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

  @override
  Stream<TrackPoint> quickFixes() async* {
    if (!kIsWeb) {
      try {
        final last = await Geolocator.getLastKnownPosition();
        if (last != null) yield _toPoint(last, stale: true);
      } catch (_) {/* not supported */}
    }
    try {
      // Medium accuracy uses Wi-Fi/cell too: answers in a second or two, even indoors.
      final quick = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium, timeLimit: Duration(seconds: 8)),
      );
      yield _toPoint(quick);
    } catch (_) {/* timeout or no provider: the main stream keeps going */}
  }

  TrackPoint _toPoint(Position p, {bool stale = false}) => TrackPoint(
        lat: p.latitude,
        lng: p.longitude,
        time: p.timestamp.toUtc(),
        // A cached fix may be far from here now: never let it count as "GPS ready".
        accuracy: stale ? 9999 : p.accuracy,
      );

  @override
  Future<TrackPoint?> currentFix() async {
    try {
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.best, timeLimit: Duration(seconds: 6)),
      );
      return _fromPosition(p);
    } catch (_) {
      return null;
    }
  }

  LocationSettings _settings(bool rawGps) {
    if (kIsWeb) return const LocationSettings(accuracy: LocationAccuracy.best);
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return AndroidSettings(
          accuracy: LocationAccuracy.bestForNavigation,
          distanceFilter: 0,
          intervalDuration: const Duration(seconds: 1),
          forceLocationManager: rawGps,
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
  Stream<TrackPoint> positions({bool rawGps = false}) =>
      Geolocator.getPositionStream(locationSettings: _settings(rawGps)).map(_fromPosition);

  TrackPoint _fromPosition(Position p) => TrackPoint(
          lat: p.latitude,
          lng: p.longitude,
          time: p.timestamp.toUtc(),
          accuracy: p.accuracy,
          altitude: p.altitude == 0 ? null : p.altitude,
          altitudeAccuracy: p.altitudeAccuracy > 0 ? p.altitudeAccuracy : null,
        speed: p.speed >= 0 && p.speedAccuracy > 0 && p.speedAccuracy < 2 ? p.speed : null,
      );
}
