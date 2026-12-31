import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';

/// Amounts to choose by sight: "Medium katori", "2 idlis", "Palm size". The server decides which
/// fit a food (see food_portions.py); this only draws them.
class PortionPicker extends StatelessWidget {
  const PortionPicker({super.key, required this.food, required this.servings, required this.onChanged});

  final Map<String, dynamic> food;
  final double servings;
  final void Function(Map<String, dynamic> portion) onChanged;

  static List<Map<String, dynamic>> of(Map<String, dynamic> food) =>
      [for (final p in food['portions'] as List? ?? const []) if (p is Map) Map<String, dynamic>.from(p)];

  @override
  Widget build(BuildContext context) {
    final portions = of(food);
    return LayoutBuilder(builder: (context, box) {
      const gap = 8.0;
      // Two rows once the text is large, so no label is squeezed.
      final large = MediaQuery.textScalerOf(context).scale(14) > 18;
      final columns = large ? 2 : portions.length;
      final width = (box.maxWidth - gap * (columns - 1)) / columns;
      return Wrap(spacing: gap, runSpacing: gap, children: [
        for (final p in portions) SizedBox(width: width.floorToDouble(), child: _tile(context, p)),
      ]);
    });
  }

  Widget _tile(BuildContext context, Map<String, dynamic> portion) {
    final p = context.palette;
    final value = (portion['servings'] as num).toDouble();
    final selected = (value - servings).abs() < 0.005;
    final kcal = ((food['calories'] as num? ?? 0) * value).round();
    final grams = (portion['grams'] as num).toDouble();
    final amount = '${grams < 10 ? grams.toStringAsFixed(grams == grams.roundToDouble() ? 0 : 1) : grams.round()} ${portion['liquid'] == true ? 'ml' : 'g'}';
    return Semantics(
      button: true,
      selected: selected,
      label: '${portion['label']}, $amount, $kcal kcal',
      excludeSemantics: true,
      child: Material(
        color: selected ? p.primarySoft : p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          side: BorderSide(color: selected ? AppColors.primary : p.border, width: selected ? 2 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          onTap: () => onChanged(portion),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(
                height: 46,
                width: double.infinity,
                child: CustomPaint(
                  painter: PortionPainter(
                    shape: portion['shape']?.toString() ?? 'plate',
                    size: (portion['size'] as num? ?? 1).toDouble(),
                    count: (portion['count'] as num? ?? 1).toDouble(),
                    line: p.text,
                    fill: AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              SizedBox(
                height: MediaQuery.textScalerOf(context).scale(12) * 2.7,
                child: Center(
                  child: Text(portion['label'].toString(),
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.caption.copyWith(color: p.text, fontWeight: FontWeight.w700, height: 1.2)),
                ),
              ),
              Text(amount, style: AppTypography.caption.copyWith(color: p.textSecondary, fontSize: 11)),
              Text('$kcal kcal', maxLines: 1, style: AppTypography.caption.copyWith(color: p.primaryDark, fontWeight: FontWeight.w700, fontSize: 11)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Simple line drawings, drawn to scale with each other so small and large look small and large.
class PortionPainter extends CustomPainter {
  const PortionPainter({required this.shape, required this.size, required this.count, required this.line, required this.fill});
  final String shape;
  final double size;
  final double count;
  final Color line;
  final Color fill;

  @override
  void paint(Canvas canvas, Size box) {
    final stroke = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final food = Paint()..color = fill;
    final cx = box.width / 2, bottom = box.height - 2;
    switch (shape) {
      case 'katori':
        final w = 50 * size, h = 26 * size;
        final top = bottom - h;
        canvas.drawArc(Rect.fromCenter(center: Offset(cx, top), width: w * .84, height: h * .7), 3.1416, 3.1416, true, food);
        canvas.drawPath(
          Path()
            ..moveTo(cx - w / 2, top)
            ..lineTo(cx + w / 2, top)
            ..cubicTo(cx + w * .46, bottom - 2, cx + w * .24, bottom, cx + w * .18, bottom)
            ..lineTo(cx - w * .18, bottom)
            ..cubicTo(cx - w * .24, bottom, cx - w * .46, bottom - 2, cx - w / 2, top)
            ..close(),
          stroke,
        );
      case 'glass' || 'cup':
        final cup = shape == 'cup';
        final w = (cup ? 30 : 24) * size, h = (cup ? 28 : 42) * size, top = bottom - h;
        Path side(double from) => Path()
          ..moveTo(cx - w / 2 + (from - top) / h * w * .12, from)
          ..lineTo(cx + w / 2 - (from - top) / h * w * .12, from)
          ..lineTo(cx + w * .38, bottom)
          ..lineTo(cx - w * .38, bottom)
          ..close();
        // A half measure is drawn half full.
        final level = top + h * (count < 1 ? .55 : .18);
        canvas.drawPath(side(level), food);
        canvas.drawPath(side(top), stroke);
        if (cup) canvas.drawArc(Rect.fromCenter(center: Offset(cx + w * .5, top + h * .42), width: w * .5, height: h * .5), -1.4, 2.8, false, stroke);
      case 'spoon':
        final r = 11 * size;
        final c = Offset(cx - 14, box.height / 2);
        canvas.drawOval(Rect.fromCenter(center: c, width: r * 2.4, height: r * 1.7), food);
        canvas.drawOval(Rect.fromCenter(center: c, width: r * 2.4, height: r * 1.7), stroke);
        canvas.drawLine(c.translate(r * 1.2, 0), Offset(cx + 26, box.height / 2), stroke);
      case 'palm':
        // The piece of food against an open hand.
        final w = 26.0, top = box.height * .42;
        final hand = Path()
          ..addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(cx - w / 2, top, w, bottom - top), const Radius.circular(9)));
        for (var i = 0; i < 4; i++) {
          hand.addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(cx - w / 2 + i * 6.7, top - (i == 0 || i == 3 ? 13 : 17), 5.6, 20), const Radius.circular(3)));
        }
        hand.addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(cx + w / 2 - 2, top + 6, 11, 6), const Radius.circular(3)));
        canvas.drawPath(hand, Paint()..color = line.withValues(alpha: .22));
        final h = size >= 1 ? bottom - top + 14 : (bottom - top) * (size < .7 ? .5 : .92);
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(cx - w * .42, bottom - h - 1, w * .84, h), const Radius.circular(7)), food);
      case 'piece':
        _pieces(canvas, box, food, stroke);
      default:
        final r = 21 * size, c = Offset(cx, box.height / 2);
        final inside = Rect.fromCircle(center: c, radius: r * .68);
        if (count < 1) {
          canvas.drawArc(inside, 1.5708, 3.1416, true, food);
        } else {
          canvas.drawCircle(c, r * .68, food);
        }
        canvas.drawCircle(c, r, stroke);
    }
  }

  void _pieces(Canvas canvas, Size box, Paint food, Paint stroke) {
    final n = count.ceil().clamp(1, 20);
    final perRow = n <= 3 ? n : n == 4 ? 2 : n <= 8 ? 4 : 5;
    final rows = (n / perRow).ceil();
    final cell = [(box.width - 6) / perRow, (box.height - 2) / rows, 24.0].reduce((a, b) => a < b ? a : b);
    final r = cell * .42;
    for (var i = 0; i < n; i++) {
      final row = i ~/ perRow, inRow = row == rows - 1 ? n - perRow * (rows - 1) : perRow;
      final c = Offset(box.width / 2 + (i % perRow - (inRow - 1) / 2) * cell, box.height / 2 + (row - (rows - 1) / 2) * cell);
      if (count < 1) {
        canvas.drawArc(Rect.fromCircle(center: c, radius: r), 1.5708, 3.1416, true, food);
      } else {
        canvas.drawCircle(c, r, food);
      }
      if (n <= 4) canvas.drawCircle(c, r, stroke);
    }
  }

  @override
  bool shouldRepaint(PortionPainter old) => old.shape != shape || old.size != size || old.count != count || old.line != line || old.fill != fill;
}
