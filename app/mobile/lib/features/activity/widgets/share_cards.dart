import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../engine/polyline_codec.dart';
import '../engine/track_point.dart';
import 'activity_format.dart';
import 'activity_stats.dart';
import 'pace_insights.dart';
import 'route_thumbnail.dart';

/// Cards are laid out at this size and saved at three times it: 1080 × 1920, an Instagram story.
const shareCardSize = Size(360, 640);

/// Drops [meters] from each end, so a shared route doesn't show where someone lives.
/// Returns nothing when too little would be left.
List<LatLngPair> trimRouteEnds(List<LatLngPair> pts, num meters) {
  if (meters <= 0 || pts.length < 2) return pts;
  final marks = [0.0];
  for (var i = 1; i < pts.length; i++) {
    marks.add(marks.last + haversineMeters(pts[i - 1].lat, pts[i - 1].lng, pts[i].lat, pts[i].lng));
  }
  final kept = [
    for (var i = 0; i < pts.length; i++)
      if (marks[i] >= meters && marks[i] <= marks.last - meters) pts[i],
  ];
  return kept.length < 2 ? const [] : kept;
}

/// What a card shows about one activity.
class ShareCardData {
  const ShareCardData(
      {required this.title, required this.date, required this.distanceM, required this.seconds, this.pace, this.speedKmh, this.route = const [], this.splits = const []});
  final String title;
  final String date;
  final num distanceM;
  final num seconds;
  final int? pace; // null for rides, which show speed
  final double? speedKmh;
  final List<LatLngPair> route;
  final List<SplitRow> splits;

  (String, String) get paceStat => pace != null ? ('Pace', '${formatPace(pace)} /km') : ('Speed', '${(speedKmh ?? 0).toStringAsFixed(1)} km/h');
}

const _shadow = [Shadow(color: Color(0x99000000), blurRadius: 10)];

Widget _logo(double width) => Image.asset('assets/logos/repsi-logo-white.png', width: width, semanticLabel: 'Repsi');

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, {this.size = 30, this.shadow = false, this.align = CrossAxisAlignment.start});
  final String label;
  final String value;
  final double size;
  final bool shadow;
  final CrossAxisAlignment align;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: align, mainAxisSize: MainAxisSize.min, children: [
        Text(label, style: AppTypography.caption.copyWith(fontSize: 14, color: AppColors.inkText, shadows: shadow ? _shadow : null)),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(value,
              style: AppTypography.display.copyWith(
                  fontSize: size, height: 1.15, color: AppColors.inkText, shadows: shadow ? _shadow : null, fontFeatures: const [FontFeature.tabularFigures()])),
        ),
      ]);
}

/// Transparent: goes on top of the person's own photo in a story.
class RouteStickerCard extends StatelessWidget {
  const RouteStickerCard({super.key, required this.data});
  final ShareCardData data;

  @override
  Widget build(BuildContext context) {
    final (paceLabel, pace) = data.paceStat;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        _Stat('Distance', '${formatKm(data.distanceM)} km', size: 46, shadow: true, align: CrossAxisAlignment.center),
        const SizedBox(height: 14),
        _Stat(paceLabel, pace, size: 36, shadow: true, align: CrossAxisAlignment.center),
        const SizedBox(height: 14),
        _Stat('Time', formatClock(data.seconds), size: 36, shadow: true, align: CrossAxisAlignment.center),
        if (data.route.length >= 2)
          SizedBox(
            width: 220,
            height: 190,
            child: CustomPaint(painter: RoutePainter(data.route, AppColors.primary, strokeWidth: 5, shadow: true)),
          )
        else
          const SizedBox(height: 20),
        _logo(130),
      ]),
    );
  }
}

/// Like [RouteStickerCard], for a workout without a distance or a day of steps.
class StatStickerCard extends StatelessWidget {
  const StatStickerCard({super.key, required this.stats});
  final List<(String, String)> stats;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (final (i, (label, value)) in stats.indexed) ...[
            _Stat(label, value, size: i == 0 ? 46 : 36, shadow: true, align: CrossAxisAlignment.center),
            const SizedBox(height: 14),
          ],
          const SizedBox(height: 6),
          _logo(130),
        ]),
      );
}

/// Like [RouteStoryCard], for a workout without a distance or a day of steps.
class StatStoryCard extends StatelessWidget {
  const StatStoryCard({super.key, required this.title, required this.date, required this.stats});
  final String title;
  final String date;
  final List<(String, String)> stats;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: AppColors.ink,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 44, 28, 36),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTypography.heading.copyWith(fontSize: 24, color: AppColors.inkText)),
            Text(date, style: AppTypography.caption.copyWith(fontSize: 14, color: AppColors.inkTextSecondary)),
            const Spacer(),
            for (final (i, (label, value)) in stats.indexed) ...[
              _Stat(label, value, size: i == 0 ? 60 : 30),
              const SizedBox(height: 12),
            ],
            const SizedBox(height: 10),
            _logo(120),
          ]),
        ),
      );
}

/// One coloured bar per kilometre.
class PaceBarsCard extends StatelessWidget {
  const PaceBarsCard({super.key, required this.data});
  final ShareCardData data;

  @override
  Widget build(BuildContext context) {
    final all = [
      for (final s in data.splits)
        if (s.distance >= 999 && s.pace > 0) s
    ];
    // A marathon still fits: group into blocks so there are never more than 14 bars.
    final per = (all.length / 14).ceil().clamp(1, 100);
    final bars = <(String, int)>[
      for (var i = 0; i < all.length; i += per)
        () {
          final group = all.sublist(i, (i + per).clamp(0, all.length));
          final pace = group.fold<int>(0, (a, s) => a + s.pace) ~/ group.length;
          return (group.length == 1 ? '${group.first.index}' : '${group.first.index}–${group.last.index}', pace);
        }(),
    ];
    final paces = [for (final b in bars) b.$2];
    final fast = paces.isEmpty ? 0 : paces.reduce((a, b) => a < b ? a : b);
    final slow = paces.isEmpty ? 0 : paces.reduce((a, b) => a > b ? a : b);
    final (paceLabel, pace) = data.paceStat;

    return ColoredBox(
      color: AppColors.ink,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 44, 28, 36),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(data.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTypography.heading.copyWith(fontSize: 24, color: AppColors.inkText)),
          Text(data.date, style: AppTypography.caption.copyWith(fontSize: 14, color: AppColors.inkTextSecondary)),
          const SizedBox(height: 14),
          _Stat('Distance', '${formatKm(data.distanceM)} km', size: 52),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: _Stat(paceLabel, pace, size: 24)),
            const SizedBox(width: 12),
            Expanded(child: _Stat('Time', formatClock(data.seconds), size: 24)),
          ]),
          const SizedBox(height: 18),
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (final (label, p) in bars)
                Flexible(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 34),
                    child: Row(children: [
                      SizedBox(width: per > 1 ? 44 : 24, child: Text(label, style: AppTypography.caption.copyWith(color: AppColors.inkTextSecondary))),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: paceBarWidth(p, fast, slow),
                            heightFactor: 0.68,
                            child: DecoratedBox(decoration: BoxDecoration(color: paceColor(p, fast, slow), borderRadius: BorderRadius.circular(5))),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 48,
                        child: Text(formatPace(p),
                            textAlign: TextAlign.right,
                            style: AppTypography.labelMedium.copyWith(color: AppColors.inkText, fontFeatures: const [FontFeature.tabularFigures()])),
                      ),
                    ]),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 16),
          _logo(120),
        ]),
      ),
    );
  }
}

/// Route on Repsi black, for people who don't have a photo to put the sticker on.
class RouteStoryCard extends StatelessWidget {
  const RouteStoryCard({super.key, required this.data});
  final ShareCardData data;

  @override
  Widget build(BuildContext context) {
    final (paceLabel, pace) = data.paceStat;
    return ColoredBox(
      color: AppColors.ink,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 44, 28, 36),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(data.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTypography.heading.copyWith(fontSize: 24, color: AppColors.inkText)),
          Text(data.date, style: AppTypography.caption.copyWith(fontSize: 14, color: AppColors.inkTextSecondary)),
          Expanded(
            child: data.route.length >= 2
                ? SizedBox.expand(child: CustomPaint(painter: RoutePainter(data.route, AppColors.primary, strokeWidth: 6)))
                : const SizedBox.shrink(),
          ),
          _Stat('Distance', '${formatKm(data.distanceM)} km', size: 52),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: _Stat(paceLabel, pace, size: 24)),
            const SizedBox(width: 12),
            Expanded(child: _Stat('Time', formatClock(data.seconds), size: 24)),
          ]),
          const SizedBox(height: 22),
          _logo(120),
        ]),
      ),
    );
  }
}

/// One month of a sport: total, count, time and the change from the month before.
class MonthlyRecapCard extends StatelessWidget {
  const MonthlyRecapCard({super.key, required this.month, required this.noun, required this.bucket, this.before});
  final String month;
  final String noun; // "runs"
  final Map<String, dynamic> bucket;
  final Map<String, dynamic>? before;

  @override
  Widget build(BuildContext context) {
    num n(String k) => bucket[k] as num? ?? 0;
    final pace = bucket['avg_pace_sec_per_km'] as num?;
    final beforePace = before?['avg_pace_sec_per_km'] as num?;
    final kmChange = before == null || (before!['distance_m'] as num? ?? 0) <= 0 ? null : (n('distance_m') - (before!['distance_m'] as num)) / 1000;
    final h = n('moving_s') ~/ 3600, m = (n('moving_s') % 3600) ~/ 60;
    final delta = pace == null || beforePace == null ? null : paceDelta(pace.toInt(), beforePace.toInt());
    final changes = [
      if (kmChange != null && kmChange.abs() >= 0.1) '${kmChange > 0 ? '+' : '−'}${kmChange.abs().toStringAsFixed(1)} km',
      if (delta != null) delta,
    ];
    return ColoredBox(
      color: AppColors.primary,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(28, 52, 28, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(month, style: AppTypography.display.copyWith(fontSize: 40, height: 1.05, color: AppColors.onPrimary)),
              const Spacer(),
              FittedBox(
                fit: BoxFit.scaleDown,
                child:
                    Text('${(n('distance_m') / 1000).toStringAsFixed(1)} km', style: AppTypography.display.copyWith(fontSize: 76, height: 1, color: AppColors.onPrimary)),
              ),
              const SizedBox(height: 10),
              Text('${n('count')} $noun · ${h > 0 ? '$h h ' : ''}$m min', style: AppTypography.heading.copyWith(fontSize: 22, color: AppColors.onPrimary)),
              if (pace != null) ...[
                const SizedBox(height: 6),
                Text('${formatPace(pace.toInt())} /km average', style: AppTypography.heading.copyWith(fontSize: 22, color: AppColors.onPrimary)),
              ],
              if (changes.isNotEmpty) ...[
                const SizedBox(height: 22),
                Text('Compared with the month before', style: AppTypography.body.copyWith(fontSize: 14, color: AppColors.onPrimary)),
                Text(changes.join(' · '), style: AppTypography.labelLarge.copyWith(fontSize: 18, color: AppColors.onPrimary)),
              ],
              const Spacer(),
            ]),
          ),
        ),
        Container(
          height: 92,
          color: AppColors.ink,
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: _logo(120),
        ),
      ]),
    );
  }
}
