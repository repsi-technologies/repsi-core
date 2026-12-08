import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';

import '../../../l10n/l10n.dart';
import '../../../shared/widgets/language_selector_sheet.dart';
import '../../../app/routes/route_names.dart';
import '../../../core/responsive/responsive.dart';
import '../../../shared/widgets/repsi_white_logo.dart';
import '../../public/landing/widgets/product_previews.dart';
import '../../../app/theme/repsi_palette.dart';
/// Shared frame for the sign-in screens: a quiet canvas with one warm wash in the corner, a
/// predictable back button, and content that scrolls above the keyboard with [footer] kept at the
/// bottom on tall screens.
class AuthLayout extends StatelessWidget {
  final Widget child;
  final Widget? footer;
  final bool showBack;
  final Widget? leading;

  const AuthLayout({super.key, required this.child, this.footer, this.showBack = true, this.leading});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvas = isDark ? AppColors.darkBackground : context.palette.surface;

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: canvas,
        // A plain, quiet canvas: no glow or gradient wash, so the form carries the page.
        body: LayoutBuilder(builder: (context, outer) {
          final form = SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(AppSpacing.xxl, AppSpacing.sm, AppSpacing.xxl, AppSpacing.xxl),
                // Phone-width column, centred on tablets and in landscape.
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight - AppSpacing.xxl - AppSpacing.sm,
                      maxWidth: 440,
                    ),
                    // No IntrinsicHeight: it under-measures wrapped text and text fields by a fraction
                    // of a pixel, which overflowed when the error banner appeared. With an unbounded
                    // height the column sizes to max(minHeight, content), and spaceBetween pushes the
                    // footer to the bottom of any leftover space.
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SizedBox(
                              height: 48,
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Align(
                                      alignment: Alignment.centerLeft,
                                      child: leading ??
                                          (showBack && context.canPop()
                                              ? _BackButton(onPressed: () => context.pop())
                                              : const SizedBox.shrink()),
                                    ),
                                  ),
                                  const LanguageButton(),
                                ],
                              ),
                            ),
                            const SizedBox(height: 40),
                            child,
                          ],
                        ),
                        if (footer != null)
                          Padding(padding: const EdgeInsets.only(top: AppSpacing.xxl), child: footer!),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
          // Desktop: brand panel on the left, the form on the right. Phones/tablets: form only.
          if (outer.maxWidth < Breakpoints.desktop) return SizedBox.expand(child: form);
          return Row(
            children: [
              Expanded(flex: 5, child: AuthBrandPanel(dense: outer.maxWidth < 1280)),
              Expanded(flex: 6, child: form),
            ],
          );
        }),
      ),
    );
  }
}

/// The left half of the desktop sign-in screens: what REPSI is, with a product preview, so a
/// 1440px window is not a phone-width form floating in black.
class AuthBrandPanel extends StatelessWidget {
  final bool dense;
  const AuthBrandPanel({super.key, this.dense = false});

  @override
  Widget build(BuildContext context) {
    final base = AppTypography.display.copyWith(
      fontSize: dense ? 38 : 46,
      height: 1.06,
      fontWeight: FontWeight.w700,
      letterSpacing: -1.4,
      color: AppColors.inkText,
    );
    return Container(
      // Opaque stops only: a gradient replaces `color`, so a translucent stop let the page canvas
      // through (a pink wash in light mode, brown in dark). Same deep ink in both themes.
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0.6, 0.5),
          radius: 1.0,
          colors: [Color(0xFF221613), AppColors.ink],
        ),
      ),
      padding: EdgeInsets.fromLTRB(dense ? 40 : 56, 40, dense ? 40 : 56, 36),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => context.go(RouteNames.welcome),
            borderRadius: BorderRadius.circular(8),
            child: const Padding(padding: EdgeInsets.all(4), child: RepsiWhiteLogo(height: 26)),
          ),
          const Spacer(),
          Text.rich(
            TextSpan(children: [
              const TextSpan(text: 'Your Fitness.\nYour Community.\n'),
              TextSpan(text: 'Your Progress.', style: base.copyWith(color: AppColors.primaryBright)),
            ]),
            style: base,
          ),
          const SizedBox(height: 16),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Text(
              'Run your gym, train your members and track your own progress, in one app.',
              style: AppTypography.body.copyWith(fontSize: 16, height: 1.55, color: AppColors.inkTextSecondary),
            ),
          ),
          const SizedBox(height: 32),
          const Expanded(
            flex: 3,
            child: Align(alignment: Alignment.centerLeft, child: ProductPreviewFrame(child: InsightsPreview())),
          ),
          const Spacer(),
          Text(
            'Gym owners · trainers · members · individuals',
            style: AppTypography.caption.copyWith(color: AppColors.inkTextSecondary, letterSpacing: 0.2),
          ),
        ],
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  final VoidCallback onPressed;

  const _BackButton({required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return IconButton(
      tooltip: context.l10n.commonBack,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        fixedSize: const Size.square(44),
        side: BorderSide(color: isDark ? AppColors.darkBorder : context.palette.border),
        backgroundColor: isDark ? AppColors.darkSurface : context.palette.surface,
      ),
      icon: Icon(Icons.arrow_back_rounded, size: 20, color: isDark ? AppColors.darkText : context.palette.text),
    );
  }
}

/// Page title and supporting line used at the top of every sign-in step.
class AuthHeading extends StatelessWidget {
  final String title;
  final Widget? subtitle;

  const AuthHeading({super.key, required this.title, this.subtitle});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: AppTypography.display.copyWith(
              fontSize: 30,
              height: 1.15,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.8,
              color: isDark ? AppColors.darkText : context.palette.text,
            ),
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: AppSpacing.sm),
          DefaultTextStyle.merge(
            style: AppTypography.body.copyWith(color: isDark ? AppColors.darkTextSecondary : context.palette.textSecondary),
            child: subtitle!,
          ),
        ],
      ],
    );
  }
}

/// "+91" with a small flag, used as the prefix of the mobile number field.
class IndiaDialCode extends StatelessWidget {
  const IndiaDialCode({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(left: 14, right: 10),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const _IndiaFlag(),
          const SizedBox(width: 8),
          Text(
            '+91',
            style: AppTypography.body.copyWith(
              fontWeight: FontWeight.w600,
              color: isDark ? AppColors.darkText : context.palette.text,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(width: 10),
          Container(width: 1, height: 22, color: isDark ? AppColors.darkBorder : context.palette.border),
        ],
      ),
    );
  }
}

class _IndiaFlag extends StatelessWidget {
  const _IndiaFlag();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'India',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(2),
        child: SizedBox(
          width: 22,
          height: 15,
          child: Column(
            children: [
              Expanded(child: Container(color: const Color(0xFFFF9933))),
              Expanded(
                child: Container(
                  color: Colors.white,
                  alignment: Alignment.center,
                  child: Container(
                    width: 4,
                    height: 4,
                    decoration: BoxDecoration(
                        shape: BoxShape.circle, border: Border.all(color: const Color(0xFF000080), width: 0.8)),
                  ),
                ),
              ),
              Expanded(child: Container(color: const Color(0xFF138808))),
            ],
          ),
        ),
      ),
    );
  }
}
