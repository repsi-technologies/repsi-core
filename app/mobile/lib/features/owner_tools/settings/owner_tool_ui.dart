import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/api/api_error.dart';
import '../../../shared/widgets/repsi_skeleton.dart';
import '../../../app/theme/app_spacing.dart';

/// Shared building blocks for the owner tool screens (settings, website, workouts):
/// a width-constrained page, titled section cards, small pills and a consistent snackbar.

const double kOwnerMaxWidth = 900;

String ownerErrorText(Object e, [String fallback = 'Something went wrong. Try again.']) =>
    e is ApiError ? e.message : fallback;

void showOwnerSnack(BuildContext context, String message, {bool error = false}) {
  final p = context.palette;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: error ? p.errorDark : null,
      content: Row(children: [
        Icon(error ? LucideIcons.circleAlert : LucideIcons.circleCheck, size: 18, color: Colors.white),
        const SizedBox(width: 10),
        Expanded(child: Text(message)),
      ]),
    ));
}

Future<bool> confirmOwnerAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: destructive ? AppColors.error : AppColors.primary),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return ok == true;
}

/// Centers content and caps it at [kOwnerMaxWidth] so tablets and desktop windows stay readable.
class OwnerPageWidth extends StatelessWidget {
  const OwnerPageWidth({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: kOwnerMaxWidth), child: child),
      );
}

/// A bordered surface card with an icon + title header.
class OwnerSectionCard extends StatelessWidget {
  const OwnerSectionCard({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    required this.child,
    this.tone,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget child;

  /// Accent colour for the header icon; destructive sections pass the error colour.
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final accent = tone ?? AppColors.primary;
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(color: tone == null ? p.border : accent.withValues(alpha: 0.45)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: accent.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppSpacing.radiusTile)),
            child: Icon(icon, size: 18, color: accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: AppTypography.sectionHeading.copyWith(color: p.text)),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(subtitle!, style: AppTypography.caption.copyWith(color: p.textMuted)),
              ],
            ]),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ]),
        const SizedBox(height: 16),
        child,
      ]),
    );
  }
}

enum OwnerPillTone { neutral, success, warning, error, info, brand }

class OwnerPill extends StatelessWidget {
  const OwnerPill(this.label, {super.key, this.tone = OwnerPillTone.neutral, this.icon});
  final String label;
  final OwnerPillTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (Color bg, Color fg) = switch (tone) {
      OwnerPillTone.success => (p.successSoft, p.successDark),
      OwnerPillTone.warning => (p.warningSoft, p.warningDark),
      OwnerPillTone.error => (p.errorSoft, p.errorDark),
      OwnerPillTone.info => (p.infoSoft, p.info),
      OwnerPillTone.brand => (AppColors.primary.withValues(alpha: 0.14), AppColors.primary),
      OwnerPillTone.neutral => (p.surfaceSubtle, p.textSecondary),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppSpacing.radiusPill)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 12, color: fg), const SizedBox(width: 4)],
        Text(label, style: AppTypography.caption.copyWith(fontSize: 11, fontWeight: FontWeight.w700, color: fg)),
      ]),
    );
  }
}

/// An inline notice (info / warning / error) used inside cards.
class OwnerNotice extends StatelessWidget {
  const OwnerNotice(this.message, {super.key, this.tone = OwnerPillTone.info});
  final String message;
  final OwnerPillTone tone;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (Color bg, Color fg, IconData icon) = switch (tone) {
      OwnerPillTone.warning => (p.warningSoft, p.warningDark, LucideIcons.triangleAlert),
      OwnerPillTone.error => (p.errorSoft, p.errorDark, LucideIcons.circleAlert),
      OwnerPillTone.success => (p.successSoft, p.successDark, LucideIcons.circleCheck),
      _ => (p.infoSoft, p.info, LucideIcons.info),
    };
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppSpacing.radiusLg)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 16, color: fg),
        const SizedBox(width: 8),
        Expanded(child: Text(message, style: AppTypography.bodySmall.copyWith(color: fg))),
      ]),
    );
  }
}

/// Placeholder while a screen loads: a header block and a few card-shaped skeletons.
class OwnerSkeletonPage extends StatelessWidget {
  const OwnerSkeletonPage({super.key, this.cards = 3});
  final int cards;

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          OwnerPageWidth(
            child: Column(children: [
              RepsiSkeleton(height: 92, borderRadius: BorderRadius.circular(AppSpacing.radiusLg)),
              for (var i = 0; i < cards; i++) ...[
                const SizedBox(height: 16),
                RepsiSkeleton(height: 180, borderRadius: BorderRadius.circular(AppSpacing.radiusLg)),
              ],
            ]),
          ),
        ],
      );
}
