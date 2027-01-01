import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../data/admin_client.dart';
import 'admin_kit.dart';

/// Values on the left of a chart: short, whole where the numbers are whole.
String _axis(double v) => NumberFormat.compact(locale: 'en_IN').format(v);

/// A round number at or above the highest value, and the step between grid lines.
(double top, double step) _scale(Iterable<double> values) {
  final high = values.fold<double>(0, math.max);
  if (high <= 0) return (4, 1);
  final raw = high / 4;
  final unit = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
  final step = [1, 2, 2.5, 5, 10].map((m) => m * unit).firstWhere((s) => s >= raw * 0.999);
  final whole = high >= 4 ? step : (high == high.roundToDouble() ? 1.0 : step);
  return ((high / whole).ceil() * whole, whole);
}

String _day(String iso) {
  final d = DateTime.tryParse(iso.length == 7 ? '$iso-01' : iso);
  return d == null ? iso : DateFormat(iso.length == 7 ? 'MMM' : 'd MMM').format(d);
}

/// One line over days.
class AdminTrend extends StatelessWidget {
  const AdminTrend(this.data, {super.key, this.y = 'value', this.x = 'date', required this.name, this.color, this.format});
  final List<Json> data;
  final String x;
  final String y;

  /// What the line counts, for the tooltip and screen readers.
  final String name;
  final Color? color;
  final String Function(num)? format;

  @override
  Widget build(BuildContext context) {
    if (data.isEmpty) return const AdminEmpty('No data in these dates');
    final p = context.palette;
    final line = color ?? AppColors.primary;
    final show = format ?? (num v) => fmtNum(v);
    final points = [for (final (i, d) in data.indexed) FlSpot(i.toDouble(), asNum(d[y]).toDouble())];
    final (top, step) = _scale(points.map((s) => s.y));
    final label = AppTypography.caption.copyWith(fontSize: 11, color: p.textMuted);
    return Semantics(
      label: '$name per day. Highest ${show(points.map((s) => s.y).reduce(math.max))}, latest ${show(points.last.y)}.',
      child: SizedBox(
        height: 200,
        child: LayoutBuilder(builder: (context, box) {
          final every = math.max(1, (data.length / math.max(2, box.maxWidth / 80)).ceil());
          return LineChart(
            duration: Duration.zero,
            LineChartData(
              minY: 0,
              maxY: top,
              gridData: FlGridData(
                  drawVerticalLine: false, horizontalInterval: step, getDrawingHorizontalLine: (_) => FlLine(color: p.borderLight, strokeWidth: 1)),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: AxisTitles(
                    sideTitles: SideTitles(showTitles: true, reservedSize: 40, interval: step, getTitlesWidget: (v, _) => Text(_axis(v), style: label))),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 24,
                    interval: 1,
                    getTitlesWidget: (v, _) {
                      final i = v.round();
                      if (i < 0 || i >= data.length || i % every != 0 || v != i) return const SizedBox();
                      return Padding(padding: const EdgeInsets.only(top: 6), child: Text(_day('${data[i][x]}'), style: label));
                    },
                  ),
                ),
              ),
              lineTouchData: LineTouchData(
                touchTooltipData: LineTouchTooltipData(
                  fitInsideHorizontally: true,
                  fitInsideVertically: true,
                  getTooltipColor: (_) => AppColors.ink,
                  getTooltipItems: (spots) => [
                    for (final s in spots)
                      LineTooltipItem('${_day('${data[s.x.round()][x]}')}\n', AppTypography.caption.copyWith(color: AppColors.inkTextSecondary), children: [
                        TextSpan(text: '$name ${show(s.y)}', style: AppTypography.caption.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
                      ]),
                  ],
                ),
              ),
              lineBarsData: [
                LineChartBarData(
                  spots: points,
                  color: line,
                  barWidth: 2,
                  isStrokeCapRound: true,
                  dotData: FlDotData(show: data.length == 1),
                  belowBarData: BarAreaData(show: true, color: line.withValues(alpha: 0.10)),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }
}

/// Bars for a handful of groups (months, features). Long names read across, so those bars lie down.
class AdminBars extends StatelessWidget {
  const AdminBars(this.data, {super.key, required this.x, required this.y, this.format});
  final List<Json> data;
  final String x;
  final String y;
  final String Function(num)? format;

  @override
  Widget build(BuildContext context) {
    if (data.isEmpty) return const AdminEmpty('No data in these dates');
    final p = context.palette;
    final show = format ?? (num v) => fmtNum(v);
    final high = data.map((d) => asNum(d[y]).toDouble()).fold<double>(0, math.max);
    return Column(children: [
      for (final d in data)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            SizedBox(
                width: 104,
                child: Text(RegExp(r'^\d{4}-\d\d$').hasMatch('${d[x]}') ? DateFormat('MMM y').format(DateTime.parse('${d[x]}-01')) : words(d[x]),
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.caption.copyWith(color: p.textSecondary))),
            const SizedBox(width: 8),
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: high <= 0 ? 0.004 : math.max(0.004, asNum(d[y]) / high),
                  child: Container(
                      height: 16,
                      decoration:
                          const BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.horizontal(right: Radius.circular(4)))),
                ),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 76,
              child: Text(show(asNum(d[y])),
                  textAlign: TextAlign.right,
                  style: AppTypography.caption.copyWith(color: p.text, fontWeight: FontWeight.w600, fontFeatures: const [FontFeature.tabularFigures()])),
            ),
          ]),
        ),
    ]);
  }
}
