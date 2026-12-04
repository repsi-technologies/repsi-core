import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_typography.dart';
import '../../app/theme/repsi_palette.dart';

/// Building blocks for the dark, single-accent dashboard look (home and the main tabs):
/// rounded bordered cards, orange icons, section headers with an orange action link.

final _nf = NumberFormat.decimalPattern();

/// Big page title with optional orange icon actions on the right (tab screens).
class DashPageHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  const DashPageHeader(this.title, {super.key, this.subtitle, this.actions = const []});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: AppTypography.heading.copyWith(fontSize: 24, fontWeight: FontWeight.w800, color: p.text)),
            if (subtitle != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(subtitle!, style: AppTypography.caption.copyWith(color: p.textSecondary)),
              ),
          ]),
        ),
        ...actions,
      ]),
    );
  }
}

/// Orange icon button for [DashPageHeader].
class DashHeaderAction extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final String? label;
  const DashHeaderAction({super.key, required this.icon, required this.tooltip, required this.onTap, this.label});

  @override
  Widget build(BuildContext context) {
    if (label != null) {
      return TextButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 16, color: AppColors.primary),
        label: Text(label!, style: AppTypography.caption.copyWith(color: AppColors.primary, fontWeight: FontWeight.w700)),
      );
    }
    return IconButton(tooltip: tooltip, onPressed: onTap, icon: Icon(icon, color: AppColors.primary, size: 22));
  }
}

/// Small rounded pill: orange-tinted when [active].
class DashPill extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool active;
  const DashPill(this.label, {super.key, this.icon, this.active = true});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: active ? p.primarySoft : p.surfaceSubtle, borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 12, color: active ? AppColors.primary : p.textMuted), const SizedBox(width: 4)],
        Text(label, style: AppTypography.caption.copyWith(color: active ? AppColors.primary : p.textSecondary, fontWeight: FontWeight.w700, fontSize: 11)),
      ]),
    );
  }
}

/// Orange-filled (selected) or outlined choice tile with an icon above the label.
class DashChoiceTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool filled;
  final VoidCallback onTap;
  const DashChoiceTile({super.key, required this.icon, required this.label, required this.onTap, this.filled = false});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fg = filled ? Colors.white : p.text;
    return Material(
      color: filled ? AppColors.primary : p.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: filled ? AppColors.primary : p.border),
          ),
          child: Column(children: [
            Icon(icon, size: 20, color: filled ? Colors.white : AppColors.primary),
            const SizedBox(height: 4),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.caption.copyWith(color: fg, fontWeight: FontWeight.w700)),
          ]),
        ),
      ),
    );
  }
}

/// A row in a settings-style list: orange icon, title, optional subtitle/trailing, chevron.
class DashListRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  const DashListRow({super.key, required this.icon, required this.title, this.subtitle, this.trailing, this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(children: [
          Icon(icon, size: 20, color: AppColors.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: AppTypography.bodySmall.copyWith(color: p.text, fontWeight: FontWeight.w600)),
              if (subtitle != null) Text(subtitle!, style: AppTypography.caption.copyWith(color: p.textSecondary)),
            ]),
          ),
          if (trailing != null) trailing!,
          if (onTap != null) ...[const SizedBox(width: 4), Icon(LucideIcons.chevronRight, size: 18, color: p.textMuted)],
        ]),
      ),
    );
  }
}

/// Counts up to [value] whenever it changes.
class AnimatedCount extends StatelessWidget {
  final int value;
  final TextStyle style;
  final String Function(int)? format;
  const AnimatedCount({super.key, required this.value, required this.style, this.format});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(end: value.toDouble()),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (_, v, __) => Text((format ?? _nf.format)(v.round()), style: style),
      );
}

/// Progress bar that fills smoothly.
class DashBar extends StatelessWidget {
  final double value;
  final double height;
  const DashBar({super.key, required this.value, this.height = 8});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: value.clamp(0.0, 1.0)),
        duration: const Duration(milliseconds: 1000),
        curve: Curves.easeOutCubic,
        builder: (_, v, __) => LinearProgressIndicator(
          value: v,
          minHeight: height,
          backgroundColor: p.surfaceSubtle,
          valueColor: const AlwaysStoppedAnimation(AppColors.primary),
        ),
      ),
    );
  }
}

class DashCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  const DashCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final light = Theme.of(context).brightness == Brightness.light;
    // Light mode: white cards on a warm off-white page need a soft lift, not just a hairline,
    // or the page reads flat and washed out. Dark mode keeps the border only.
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: light
            ? const [
                BoxShadow(color: Color(0x0A17191C), blurRadius: 2, offset: Offset(0, 1)),
                BoxShadow(color: Color(0x0F17191C), blurRadius: 18, offset: Offset(0, 6)),
              ]
            : null,
      ),
      child: Material(
        color: p.surface,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: light ? p.border.withValues(alpha: 0.7) : p.border),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

class DashSectionHeader extends StatelessWidget {
  final String title;
  final String? action;
  final VoidCallback? onAction;
  const DashSectionHeader(this.title, {super.key, this.action, this.onAction});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      children: [
        Expanded(child: Text(title, style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w700, fontSize: 16))),
        if (action != null)
          InkWell(
            onTap: onAction,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(action!, style: AppTypography.caption.copyWith(color: AppColors.primary, fontWeight: FontWeight.w700)),
                const SizedBox(width: 2),
                const Icon(LucideIcons.arrowRight, size: 14, color: AppColors.primary),
              ]),
            ),
          ),
      ],
    );
  }
}

class DashIconBox extends StatelessWidget {
  final IconData icon;
  const DashIconBox({super.key, required this.icon});
  @override
  Widget build(BuildContext context) => Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(color: context.palette.primarySoft, borderRadius: BorderRadius.circular(12)),
        child: Icon(icon, color: AppColors.primary, size: 22),
      );
}

