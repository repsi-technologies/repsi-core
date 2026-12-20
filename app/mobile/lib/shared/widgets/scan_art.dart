import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/repsi_palette.dart';

/// A small moving picture for "nobody has checked in yet": a QR code being scanned, then a tick.
/// Drawn in code so it stays sharp and weighs nothing. Plays twice, then rests on the tick.
class ScanArt extends StatefulWidget {
  final double size;
  const ScanArt({super.key, this.size = 72});

  @override
  State<ScanArt> createState() => _ScanArtState();
}

class _ScanArtState extends State<ScanArt> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 4400))..forward();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) _c.value = 1;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: CustomPaint(
          size: Size.square(widget.size),
          painter: _ScanPainter(_c, ink: context.palette.text, quiet: context.palette.borderStrong),
        ),
      );
}

class _ScanPainter extends CustomPainter {
  final Animation<double> t;
  final Color ink;
  final Color quiet;
  _ScanPainter(this.t, {required this.ink, required this.quiet}) : super(repaint: t);

  // 7x7 pattern that reads as a QR code at a glance.
  static const _rows = ['1110111', '1010101', '1110111', '0001000', '1110101', '1010010', '1110111'];

  @override
  void paint(Canvas canvas, Size size) {
    final pass = t.value >= 1 ? 1.0 : (t.value * 2) % 1.0;
    final scan = (pass / 0.6).clamp(0.0, 1.0);
    final tick = Curves.easeOutBack.transform(((pass - 0.62) / 0.2).clamp(0.0, 1.0));
    final inset = size.width * 0.14;
    final cell = (size.width - inset * 2) / 7;
    final lineY = inset + scan * (size.height - inset * 2);

    for (var y = 0; y < 7; y++) {
      for (var x = 0; x < 7; x++) {
        if (_rows[y][x] == '0') continue;
        final r = Rect.fromLTWH(inset + x * cell, inset + y * cell, cell - 1, cell - 1);
        canvas.drawRect(r, Paint()..color = r.top < lineY ? ink : quiet);
      }
    }

    final corner = Paint()
      ..color = AppColors.primary
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;
    final l = size.width * 0.16;
    for (final (o, dx, dy) in [
      (const Offset(2, 2), 1.0, 1.0),
      (Offset(size.width - 2, 2), -1.0, 1.0),
      (Offset(2, size.height - 2), 1.0, -1.0),
      (Offset(size.width - 2, size.height - 2), -1.0, -1.0),
    ]) {
      canvas.drawPath(
          Path()
            ..moveTo(o.dx + l * dx, o.dy)
            ..lineTo(o.dx, o.dy)
            ..lineTo(o.dx, o.dy + l * dy),
          corner);
    }
    if (scan < 1) {
      canvas.drawLine(Offset(4, lineY), Offset(size.width - 4, lineY), Paint()..color = AppColors.primary..strokeWidth = 2);
    }
    if (tick > 0) {
      final c = size.center(Offset.zero);
      final r = size.width * 0.24 * tick;
      canvas.drawCircle(c, r, Paint()..color = AppColors.success);
      canvas.drawPath(
          Path()
            ..moveTo(c.dx - r * 0.45, c.dy)
            ..lineTo(c.dx - r * 0.1, c.dy + r * 0.35)
            ..lineTo(c.dx + r * 0.5, c.dy - r * 0.35),
          Paint()
            ..color = Colors.white
            ..strokeWidth = r * 0.22
            ..strokeCap = StrokeCap.round
            ..style = PaintingStyle.stroke);
    }
  }

  @override
  bool shouldRepaint(_ScanPainter old) => old.ink != ink || old.quiet != quiet;
}

/// A number that counts up to its value when it first appears and glides when it changes.
class CountUp extends StatelessWidget {
  final double value;
  final String Function(double) format;
  final TextStyle style;
  const CountUp(this.value, {super.key, required this.format, required this.style});

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: still ? Duration.zero : const Duration(milliseconds: 600),
      curve: Curves.easeOutCubic,
      builder: (_, v, __) => Text(format(v), style: style),
    );
  }
}
