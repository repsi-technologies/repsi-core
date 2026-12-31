import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/repsi_palette.dart';
import '../engine/polyline_codec.dart';
import '../../../app/theme/app_spacing.dart';

/// The route's shape drawn from the summary polyline: no map tiles, so a list of 50 activities
/// costs no network and scrolls smoothly.
class RouteThumbnail extends StatelessWidget {
  const RouteThumbnail({super.key, required this.polyline, this.size = 64, this.icon});

  final String? polyline;
  final double size;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    List<LatLngPair> pts = const [];
    if (polyline != null && polyline!.isNotEmpty) {
      try {
        pts = decodePolyline(polyline!);
      } catch (_) {}
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: palette.surfaceSubtle,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(color: palette.borderLight),
      ),
      child: pts.length >= 2
          ? CustomPaint(painter: RoutePainter(pts, AppColors.primary))
          : Icon(icon ?? Icons.fitness_center, color: palette.textMuted, size: size * 0.4),
    );
  }
}

class RoutePainter extends CustomPainter {
  RoutePainter(this.pts, this.color, {this.strokeWidth = 2.2, this.shadow = false});
  final double strokeWidth;
  final bool shadow;
  final List<LatLngPair> pts;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // Equirectangular projection around the route's mid-latitude, fitted with padding.
    final midLat = pts.map((p) => p.lat).reduce((a, b) => a + b) / pts.length;
    final kx = math.cos(midLat * math.pi / 180);
    final xs = [for (final p in pts) p.lng * kx];
    final ys = [for (final p in pts) -p.lat];
    final minX = xs.reduce(math.min), maxX = xs.reduce(math.max);
    final minY = ys.reduce(math.min), maxY = ys.reduce(math.max);
    final w = maxX - minX, h = maxY - minY;
    const pad = 8.0;
    final scale = math.min(
      (size.width - pad * 2) / (w == 0 ? 1e-9 : w),
      (size.height - pad * 2) / (h == 0 ? 1e-9 : h),
    );
    final ox = (size.width - w * scale) / 2, oy = (size.height - h * scale) / 2;
    final path = Path();
    for (var i = 0; i < pts.length; i++) {
      final x = ox + (xs[i] - minX) * scale, y = oy + (ys[i] - minY) * scale;
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    if (shadow) {
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0x66000000)
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth + 2
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(RoutePainter old) => old.pts != pts;
}
