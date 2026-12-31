import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import 'activity_format.dart';
import 'activity_stats.dart';

/// Orange for the fastest kilometre, blue for the slowest, sand in between.
Color paceColor(int pace, int fastest, int slowest) {
  if (slowest <= fastest) return AppColors.primary;
  const middle = Color(0xFFF2BE8C);
  final t = ((pace - fastest) / (slowest - fastest)).clamp(0.0, 1.0);
  return t < 0.5 ? Color.lerp(AppColors.primary, middle, t * 2)! : Color.lerp(middle, AppColors.water, t * 2 - 1)!;
}

/// Longer bar = faster; the slowest kilometre still gets a bar.
double paceBarWidth(int pace, int fastest, int slowest) =>
    slowest <= fastest ? 1 : (1 - 0.55 * (pace - fastest) / (slowest - fastest)).clamp(0.2, 1.0);

/// The fastest and slowest full kilometres; null until there are two to compare.
({SplitRow fastest, SplitRow slowest})? paceExtremes(List<SplitRow> splits) {
  final full = [for (final s in splits) if (s.distance >= 999 && s.pace > 0) s];
  if (full.length < 2) return null;
  return (
    fastest: full.reduce((a, b) => b.pace < a.pace ? b : a),
    slowest: full.reduce((a, b) => b.pace > a.pace ? b : a),
  );
}

/// "12 s/km faster" (or slower); null when the two are the same.
String? paceDelta(int now, int before) {
  final d = before - now;
  if (d == 0 || now <= 0 || before <= 0) return null;
  final s = d.abs();
  return '${s < 60 ? '$s s' : formatPace(s)}/km ${d > 0 ? 'faster' : 'slower'}';
}

/// Fastest and slowest kilometre side by side.
class PaceCallouts extends StatelessWidget {
  const PaceCallouts({super.key, required this.splits});
  final List<SplitRow> splits;

  @override
  Widget build(BuildContext context) {
    final e = paceExtremes(splits);
    if (e == null) return const SizedBox.shrink();
    final palette = context.palette;
    Widget tile(String label, SplitRow s, Color color, IconData icon) => Expanded(
          child: Semantics(
            label: '$label, kilometre ${s.index}, ${formatPace(s.pace)} per kilometre',
            excludeSemantics: true,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: palette.surfaceSubtle, borderRadius: BorderRadius.circular(AppSpacing.radiusLg)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(icon, size: 16, color: color),
                  const SizedBox(width: 6),
                  Flexible(child: Text(label, style: AppTypography.caption.copyWith(color: palette.textSecondary), overflow: TextOverflow.ellipsis)),
                ]),
                const SizedBox(height: 4),
                Text('${formatPace(s.pace)} /km',
                    style: AppTypography.heading.copyWith(fontSize: 20, color: palette.text, fontFeatures: const [FontFeature.tabularFigures()])),
                Text('Km ${s.index}', style: AppTypography.caption.copyWith(color: palette.textMuted)),
              ]),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(children: [
        tile('Fastest km', e.fastest, AppColors.primary, LucideIcons.zap),
        const SizedBox(width: 10),
        tile('Slowest km', e.slowest, AppColors.water, LucideIcons.snail),
      ]),
    );
  }
}

/// This activity against the last and the fastest one on the same route.
class SameRouteCard extends StatelessWidget {
  const SameRouteCard({super.key, required this.data, required this.pace});
  final Map<String, dynamic> data;
  final int pace;

  @override
  Widget build(BuildContext context) {
    final last = data['previous'] as Map?;
    final best = data['best'] as Map?;
    if (last == null || best == null || pace <= 0) return const SizedBox.shrink();
    final palette = context.palette;
    final bestPace = (best['avg_pace_sec_per_km'] as num).toInt();
    final lastPace = (last['avg_pace_sec_per_km'] as num).toInt();
    final isBest = pace < bestPace;
    final delta = paceDelta(pace, lastPace);
    String day(Map a) => DateFormat('d MMM').format(DateTime.parse(a['performed_on'] as String));
    final times = (data['count'] as num).toInt() + 1;

    Widget row(String label, int p) => Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(children: [
            Expanded(child: Text(label, style: AppTypography.bodySmall.copyWith(color: palette.textSecondary))),
            Text('${formatPace(p)} /km',
                style: AppTypography.labelMedium.copyWith(color: palette.text, fontFeatures: const [FontFeature.tabularFigures()])),
          ]),
        );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: palette.surfaceSubtle, borderRadius: BorderRadius.circular(AppSpacing.radiusLg)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(isBest ? LucideIcons.trophy : LucideIcons.route, size: 18, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              isBest
                  ? 'Your fastest on this route'
                  : delta == null
                      ? 'Same pace as last time'
                      : '$delta than last time',
              style: AppTypography.labelLarge.copyWith(color: palette.text),
            ),
          ),
        ]),
        row('This time', pace),
        row('Last time (${day(last)})', lastPace),
        if (best['id'] != last['id']) row('${isBest ? 'Earlier best' : 'Best'} (${day(best)})', bestPace),
        const SizedBox(height: 6),
        Text('$times times on this route so far.', style: AppTypography.caption.copyWith(color: palette.textMuted)),
      ]),
    );
  }
}
