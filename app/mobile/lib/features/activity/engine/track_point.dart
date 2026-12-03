import 'dart:math' as math;

/// One location fix as the GPS reported it.
class TrackPoint {
  final double lat;
  final double lng;
  final DateTime time; // UTC
  final double accuracy; // horizontal, metres
  final double? altitude;
  final double? altitudeAccuracy;

  /// Speed the receiver measured (Doppler), m/s. Better than position deltas when present.
  final double? speed;

  const TrackPoint({
    required this.lat,
    required this.lng,
    required this.time,
    required this.accuracy,
    this.altitude,
    this.altitudeAccuracy,
    this.speed,
  });

  Map<String, Object?> toJson() => {
        'la': lat,
        'ln': lng,
        't': time.toUtc().millisecondsSinceEpoch,
        'a': accuracy,
        if (altitude != null) 'al': altitude,
        if (altitudeAccuracy != null) 'aa': altitudeAccuracy,
        if (speed != null) 's': speed,
      };

  factory TrackPoint.fromJson(Map<String, dynamic> j) => TrackPoint(
        lat: (j['la'] as num).toDouble(),
        lng: (j['ln'] as num).toDouble(),
        time: DateTime.fromMillisecondsSinceEpoch((j['t'] as num).toInt(), isUtc: true),
        accuracy: (j['a'] as num).toDouble(),
        altitude: (j['al'] as num?)?.toDouble(),
        altitudeAccuracy: (j['aa'] as num?)?.toDouble(),
        speed: (j['s'] as num?)?.toDouble(),
      );
}

/// Great-circle distance in metres.
double haversineMeters(double lat1, double lng1, double lat2, double lng2) {
  const r = 6371008.8;
  double rad(double d) => d * math.pi / 180.0;
  final dLat = rad(lat2 - lat1);
  final dLng = rad(lng2 - lng1);
  final a = math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.pow(math.sin(dLng / 2), 2);
  return 2 * r * math.asin(math.min(1.0, math.sqrt(a)));
}

double distanceBetween(TrackPoint a, TrackPoint b) => haversineMeters(a.lat, a.lng, b.lat, b.lng);
