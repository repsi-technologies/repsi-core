import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../app/theme/repsi_palette.dart';
import '../../../activity/engine/activity_kind.dart';
import '../../../activity/providers/activity_providers.dart';
import '../../../activity/widgets/activity_format.dart';
import '../../../../shared/widgets/dash_widgets.dart';

/// Home dashboard pieces. One accent (Flame Orange) on neutral surfaces: icons are orange,
/// everything else is text colour, so the screen stays calm.

final _nf = NumberFormat.decimalPattern();

/// Hero: today's steps against the goal, three small stats, and the main call to action.
class TodayActivityCard extends StatelessWidget {
  final int steps;
  final int stepGoal;
  final int streak;
  final int activeMinutes;
  final int calories;
  final int waterMl;
  final String startLabel;
  final VoidCallback onStart;
  final VoidCallback onSteps;

  const TodayActivityCard({
    super.key,
    required this.steps,
    required this.stepGoal,
    required this.streak,
    required this.activeMinutes,
    required this.calories,
    required this.waterMl,
    required this.startLabel,
    required this.onStart,
    required this.onSteps,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final goal = stepGoal <= 0 ? 10000 : stepGoal;
    return DashCard(
      onTap: onSteps,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      child: Stack(
        children: [
          // Large faint mark on the right, like a watermark.
          Positioned(
            right: -10,
            top: 2,
            child: Transform.rotate(
              angle: -0.25,
              child: Icon(LucideIcons.footprints, size: 96, color: AppColors.primary.withValues(alpha: 0.08)),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                const _FlickerFlame(size: 18),
                const SizedBox(width: 6),
                Expanded(child: Text("Today's Activity", style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w700))),
                if (streak > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: p.primarySoft, borderRadius: BorderRadius.circular(20)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(LucideIcons.flame, size: 13, color: AppColors.primary),
                      const SizedBox(width: 4),
                      Text('$streak day streak', style: AppTypography.caption.copyWith(color: p.text, fontWeight: FontWeight.w700)),
                    ]),
                  ),
              ]),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  AnimatedCount(
                    value: steps,
                    style: AppTypography.heading.copyWith(fontSize: 40, fontWeight: FontWeight.w800, height: 1, color: p.text, fontFeatures: const [FontFeature.tabularFigures()]),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text('/ ${_nf.format(goal)} steps',
                        overflow: TextOverflow.ellipsis, style: AppTypography.bodySmall.copyWith(color: p.textSecondary)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              DashBar(value: steps / goal),
              const SizedBox(height: 16),
              IntrinsicHeight(
                child: Row(children: [
                  _MiniStat(icon: LucideIcons.timer, value: '${activeMinutes}m', label: 'Active Time'),
                  VerticalDivider(width: 1, color: p.border),
                  _MiniStat(icon: LucideIcons.flame, value: _nf.format(calories), label: 'Calories'),
                  VerticalDivider(width: 1, color: p.border),
                  _MiniStat(icon: LucideIcons.droplet, value: '${(waterMl / 1000).toStringAsFixed(1)} L', label: 'Water'),
                ]),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () {
                  HapticFeedback.mediumImpact();
                  onStart();
                },
                icon: const Icon(LucideIcons.play, size: 18),
                label: Text(startLabel),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(52),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  textStyle: AppTypography.button.copyWith(fontWeight: FontWeight.w700, fontSize: 16),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  const _MiniStat({required this.icon, required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Expanded(
      child: Column(children: [
        Icon(icon, size: 18, color: AppColors.primary),
        const SizedBox(height: 6),
        Text(value, style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w800)),
        Text(label, style: AppTypography.caption.copyWith(color: p.textSecondary, fontSize: 11)),
      ]),
    );
  }
}

/// Flame that gently breathes, so the hero feels alive without being loud.
class _FlickerFlame extends StatefulWidget {
  final double size;
  const _FlickerFlame({required this.size});
  @override
  State<_FlickerFlame> createState() => _FlickerFlameState();
}

class _FlickerFlameState extends State<_FlickerFlame> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat(reverse: true);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) return Icon(LucideIcons.flame, size: widget.size, color: AppColors.primary);
    return ScaleTransition(
      scale: Tween(begin: 0.9, end: 1.1).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
      child: Icon(LucideIcons.flame, size: widget.size, color: AppColors.primary),
    );
  }
}

/// Weekly goal · milestones · distance, as three equal tiles.
class HomeStatTiles extends StatelessWidget {
  final String weekly;
  final String milestones;
  final String distance;
  final VoidCallback? onTap;
  const HomeStatTiles({super.key, required this.weekly, required this.milestones, required this.distance, this.onTap});

  @override
  Widget build(BuildContext context) {
    Widget tile(IconData icon, String value, String label) => Expanded(
          child: DashCard(
            onTap: onTap,
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
            child: Builder(builder: (context) {
              final p = context.palette;
              return Column(children: [
                Icon(icon, size: 22, color: AppColors.primary),
                const SizedBox(height: 8),
                Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w800, fontSize: 16)),
                Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.caption.copyWith(color: p.textSecondary, fontSize: 11)),
              ]);
            }),
          ),
        );
    return Row(children: [
      tile(LucideIcons.target, weekly, 'Weekly Goal'),
      const SizedBox(width: 10),
      tile(LucideIcons.hourglass, milestones, 'Milestones'),
      const SizedBox(width: 10),
      tile(LucideIcons.mapPin, distance, 'This Week'),
    ]);
  }
}

/// Water (animated bottle, one-tap +250 ml) and steps, side by side.
class TodayProgressCard extends StatelessWidget {
  final int waterMl;
  final int waterGoal;
  final int steps;
  final int stepGoal;
  final Future<void> Function() onAddWater;
  final VoidCallback onSteps;
  final VoidCallback? onViewAll;

  const TodayProgressCard({
    super.key,
    required this.waterMl,
    required this.waterGoal,
    required this.steps,
    required this.stepGoal,
    required this.onAddWater,
    required this.onSteps,
    this.onViewAll,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final wGoal = waterGoal <= 0 ? 2500 : waterGoal;
    final sGoal = stepGoal <= 0 ? 10000 : stepGoal;
    return DashCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        DashSectionHeader("Today's Progress", action: onViewAll == null ? null : 'View All', onAction: onViewAll),
        const SizedBox(height: 12),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: _WaterTile(waterMl: waterMl, goal: wGoal, onAdd: onAddWater),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: InkWell(
              onTap: onSteps,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: p.surfaceSubtle.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(14)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const Icon(LucideIcons.footprints, size: 22, color: AppColors.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Steps', style: AppTypography.caption.copyWith(color: p.textSecondary)),
                        AnimatedCount(value: steps, style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w800, fontSize: 18)),
                      ]),
                    ),
                  ]),
                  const SizedBox(height: 10),
                  DashBar(value: steps / sGoal, height: 6),
                  const SizedBox(height: 6),
                  Text('${((steps / sGoal) * 100).clamp(0, 999).round()}% of ${_nf.format(sGoal)}',
                      style: AppTypography.caption.copyWith(color: p.textMuted, fontSize: 11)),
                ]),
              ),
            ),
          ),
        ]),
      ]),
    );
  }
}

class _WaterTile extends StatefulWidget {
  final int waterMl;
  final int goal;
  final Future<void> Function() onAdd;
  const _WaterTile({required this.waterMl, required this.goal, required this.onAdd});
  @override
  State<_WaterTile> createState() => _WaterTileState();
}

class _WaterTileState extends State<_WaterTile> {
  bool _busy = false;
  int _optimistic = 0; // shows the gulp instantly; cleared when the server total arrives
  int _splash = 0; // bumps to replay the "+250" bubble

  @override
  void didUpdateWidget(covariant _WaterTile old) {
    super.didUpdateWidget(old);
    if (widget.waterMl != old.waterMl) _optimistic = 0;
  }

  Future<void> _add() async {
    if (_busy) return;
    HapticFeedback.lightImpact();
    setState(() {
      _busy = true;
      _optimistic += 250;
      _splash++;
    });
    try {
      await widget.onAdd();
    } catch (_) {
      if (mounted) setState(() => _optimistic = 0);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ml = widget.waterMl + _optimistic;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: p.surfaceSubtle.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(14)),
      child: Row(children: [
        Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
          WaterBottle(fill: ml / widget.goal, width: 34, height: 64),
          if (_splash > 0)
            TweenAnimationBuilder<double>(
              key: ValueKey(_splash),
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 900),
              builder: (_, t, __) => Transform.translate(
                offset: Offset(0, -28 * t),
                child: Opacity(
                  opacity: (1 - t).clamp(0.0, 1.0),
                  child: Text('+250', style: AppTypography.caption.copyWith(color: AppColors.primary, fontWeight: FontWeight.w800)),
                ),
              ),
            ),
        ]),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Water', style: AppTypography.caption.copyWith(color: p.textSecondary)),
            AnimatedCount(
              value: ml,
              format: (v) => '${_nf.format(v)} ml',
              style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w800, fontSize: 16),
            ),
            Text('of ${(widget.goal / 1000).toStringAsFixed(1)} L', style: AppTypography.caption.copyWith(color: p.textMuted, fontSize: 11)),
            const SizedBox(height: 6),
            SizedBox(
              height: 30,
              child: OutlinedButton.icon(
                onPressed: _busy ? null : _add,
                icon: const Icon(LucideIcons.plus, size: 14),
                label: const Text('250 ml'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: const BorderSide(color: AppColors.primary),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  visualDensity: VisualDensity.compact,
                  textStyle: AppTypography.caption.copyWith(fontWeight: FontWeight.w700),
                  shape: const StadiumBorder(),
                ),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// A bottle whose water level rises smoothly and whose surface keeps a slow wave.
class WaterBottle extends StatefulWidget {
  final double fill; // 0..1
  final double width;
  final double height;
  const WaterBottle({super.key, required this.fill, this.width = 34, this.height = 64});
  @override
  State<WaterBottle> createState() => _WaterBottleState();
}

class _WaterBottleState extends State<WaterBottle> with SingleTickerProviderStateMixin {
  late final _wave = AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat();

  @override
  void dispose() {
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final still = MediaQuery.of(context).disableAnimations;
    if (still) _wave.stop();
    return Semantics(
      label: 'Water ${(widget.fill * 100).clamp(0, 100).round()} percent of goal',
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: widget.fill.clamp(0.0, 1.0)),
        duration: const Duration(milliseconds: 1200),
        curve: Curves.easeOutBack,
        builder: (_, level, __) => AnimatedBuilder(
          animation: _wave,
          builder: (_, __) => CustomPaint(
            size: Size(widget.width, widget.height),
            painter: _BottlePainter(level: level.clamp(0.0, 1.0), phase: _wave.value * 2 * math.pi, outline: p.borderStrong, water: AppColors.primary),
          ),
        ),
      ),
    );
  }
}

class _BottlePainter extends CustomPainter {
  final double level;
  final double phase;
  final Color outline;
  final Color water;
  _BottlePainter({required this.level, required this.phase, required this.outline, required this.water});

  Path _bottle(Size s) {
    final w = s.width, h = s.height;
    final neckW = w * 0.42, neckH = h * 0.16, capH = h * 0.08;
    final nx = (w - neckW) / 2;
    return Path()
      ..addRRect(RRect.fromLTRBR(nx - 1, 0, nx + neckW + 1, capH, const Radius.circular(2)))
      ..moveTo(nx, capH)
      ..lineTo(nx, capH + neckH)
      ..quadraticBezierTo(0, capH + neckH + h * 0.06, 0, capH + neckH + h * 0.16)
      ..lineTo(0, h - 6)
      ..quadraticBezierTo(0, h, 6, h)
      ..lineTo(w - 6, h)
      ..quadraticBezierTo(w, h, w, h - 6)
      ..lineTo(w, capH + neckH + h * 0.16)
      ..quadraticBezierTo(w, capH + neckH + h * 0.06, nx + neckW, capH + neckH)
      ..lineTo(nx + neckW, capH)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final body = _bottle(size);
    canvas.save();
    canvas.clipPath(body);
    // Water fills the body (below the neck) so 100% looks full, not overflowing.
    final top = size.height * 0.28;
    final surface = size.height - (size.height - top) * level;
    final amp = level <= 0 || level >= 1 ? 0.0 : 2.2;
    final wave = Path()..moveTo(0, size.height);
    for (double x = 0; x <= size.width; x += 1) {
      wave.lineTo(x, surface + math.sin(x / size.width * 2 * math.pi + phase) * amp);
    }
    wave
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(wave, Paint()..color = water.withValues(alpha: 0.85));
    // Soft highlight down the left side.
    canvas.drawRect(Rect.fromLTWH(size.width * 0.18, top, size.width * 0.1, size.height - top - 6), Paint()..color = Colors.white.withValues(alpha: 0.18));
    canvas.restore();
    canvas.drawPath(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = outline,
    );
  }

  @override
  bool shouldRepaint(_BottlePainter old) => old.level != level || old.phase != phase || old.outline != outline;
}

/// Latest recorded activities (GPS runs, walks, rides) with a link to the full history.
class RecentActivityCard extends ConsumerWidget {
  final VoidCallback onSeeAll;
  final VoidCallback onRecord;
  const RecentActivityCard({super.key, required this.onSeeAll, required this.onRecord});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final history = ref.watch(activityHistoryProvider(null));
    final items = history.items.take(3).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      DashSectionHeader('Recent Activity', action: 'See History', onAction: onSeeAll),
      const SizedBox(height: 8),
      if (!history.loadedOnce && history.loading)
        const SizedBox(height: 64, child: Center(child: CircularProgressIndicator(strokeWidth: 2)))
      else if (items.isEmpty)
        DashCard(
          onTap: onRecord,
          child: Row(children: [
            const DashIconBox(icon: LucideIcons.footprints),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('No activities yet', style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w700)),
                Text('Record a run or walk and it shows up here.', style: AppTypography.caption.copyWith(color: p.textSecondary)),
              ]),
            ),
            const Icon(LucideIcons.chevronRight, size: 18, color: AppColors.primary),
          ]),
        )
      else
        DashCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          onTap: onSeeAll,
          child: Column(children: [
            for (final (i, a) in items.indexed) ...[
              if (i > 0) Divider(height: 1, color: p.border),
              _ActivityRow(a: a),
            ],
          ]),
        ),
    ]);
  }
}

class _ActivityRow extends StatelessWidget {
  final Map<String, dynamic> a;
  const _ActivityRow({required this.a});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final kind = ActivityKind.fromApi(a['activity_type']?.toString() ?? '', sessionType: a['session_type']?.toString());
    final started = DateTime.tryParse(a['started_at']?.toString() ?? '')?.toLocal();
    final dist = a['distance_meters'] as num?;
    final moving = ((a['moving_seconds'] ?? a['duration_seconds']) as num? ?? 0).toInt();
    final pace = a['avg_pace_sec_per_km'] as num?;
    final parts = [
      if (dist != null && dist > 0) '${formatKm(dist)} km',
      if (moving > 0) '${(moving / 60).round()} min',
      if (pace != null && kind.showsPace) '${formatPace(pace.toInt())} /km',
    ];
    final icon = switch (kind) {
      ActivityKind.run || ActivityKind.indoorRun => LucideIcons.footprints,
      ActivityKind.walk => LucideIcons.personStanding,
      ActivityKind.hike => LucideIcons.mountain,
      ActivityKind.ride || ActivityKind.indoorRide => LucideIcons.bike,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(children: [
        DashIconBox(icon: icon),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(a['title']?.toString() ?? kind.label,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w700)),
            Text(parts.join(' • '), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.caption.copyWith(color: p.textSecondary)),
          ]),
        ),
        if (started != null) Text(_ago(started), style: AppTypography.caption.copyWith(color: p.textMuted, fontSize: 11)),
      ]),
    );
  }

  static String _ago(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 60) return '${math.max(1, d.inMinutes)}m ago';
    if (d.inHours < 24) return '${d.inHours}h ago';
    if (d.inDays == 1) return 'Yesterday';
    if (d.inDays < 7) return '${d.inDays} days ago';
    return DateFormat.MMMd().format(t);
  }
}

/// Floating AI coach button: orange disc with a soft pulsing halo.
class AiCoachFab extends StatefulWidget {
  final VoidCallback onTap;
  const AiCoachFab({super.key, required this.onTap});
  @override
  State<AiCoachFab> createState() => _AiCoachFabState();
}

class _AiCoachFabState extends State<AiCoachFab> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.of(context).disableAnimations;
    return Semantics(
      button: true,
      label: 'Ask AI Coach',
      child: SizedBox(
        width: 64,
        height: 64,
        child: Stack(alignment: Alignment.center, children: [
          if (!still)
            AnimatedBuilder(
              animation: _c,
              builder: (_, __) => Container(
                width: 52 + 12 * _c.value,
                height: 52 + 12 * _c.value,
                decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.primary.withValues(alpha: 0.30 * (1 - _c.value))),
              ),
            ),
          Material(
            color: AppColors.primary,
            shape: const CircleBorder(),
            elevation: 6,
            shadowColor: AppColors.primary.withValues(alpha: 0.5),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () {
                HapticFeedback.selectionClick();
                widget.onTap();
              },
              child: const SizedBox(width: 52, height: 52, child: Icon(LucideIcons.sparkles, color: Colors.white, size: 24)),
            ),
          ),
        ]),
      ),
    );
  }
}
