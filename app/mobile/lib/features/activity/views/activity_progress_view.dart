import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../providers/activity_providers.dart';
import '../widgets/activity_format.dart';
import '../widgets/activity_stats.dart';
import '../widgets/share_cards.dart';
import 'activity_history_view.dart';
import 'personal_records_view.dart';
import 'share_cards_view.dart';
import '../../../app/theme/app_spacing.dart';

const _sports = <(String, String)>[
  ('all', 'All'),
  ('running', 'Run'),
  ('cycling', 'Ride'),
  ('walking', 'Walk'),
  ('hiking', 'Hike'),
];

/// Training volume over weeks, months or years, streaks and all-time totals.
class ActivityProgressView extends ConsumerStatefulWidget {
  const ActivityProgressView({super.key});

  @override
  ConsumerState<ActivityProgressView> createState() => _ActivityProgressViewState();
}

class _ActivityProgressViewState extends ConsumerState<ActivityProgressView> {
  String _period = 'week';
  String _sport = 'all';
  int? _selected; // tapped bar

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final query = (period: _period, sport: _sport);
    final stats = ref.watch(activityStatsProvider(query));

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.background,
        title: Text('Progress', style: AppTypography.heading.copyWith(color: palette.text)),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ActivityHistoryView())),
            icon: const Icon(LucideIcons.list, size: 18),
            label: const Text('All activities'),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(activityStatsProvider(query).future),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'week', label: Text('Weeks')),
                ButtonSegment(value: 'month', label: Text('Months')),
                ButtonSegment(value: 'year', label: Text('Years')),
              ],
              selected: {_period},
              showSelectedIcon: false,
              onSelectionChanged: (v) => setState(() {
                _period = v.first;
                _selected = null;
              }),
            ),
            const SizedBox(height: 10),
            Wrap(spacing: 8, children: [
              for (final (value, label) in _sports)
                ChoiceChip(
                  label: Text(label),
                  selected: _sport == value,
                  onSelected: (_) => setState(() {
                    _sport = value;
                    _selected = null;
                  }),
                  selectedColor: palette.primarySoft,
                  showCheckmark: false,
                  side: BorderSide(color: _sport == value ? AppColors.primary : palette.border),
                ),
            ]),
            const SizedBox(height: 12),
            stats.when(
              loading: () => const Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator())),
              error: (e, _) => Padding(
                padding: const EdgeInsets.all(32),
                child: Column(children: [
                  Text('Could not load your progress.', style: AppTypography.body.copyWith(color: palette.textSecondary)),
                  TextButton(onPressed: () => ref.invalidate(activityStatsProvider(query)), child: const Text('Try again')),
                ]),
              ),
              data: (d) => _content(context, d),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(BuildContext context, Map<String, dynamic> d) {
    final palette = context.palette;
    final buckets = [for (final b in d['buckets'] as List) Map<String, dynamic>.from(b as Map)];
    final totals = Map<String, dynamic>.from(d['totals'] as Map);
    final streak = Map<String, dynamic>.from(d['streak'] as Map);
    final allTime = Map<String, dynamic>.from(d['all_time'] as Map);
    final longest = d['longest'] as Map?;
    final sel = _selected != null && _selected! < buckets.length ? buckets[_selected!] : null;
    final shown = sel ?? totals;
    final windowLabel = switch (_period) { 'week' => 'Last 12 weeks', 'month' => 'Last 12 months', _ => 'Last 5 years' };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(sel == null ? windowLabel : _bucketLabel(context, sel['start'] as String, long: true),
            style: AppTypography.caption.copyWith(color: palette.textMuted)),
        StatGrid(items: [
          StatItem('Distance', formatKm(shown['distance_m'] as num), 'km'),
          StatItem('Moving time', _hours(shown['moving_s'] as num)),
          StatItem('Activities', '${shown['count']}'),
          StatItem('Elevation', '${(shown['elevation_m'] as num).round()}', 'm'),
        ]),
        const SizedBox(height: 4),
        _DistanceBars(
          buckets: buckets,
          selected: _selected,
          label: (s) => _bucketLabel(context, s),
          onSelect: (i) => setState(() => _selected = _selected == i ? null : i),
        ),
        if (_sport != 'cycling' && buckets.where((b) => b['avg_pace_sec_per_km'] != null).length >= 2) ...[
          const SectionTitle('Average pace'),
          _PaceTrend(buckets: buckets, label: (s) => _bucketLabel(context, s)),
        ],
        if (_period == 'month' && _recapIndex(buckets) != null) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => _shareRecap(context, buckets, _recapIndex(buckets)!),
            icon: const Icon(LucideIcons.share2, size: 18),
            label: Text('Share ${_bucketLabel(context, buckets[_recapIndex(buckets)!]['start'] as String, long: true)}'),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          ),
        ],
        const SectionTitle('Consistency'),
        Row(children: [
          Expanded(child: _Tile(icon: LucideIcons.flame, value: '${streak['current_weeks']}', label: 'week streak')),
          const SizedBox(width: 10),
          Expanded(child: _Tile(icon: LucideIcons.trophy, value: '${streak['best_weeks']}', label: 'best streak')),
          const SizedBox(width: 10),
          Expanded(child: _Tile(icon: LucideIcons.calendarCheck, value: '${((d['consistency'] as num) * 100).round()}%', label: 'active ${_period}s')),
        ]),
        const SectionTitle('All time'),
        for (final sport in const ['running', 'cycling', 'walking', 'hiking'])
          if (allTime[sport] != null && (allTime[sport]['count'] as num) > 0)
            _AllTimeRow(sport: sport, data: Map<String, dynamic>.from(allTime[sport] as Map)),
        if (longest != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Longest: ${formatKm(longest['distance_m'] as num)} km · ${longest['title']}',
              style: AppTypography.caption.copyWith(color: palette.textSecondary),
            ),
          ),
        const SizedBox(height: 20),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PersonalRecordsView())),
          icon: const Icon(LucideIcons.medal, size: 18),
          label: const Text('Personal records'),
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        ),
      ],
    );
  }

  String _bucketLabel(BuildContext context, String start, {bool long = false}) {
    final d = DateTime.parse(start);
    final loc = MaterialLocalizations.of(context);
    return switch (_period) {
      'week' => long ? 'Week of ${loc.formatMediumDate(d)}' : '${d.day}/${d.month}',
      'month' => long ? loc.formatMonthYear(d) : loc.formatMonthYear(d).substring(0, 3),
      _ => '${d.year}',
    };
  }

  /// The tapped month, or the latest one with any distance in it.
  int? _recapIndex(List<Map<String, dynamic>> buckets) {
    bool has(int i) => (buckets[i]['distance_m'] as num) > 0;
    if (_selected != null && _selected! < buckets.length) return has(_selected!) ? _selected : null;
    for (var i = buckets.length - 1; i >= 0; i--) {
      if (has(i)) return i;
    }
    return null;
  }

  void _shareRecap(BuildContext context, List<Map<String, dynamic>> buckets, int i) {
    final one = buckets[i]['count'] == 1;
    final noun = switch (_sport) { 'running' => 'run', 'cycling' => 'ride', 'walking' => 'walk', 'hiking' => 'hike', _ => 'activity' };
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ShareCardsView(cards: [
        ShareCard(
          'Month',
          MonthlyRecapCard(
            month: _bucketLabel(context, buckets[i]['start'] as String, long: true),
            noun: one ? noun : '${noun}s',
            bucket: buckets[i],
            before: i > 0 ? buckets[i - 1] : null,
          ),
        ),
      ]),
    ));
  }

  static String _hours(num seconds) {
    final h = seconds ~/ 3600, m = (seconds % 3600) ~/ 60;
    return h > 0 ? '${h}h ${m}m' : '${m}m';
  }
}

class _DistanceBars extends StatelessWidget {
  const _DistanceBars({required this.buckets, required this.selected, required this.label, required this.onSelect});
  final List<Map<String, dynamic>> buckets;
  final int? selected;
  final String Function(String) label;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final km = [for (final b in buckets) (b['distance_m'] as num) / 1000];
    final maxKm = km.fold<double>(0, (a, b) => b > a ? b.toDouble() : a);
    return Semantics(
      label: 'Distance per period: ${[for (var i = 0; i < km.length; i++) '${label(buckets[i]['start'] as String)} ${km[i].toStringAsFixed(1)} km'].join(', ')}',
      excludeSemantics: true,
      child: SizedBox(
        height: 180,
        child: BarChart(BarChartData(
          maxY: maxKm <= 0 ? 1 : maxKm * 1.15,
          gridData: FlGridData(drawVerticalLine: false, getDrawingHorizontalLine: (_) => FlLine(color: palette.borderLight, strokeWidth: 1)),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 34,
                getTitlesWidget: (v, m) => v == m.max
                    ? const SizedBox.shrink()
                    : Text(v.toStringAsFixed(v < 10 && v != v.roundToDouble() ? 1 : 0),
                        style: AppTypography.caption.copyWith(fontSize: 10, color: palette.textMuted)),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 22,
                getTitlesWidget: (v, _) {
                  final i = v.toInt();
                  // Every other label on 12 bars, so they never collide on a small phone.
                  if (i < 0 || i >= buckets.length || (buckets.length > 6 && i.isOdd)) return const SizedBox.shrink();
                  return Text(label(buckets[i]['start'] as String), style: AppTypography.caption.copyWith(fontSize: 10, color: palette.textMuted));
                },
              ),
            ),
          ),
          barTouchData: BarTouchData(
            touchCallback: (event, resp) {
              if (event is FlTapUpEvent && resp?.spot != null) onSelect(resp!.spot!.touchedBarGroupIndex);
            },
            touchTooltipData: BarTouchTooltipData(
              getTooltipItem: (g, _, rod, __) => BarTooltipItem('${rod.toY.toStringAsFixed(1)} km', AppTypography.caption.copyWith(color: Colors.white)),
            ),
          ),
          barGroups: [
            for (var i = 0; i < km.length; i++)
              BarChartGroupData(x: i, barRods: [
                BarChartRodData(
                  toY: km[i].toDouble(),
                  width: 14,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                  color: selected == null || selected == i ? AppColors.primary : AppColors.primary.withValues(alpha: 0.3),
                ),
              ]),
          ],
        )),
      ),
    );
  }
}

class _PaceTrend extends StatelessWidget {
  const _PaceTrend({required this.buckets, required this.label});
  final List<Map<String, dynamic>> buckets;
  final String Function(String) label;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final spots = [
      for (var i = 0; i < buckets.length; i++)
        if (buckets[i]['avg_pace_sec_per_km'] != null) FlSpot(i.toDouble(), (buckets[i]['avg_pace_sec_per_km'] as num) / 60),
    ];
    final ys = spots.map((s) => s.y);
    final lo = ys.reduce((a, b) => a < b ? a : b), hi = ys.reduce((a, b) => a > b ? a : b);
    return SizedBox(
      height: 140,
      child: LineChart(LineChartData(
        minX: 0,
        maxX: (buckets.length - 1).toDouble(),
        // Pace in min/km: lower is faster.
        minY: lo - 0.3,
        maxY: hi + 0.3,
        gridData: FlGridData(drawVerticalLine: false, getDrawingHorizontalLine: (_) => FlLine(color: palette.borderLight, strokeWidth: 1)),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          bottomTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40,
              getTitlesWidget: (v, m) => v == m.min || v == m.max
                  ? const SizedBox.shrink()
                  : Text(formatPace((v * 60).round()), style: AppTypography.caption.copyWith(fontSize: 10, color: palette.textMuted)),
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipItems: (items) => [
              for (final it in items)
                LineTooltipItem('${label(buckets[it.x.toInt()]['start'] as String)}: ${formatPace((it.y * 60).round())} /km',
                    AppTypography.caption.copyWith(color: Colors.white)),
            ],
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            color: AppColors.primary,
            barWidth: 2.5,
            dotData: const FlDotData(show: true),
          ),
        ],
      )),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.icon, required this.value, required this.label});
  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(border: Border.all(color: palette.border), borderRadius: BorderRadius.circular(AppSpacing.radiusLg)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 18, color: AppColors.primary),
        const SizedBox(height: 6),
        Text(value, style: AppTypography.heading.copyWith(fontSize: 20, fontWeight: FontWeight.w700, color: palette.text)),
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.caption.copyWith(color: palette.textMuted)),
      ]),
    );
  }
}

class _AllTimeRow extends StatelessWidget {
  const _AllTimeRow({required this.sport, required this.data});
  final String sport;
  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final name = switch (sport) { 'running' => 'Running', 'cycling' => 'Cycling', 'walking' => 'Walking', _ => 'Hiking' };
    final h = (data['moving_s'] as num) ~/ 3600;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        Expanded(
          flex: 2,
          child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.body.copyWith(fontWeight: FontWeight.w600, color: palette.text)),
        ),
        Expanded(
          flex: 5,
          child: Text(
            '${formatKm(data['distance_m'] as num)} km · ${data['count']} · ${h}h',
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.body.copyWith(fontSize: 14, color: palette.textSecondary, fontFeatures: const [FontFeature.tabularFigures()]),
          ),
        ),
      ]),
    );
  }
}
