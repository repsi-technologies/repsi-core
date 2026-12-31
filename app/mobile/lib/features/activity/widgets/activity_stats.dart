import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import 'activity_format.dart';
import 'pace_insights.dart';

/// Activities are private: no other person, and no gym, can open them.
class OnlyYouNote extends StatelessWidget {
  const OnlyYouNote({super.key});

  @override
  Widget build(BuildContext context) {
    final color = context.palette.textSecondary;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(padding: const EdgeInsets.only(top: 2), child: Icon(LucideIcons.lock, size: 14, color: color)),
        const SizedBox(width: 8),
        Expanded(
          child: Text('Private to you. Other people and your gym can\'t see this activity.',
              style: AppTypography.caption.copyWith(color: color)),
        ),
      ],
    );
  }
}

class StatItem {
  final String label;
  final String value;
  final String? unit;
  const StatItem(this.label, this.value, [this.unit]);
}

/// Two-column (three on wide screens) grid of activity numbers.
class StatGrid extends StatelessWidget {
  const StatGrid({super.key, required this.items});
  final List<StatItem> items;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth > 520 ? 3 : 2;
      final w = (c.maxWidth - (cols - 1) * 1) / cols;
      return Wrap(
        children: [
          for (final it in items)
            SizedBox(
              width: w,
              child: Semantics(
                label: '${it.label} ${it.value} ${it.unit ?? ''}',
                excludeSemantics: true,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(it.label, style: AppTypography.caption.copyWith(color: palette.textMuted)),
                      const SizedBox(height: 2),
                      Text.rich(
                        TextSpan(children: [
                          TextSpan(
                            text: it.value,
                            style: AppTypography.heading.copyWith(fontSize: 22, fontWeight: FontWeight.w700, color: palette.text, fontFeatures: const [FontFeature.tabularFigures()]),
                          ),
                          if (it.unit != null)
                            TextSpan(text: ' ${it.unit}', style: AppTypography.caption.copyWith(color: palette.textSecondary)),
                        ]),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
    });
  }
}

class SplitRow {
  final int index;
  final double distance;
  final double seconds;
  final double? elevationDelta;
  const SplitRow(this.index, this.distance, this.seconds, this.elevationDelta);

  int get pace => distance > 0 ? (seconds / distance * 1000).round() : 0;

  static SplitRow fromJson(Map<String, dynamic> j) => SplitRow(
        (j['index'] as num).toInt(),
        (j['distance_m'] as num).toDouble(),
        (j['seconds'] as num).toDouble(),
        (j['elevation_delta_m'] as num?)?.toDouble(),
      );
}

/// Per-km table with a coloured bar per split: orange and longer is fast, blue and shorter is slow.
/// [before] holds the same kilometres from the last time on this route.
class SplitsTable extends StatelessWidget {
  const SplitsTable({super.key, required this.splits, this.showPace = true, this.before = const []});
  final List<SplitRow> splits;
  final List<SplitRow> before;
  final bool showPace;

  @override
  Widget build(BuildContext context) {
    if (splits.isEmpty) return const SizedBox.shrink();
    final palette = context.palette;
    final full = splits.where((s) => s.distance >= 999).toList();
    final fastest = full.isEmpty ? null : full.map((s) => s.pace).reduce((a, b) => a < b ? a : b);
    final slowest = splits.map((s) => s.pace).reduce((a, b) => a > b ? a : b);
    final last = {for (final s in before) if (s.distance >= 999 && s.pace > 0) s.index: s.pace};
    final compare = showPace && last.isNotEmpty;
    final head = AppTypography.caption.copyWith(color: palette.textMuted, fontWeight: FontWeight.w600);

    return Column(
      children: [
        Row(children: [
          SizedBox(width: 36, child: Text('KM', style: head)),
          SizedBox(width: 64, child: Text(showPace ? 'PACE' : 'KM/H', style: head)),
          const Expanded(child: SizedBox()),
          if (compare) SizedBox(width: 60, child: Text('LAST', style: head, textAlign: TextAlign.right)),
          SizedBox(width: 56, child: Text('ELEV', style: head, textAlign: TextAlign.right)),
        ]),
        const SizedBox(height: 6),
        for (final s in splits)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(children: [
              SizedBox(
                width: 36,
                child: Text(s.distance >= 999 ? '${s.index}' : (s.distance / 1000).toStringAsFixed(1),
                    style: AppTypography.body.copyWith(fontSize: 14, color: palette.text)),
              ),
              SizedBox(
                width: 64,
                child: Text(
                  showPace ? formatPace(s.pace) : formatKmh(s.seconds > 0 ? s.distance / s.seconds : 0),
                  style: AppTypography.body.copyWith(
                    fontSize: 14,
                    fontWeight: s.pace == fastest ? FontWeight.w700 : FontWeight.w500,
                    color: palette.text,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: paceBarWidth(s.pace, fastest ?? s.pace, slowest),
                    child: Container(
                      height: 10,
                      decoration: BoxDecoration(
                        color: paceColor(s.pace, fastest ?? s.pace, slowest),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ),
              ),
              if (compare) SizedBox(width: 60, child: _change(context, s, last[s.index])),
              SizedBox(
                width: 56,
                child: Text(
                  s.elevationDelta == null ? '–' : '${s.elevationDelta! >= 0 ? '+' : ''}${s.elevationDelta!.round()} m',
                  textAlign: TextAlign.right,
                  style: AppTypography.caption.copyWith(color: palette.textSecondary),
                ),
              ),
            ]),
          ),
      ],
    );
  }
}

/// Seconds gained (−) or lost (+) on this kilometre since last time.
Widget _change(BuildContext context, SplitRow s, int? before) {
  final d = before == null || s.distance < 999 ? null : s.pace - before;
  return Text(
    d == null ? '–' : d == 0 ? '0 s' : '${d < 0 ? '−' : '+'}${d.abs()} s',
    semanticsLabel: d == null ? 'No earlier time' : '${d.abs()} seconds ${d <= 0 ? 'faster' : 'slower'} than last time',
    textAlign: TextAlign.right,
    style: AppTypography.caption.copyWith(
      color: d != null && d < 0 ? context.palette.success : context.palette.textSecondary,
      fontWeight: d != null && d < 0 ? FontWeight.w700 : null,
    ),
  );
}

/// (cumulative metres, cumulative seconds, altitude) along the route.
typedef RoutePoint = ({double distance, double seconds, double? altitude});

/// Pace (or speed) over distance, smoothed over ~200 m windows so GPS noise doesn't spike it.
class PaceChart extends StatelessWidget {
  const PaceChart({super.key, required this.points, this.showPace = true});
  final List<RoutePoint> points;
  final bool showPace;

  List<FlSpot> _spots() {
    if (points.length < 2) return const [];
    final total = points.last.distance;
    if (total < 400) return const [];
    const window = 200.0;
    final out = <FlSpot>[];
    var j = 0;
    for (var i = 0; i < points.length; i++) {
      while (j < points.length && points[j].distance - points[i].distance < window) {
        j++;
      }
      if (j >= points.length) break;
      final dd = points[j].distance - points[i].distance;
      final dt = points[j].seconds - points[i].seconds;
      if (dd <= 0 || dt <= 0) continue;
      final x = (points[i].distance + dd / 2) / 1000;
      final y = showPace ? (dt / dd * 1000 / 60) : dd / dt * 3.6; // min/km or km/h
      if (showPace && y > 20) continue; // stopped: off the chart
      if (out.isEmpty || x - out.last.x >= 0.05) out.add(FlSpot(x, y));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final spots = _spots();
    if (spots.length < 3) return const SizedBox.shrink();
    final palette = context.palette;
    final ys = spots.map((s) => s.y);
    final minY = ys.reduce((a, b) => a < b ? a : b);
    final maxY = ys.reduce((a, b) => a > b ? a : b);
    final pad = ((maxY - minY) * 0.15).clamp(0.2, 5.0);

    return SizedBox(
      height: 160,
      child: LineChart(
        LineChartData(
          minY: (minY - pad).clamp(0, double.infinity),
          maxY: maxY + pad,
          gridData: FlGridData(
            drawVerticalLine: false,
            getDrawingHorizontalLine: (_) => FlLine(color: palette.borderLight, strokeWidth: 1),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 22,
                interval: spots.last.x > 10 ? 5 : 1,
                // The last point is rarely a whole km, and its label would sit on top of the one before.
                maxIncluded: false,
                getTitlesWidget: (v, _) => Text('${v.toStringAsFixed(0)} km', style: AppTypography.caption.copyWith(fontSize: 10, color: palette.textMuted)),
              ),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 40,
                getTitlesWidget: (v, meta) => v == meta.min || v == meta.max
                    ? const SizedBox.shrink()
                    : Text(showPace ? formatPace((v * 60).round()) : v.toStringAsFixed(0),
                        style: AppTypography.caption.copyWith(fontSize: 10, color: palette.textMuted)),
              ),
            ),
          ),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipItems: (items) => [
                for (final it in items)
                  LineTooltipItem(
                    '${it.x.toStringAsFixed(1)} km · ${showPace ? '${formatPace((it.y * 60).round())} /km' : '${it.y.toStringAsFixed(1)} km/h'}',
                    AppTypography.caption.copyWith(color: Colors.white),
                  ),
              ],
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: true,
              curveSmoothness: 0.2,
              color: AppColors.primary,
              barWidth: 2.5,
              dotData: const FlDotData(show: false),
              belowBarData: BarAreaData(show: true, color: AppColors.primary.withValues(alpha: 0.10)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Elevation profile over distance.
class ElevationChart extends StatelessWidget {
  const ElevationChart({super.key, required this.points});
  final List<RoutePoint> points;

  @override
  Widget build(BuildContext context) {
    final spots = <FlSpot>[
      for (final p in points)
        if (p.altitude != null) FlSpot(p.distance / 1000, p.altitude!),
    ];
    if (spots.length < 3) return const SizedBox.shrink();
    final thinned = <FlSpot>[];
    for (final s in spots) {
      if (thinned.isEmpty || s.x - thinned.last.x >= 0.03) thinned.add(s);
    }
    final palette = context.palette;
    final ys = thinned.map((s) => s.y);
    final minY = ys.reduce((a, b) => a < b ? a : b);
    final maxY = ys.reduce((a, b) => a > b ? a : b);
    return SizedBox(
      height: 120,
      child: LineChart(LineChartData(
        minY: minY - 5,
        maxY: maxY + 5,
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          bottomTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40,
              getTitlesWidget: (v, meta) => v == meta.min || v == meta.max
                  ? const SizedBox.shrink()
                  : Text('${v.round()} m', style: AppTypography.caption.copyWith(fontSize: 10, color: palette.textMuted)),
            ),
          ),
        ),
        lineTouchData: const LineTouchData(enabled: false),
        lineBarsData: [
          LineChartBarData(
            spots: thinned,
            color: palette.textSecondary,
            barWidth: 1.5,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(show: true, color: palette.textSecondary.withValues(alpha: 0.12)),
          ),
        ],
      )),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 8),
        child: Text(text, style: AppTypography.sectionHeading.copyWith(color: context.palette.text)),
      );
}

String effortLabel(String key) => switch (key) {
      '400m' => '400 m',
      '1k' => '1 km',
      '1mi' => '1 mile',
      '5k' => '5 km',
      '10k' => '10 km',
      '20k' => '20 km',
      '40k' => '40 km',
      'half_marathon' => 'Half marathon',
      'marathon' => 'Marathon',
      _ => key,
    };
