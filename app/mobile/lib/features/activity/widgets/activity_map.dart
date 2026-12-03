import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../app/config/app_config.dart';
import '../../../app/theme/app_colors.dart';

/// Base map tiles for every activity map.
///
/// Production uses MapTiler (free tier, key via `--dart-define=MAPTILER_KEY`). Without a key the
/// app falls back to the public OSM servers, which is fine for development but not allowed for an
/// app's production traffic (OSM tile usage policy).
class ActivityTiles extends StatelessWidget {
  const ActivityTiles({super.key});

  @override
  Widget build(BuildContext context) {
    final key = AppConfig.mapTilerKey;
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (key.isNotEmpty) {
      final style = dark ? 'streets-v2-dark' : 'streets-v2';
      return TileLayer(
        urlTemplate: 'https://api.maptiler.com/maps/$style/256/{z}/{x}/{y}@2x.png?key=$key',
        userAgentPackageName: 'app.repsi.mobile',
        maxNativeZoom: 20,
      );
    }
    return TileLayer(
      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
      userAgentPackageName: 'app.repsi.mobile',
      maxNativeZoom: 19,
    );
  }
}

class ActivityAttribution extends StatelessWidget {
  const ActivityAttribution({super.key});

  /// Required by the tile licences. Shrinks and ellipsizes instead of overflowing on small
  /// phones or with large system text.
  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.bottomRight,
        child: Container(
          margin: const EdgeInsets.all(4),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.8), borderRadius: BorderRadius.circular(4)),
          child: Text(
            AppConfig.mapTilerKey.isNotEmpty ? '© MapTiler © OpenStreetMap' : '© OpenStreetMap contributors',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10, color: Color(0xFF374151)),
          ),
        ),
      );
}

/// A route with start (green) and finish (chequered) markers, fitted to the view.
class RouteMap extends StatelessWidget {
  const RouteMap({
    super.key,
    required this.segments,
    this.showEnds = true,
    this.current,
    this.interactive = true,
    this.mapController,
    this.follow = false,
  });

  final List<List<LatLng>> segments;
  final bool showEnds;
  final LatLng? current;
  final bool interactive;
  final MapController? mapController;
  final bool follow;

  @override
  Widget build(BuildContext context) {
    final all = [for (final s in segments) ...s];
    final center = current ?? (all.isNotEmpty ? all.last : const LatLng(12.9716, 77.5946));
    final fit = !follow && all.length >= 2
        ? CameraFit.coordinates(coordinates: all, padding: const EdgeInsets.all(36), maxZoom: 17)
        : null;
    return FlutterMap(
      mapController: mapController,
      options: MapOptions(
        initialCenter: center,
        initialZoom: 16,
        initialCameraFit: fit,
        interactionOptions: InteractionOptions(
          flags: interactive ? InteractiveFlag.all & ~InteractiveFlag.rotate : InteractiveFlag.none,
        ),
      ),
      children: [
        const ActivityTiles(),
        PolylineLayer(polylines: [
          for (final s in segments)
            if (s.length >= 2)
              Polyline(
                points: s,
                strokeWidth: 5,
                color: AppColors.primary,
                borderStrokeWidth: 1.5,
                borderColor: Colors.white,
              ),
        ]),
        MarkerLayer(markers: [
          if (showEnds && all.isNotEmpty)
            Marker(point: all.first, width: 18, height: 18, child: const _Dot(color: Color(0xFF16A34A))),
          if (showEnds && all.length >= 2 && current == null)
            Marker(point: all.last, width: 18, height: 18, child: const _Dot(color: Color(0xFF111827))),
          if (current != null)
            Marker(point: current!, width: 22, height: 22, child: const _Dot(color: Color(0xFF2563EB), pulse: true)),
        ]),
        const ActivityAttribution(),
      ],
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color, this.pulse = false});
  final Color color;
  final bool pulse;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: [
            BoxShadow(color: color.withValues(alpha: pulse ? 0.45 : 0.25), blurRadius: pulse ? 10 : 4, spreadRadius: pulse ? 3 : 0),
          ],
        ),
      );
}
