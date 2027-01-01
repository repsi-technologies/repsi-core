import '../engine/efforts.dart';
import '../engine/polyline_codec.dart';
import '../recording/activity_recorder.dart';

/// What the user chose on the summary screen.
class ActivityDetails {
  final String title;
  final String? notes;
  final double? weightKg;
  final String? shoeId;

  const ActivityDetails({
    required this.title,
    this.notes,
    this.weightKg,
    this.shoeId,
  });
}

String defaultActivityTitle(FinishedRecording r) {
  final local = r.startedAt.toLocal();
  final part = local.hour < 5
      ? 'Night'
      : local.hour < 12
          ? 'Morning'
          : local.hour < 17
              ? 'Afternoon'
              : local.hour < 21
                  ? 'Evening'
                  : 'Night';
  final type = r.plan.type == null ? '' : '${r.plan.type!.label.toLowerCase()} ';
  return '$part $type${r.kind.label.toLowerCase()}';
}

/// The `POST /personal/activities` body for a finished recording. All numbers come from the
/// recorded track; the server re-validates the stream and derives the map line itself.
Map<String, dynamic> buildActivityPayload(FinishedRecording r, ActivityDetails d) {
  final t = r.track;
  final points = t.allPoints;
  final splits = computeSplits(t.samples);
  final fullSplits = splits.where((s) => s.distance >= 999).toList();
  final efforts = computeBestEfforts(r.kind, t.samples);
  final hasRoute = r.kind.usesGps && points.length >= 2;
  final moving = r.kind.usesGps ? t.movingSeconds.round() : r.elapsedSeconds;
  final distance = hasRoute ? t.distance : null;

  var lastT = 0;
  final times = <int>[];
  for (final p in points) {
    // Seconds since start, never decreasing (rounding can't make it go back).
    final s = p.time.difference(r.startedAt).inSeconds;
    lastT = s < lastT ? lastT : (s < 0 ? 0 : s);
    times.add(lastT);
  }

  return {
    'activity_type': r.kind.apiType,
    if (r.kind.apiSessionType != null) 'session_type': r.kind.apiSessionType,
    'title': d.title.trim().isEmpty ? defaultActivityTitle(r) : d.title.trim(),
    'started_at': r.startedAt.toUtc().toIso8601String(),
    'completed_at': r.finishedAt.toUtc().toIso8601String(),
    'duration_seconds': r.elapsedSeconds,
    'moving_seconds': moving,
    if (distance != null) 'distance_meters': double.parse(distance.toStringAsFixed(1)),
    if (t.avgPaceSecPerKm != null && hasRoute) 'avg_pace_sec_per_km': t.avgPaceSecPerKm,
    if (hasRoute && t.avgSpeed > 0) 'avg_speed_kmh': double.parse((t.avgSpeed * 3.6).toStringAsFixed(2)),
    if (hasRoute && t.maxSpeed > 0) 'max_speed_kmh': double.parse((t.maxSpeed * 3.6).toStringAsFixed(2)),
    if (fullSplits.isNotEmpty)
      'best_pace_sec_per_km': fullSplits.map((s) => s.paceSecPerKm).reduce((a, b) => a < b ? a : b),
    if (hasRoute) 'elevation_gain_m': double.parse(t.elevationGain.toStringAsFixed(1)),
    if (moving > 0) 'calories_kcal': double.parse(t.calories(weightKg: d.weightKg).toStringAsFixed(0)),
    if (d.notes != null && d.notes!.trim().isNotEmpty) 'notes': d.notes!.trim(),
    // Activities are never shown to anyone else, so there is nothing for the person to choose.
    'visibility': 'private',
    'is_private': true,
    'source': r.kind.usesGps ? 'gps' : 'manual',
    'client_ref': r.clientRef,
    if (d.shoeId != null) 'shoe_id': d.shoeId,
    if (r.plan.goalMeters != null || r.plan.type != null)
      'metadata': {
        if (r.plan.goalMeters != null) 'goal_m': r.plan.goalMeters,
        if (r.plan.type != null) 'run_type': r.plan.type!.name,
      },
    if (splits.isNotEmpty)
      'splits': [
        for (final s in splits)
          {
            'index': s.index,
            'distance_m': double.parse(s.distance.toStringAsFixed(1)),
            'seconds': double.parse(s.seconds.toStringAsFixed(1)),
            if (s.elevationDelta != null) 'elevation_delta_m': double.parse(s.elevationDelta!.toStringAsFixed(1)),
          },
      ],
    if (efforts.isNotEmpty) 'best_efforts': efforts,
    if (hasRoute)
      'stream': {
        'polyline': encodePolyline(points.map(pairOf)),
        'times': times,
        if (points.any((p) => p.altitude != null))
          'altitudes': [for (final p in points) p.altitude == null ? null : double.parse(p.altitude!.toStringAsFixed(1))],
      },
  };
}
