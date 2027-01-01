import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_typography.dart';
import '../../app/theme/repsi_palette.dart';
import 'exercise_guides.g.dart';
import 'home_guides.dart';
import '../../app/theme/app_spacing.dart';

/// Start/end photos come from free-exercise-db (public domain) through jsDelivr's CDN, which
/// sends CORS headers so they load in the web app too. Offline, the icon fallback shows.
const _cdn = 'https://cdn.jsdelivr.net/gh/yuhonas/free-exercise-db@main/exercises';

String exerciseFrameUrl(String mediaId, int frame) => '$_cdn/$mediaId/$frame.jpg';

final Map<String, ExerciseGuide> _byLower = {
  for (final e in {...exerciseGuides, ...homeGuides}.entries) e.key.toLowerCase(): e.value,
};

/// The guide for a library exercise, matched case-insensitively. Custom exercises have none.
ExerciseGuide? guideFor(String name) => _byLower[name.trim().toLowerCase()];

/// Looping two-frame demo of an exercise (start position ↔ end position), like a short GIF.
class ExerciseDemo extends StatefulWidget {
  final String name;
  final double size;
  final bool animate;
  final BorderRadius? radius;
  const ExerciseDemo({super.key, required this.name, this.size = 56, this.animate = true, this.radius});

  @override
  State<ExerciseDemo> createState() => _ExerciseDemoState();
}

class _ExerciseDemoState extends State<ExerciseDemo> {
  Timer? _timer;
  int _frame = 0;

  @override
  void initState() {
    super.initState();
    if (widget.animate && guideFor(widget.name) != null) {
      _timer = Timer.periodic(const Duration(milliseconds: 900), (_) {
        if (mounted) setState(() => _frame = 1 - _frame);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final guide = guideFor(widget.name);
    final radius = widget.radius ?? BorderRadius.circular(AppSpacing.radiusLg);
    Widget fallback() => Container(
          color: p.primarySoft,
          alignment: Alignment.center,
          child: Icon(LucideIcons.dumbbell, size: widget.size * 0.4, color: AppColors.primary),
        );
    return ClipRRect(
      borderRadius: radius,
      child: SizedBox.square(
        dimension: widget.size,
        child: guide == null
            ? fallback()
            : Stack(fit: StackFit.expand, children: [
                // Both frames stay mounted so switching never flashes while loading.
                for (final f in const [0, 1])
                  AnimatedOpacity(
                    opacity: f == _frame ? 1 : 0,
                    duration: const Duration(milliseconds: 250),
                    child: Image.network(
                      exerciseFrameUrl(guide.mediaId, f),
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                      cacheWidth: (widget.size * 3).round(),
                      errorBuilder: (context, error, stack) => fallback(),
                      loadingBuilder: (_, child, progress) => progress == null ? child : Container(color: p.surfaceSecondary),
                    ),
                  ),
              ]),
      ),
    );
  }
}

String _cap(String s) => s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

/// Bottom sheet: big looping demo, level, muscles and step-by-step form cues.
Future<void> showExerciseGuide(BuildContext context, String name) {
  final guide = guideFor(name);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) {
      final p = ctx.palette;
      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.8,
        maxChildSize: 0.95,
        builder: (_, scroll) => ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          children: [
            Text(name, style: AppTypography.heading.copyWith(fontSize: 22, fontWeight: FontWeight.w800, color: p.text)),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (_, c) => ExerciseDemo(name: name, size: c.maxWidth.clamp(0, 420).toDouble(), radius: BorderRadius.circular(AppSpacing.radiusLg)),
            ),
            const SizedBox(height: 14),
            if (guide == null)
              Text('No demo for this exercise yet. Move slowly and with control, and stop if anything hurts.',
                  style: AppTypography.body.copyWith(color: p.textSecondary))
            else ...[
              Wrap(spacing: 8, runSpacing: 8, children: [
                Chip(
                  avatar: const Icon(LucideIcons.signal, size: 14, color: AppColors.primary),
                  label: Text(_cap(guide.level)),
                  visualDensity: VisualDensity.compact,
                ),
                for (final m in guide.muscles)
                  Chip(label: Text(_cap(m)), visualDensity: VisualDensity.compact),
              ]),
              const SizedBox(height: 14),
              Text('How to do it', style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              for (final (i, step) in guide.steps.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    CircleAvatar(
                      radius: 11,
                      backgroundColor: p.primarySoft,
                      child: Text('${i + 1}', style: AppTypography.caption.copyWith(color: context.palette.primaryDark, fontWeight: FontWeight.w800)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Text(step, style: AppTypography.body.copyWith(color: p.text, height: 1.4))),
                  ]),
                ),
              Text('Demo photos: free-exercise-db (public domain).',
                  style: AppTypography.caption.copyWith(color: p.textMuted, fontSize: 11)),
            ],
          ],
        ),
      );
    },
  );
}
