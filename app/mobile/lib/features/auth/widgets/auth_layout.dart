import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';

import '../../../l10n/l10n.dart';
import '../../../shared/widgets/language_selector_sheet.dart';
import '../../../app/routes/route_names.dart';
import '../../../core/responsive/responsive.dart';
import '../../../shared/widgets/fade_in_photo.dart';
import '../../../shared/widgets/repsi_white_logo.dart';
import '../../../app/theme/repsi_palette.dart';

/// Who the screen speaks to. Changes the photo and the words, never who may sign in.
enum AuthAudience {
  everyone('assets/images/sign_in_gym.webp', Alignment(0, -0.4)),
  owner('assets/images/auth_owner.webp', Alignment(-0.1, -0.3)),
  trainer('assets/images/goals/trainer.jpg', Alignment(0, -0.4)),
  personal('assets/images/auth_personal.webp', Alignment(0, -0.5));

  const AuthAudience(this.photo, this.at);
  final String photo;
  final Alignment at;

  String title(BuildContext c) => switch (this) {
        everyone => c.l10n.authPhotoTitle,
        owner => c.l10n.authOwnerTitle,
        trainer => c.l10n.startTrainer,
        personal => c.l10n.authMeTitle,
      };
  String text(BuildContext c) => switch (this) {
        everyone => c.l10n.authPhotoText,
        owner => c.l10n.authOwnerText,
        trainer => c.l10n.startTrainerText,
        personal => c.l10n.authMeText,
      };
}

/// "Gym owner | Just me", above the sign-in options.
class AuthAudienceSwitch extends StatelessWidget {
  final AuthAudience value;
  final ValueChanged<AuthAudience>? onChanged;
  const AuthAudienceSwitch({super.key, required this.value, this.onChanged});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget option(AuthAudience a, IconData icon, String label) {
      final on = a == value;
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          child: InkWell(
            onTap: onChanged == null || on ? null : () => onChanged!(a),
            borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              decoration: BoxDecoration(
                color: on ? p.surface : Colors.transparent,
                borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
              ),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(icon, size: 18, color: on ? p.text : p.textSecondary),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(label,
                      style: AppTypography.labelLarge.copyWith(color: on ? p.text : p.textSecondary, height: 1.2)),
                ),
              ]),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: p.surfaceHover, borderRadius: BorderRadius.circular(AppSpacing.radiusPill)),
      child: Row(children: [
        option(AuthAudience.owner, Icons.storefront_rounded, context.l10n.authForOwner),
        option(AuthAudience.personal, Icons.directions_run_rounded, context.l10n.authForMe),
      ]),
    );
  }
}

/// Shared frame for the sign-in screens. Desktop: a gym photo on the left, the form centred on the
/// right. Phones: the form alone, or under the photo on the first screen ([photoHeader]), where
/// there is nothing to type and so no keyboard to make room for.
class AuthLayout extends StatelessWidget {
  final Widget child;
  final Widget? footer;
  final bool showBack;
  final Widget? leading;
  final bool photoHeader;
  final AuthAudience audience;

  const AuthLayout({
    super.key,
    required this.child,
    this.footer,
    this.showBack = true,
    this.leading,
    this.photoHeader = false,
    this.audience = AuthAudience.everyone,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvas = isDark ? AppColors.darkBackground : context.palette.background;

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: canvas,
        body: LayoutBuilder(builder: (context, outer) {
          if (outer.maxWidth >= Breakpoints.desktop) {
            return Row(
              children: [
                Expanded(flex: 5, child: AuthPhotoPanel(audience: audience)),
                Expanded(flex: 6, child: _form(context, centred: true, besidePhoto: true)),
              ],
            );
          }
          // Short screens and landscape keep the room for the buttons.
          if (photoHeader && outer.maxHeight >= 700 && outer.maxWidth < 600) {
            return Column(children: [
              SizedBox(height: outer.maxHeight * 0.3, child: AuthPhotoPanel(compact: true, audience: audience, showBack: showBack)),
              Expanded(child: _form(context, topBar: false)),
            ]);
          }
          return SizedBox.expand(child: _form(context, centred: outer.maxWidth >= 600));
        }),
      ),
    );
  }

  Widget _form(BuildContext context, {bool centred = false, bool topBar = true, bool besidePhoto = false}) => SafeArea(
        top: topBar,
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(AppSpacing.xxl, AppSpacing.sm, AppSpacing.xxl, AppSpacing.xxl),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - AppSpacing.xxl - AppSpacing.sm,
                  maxWidth: 440,
                ),
                // No IntrinsicHeight: it under-measures wrapped text and text fields by a fraction
                // of a pixel, which overflowed when the error banner appeared. With an unbounded
                // height the column sizes to max(minHeight, content), and spaceBetween shares out
                // any leftover space: the form sits in the middle and the footer at the bottom.
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    if (centred) ...[
                      _bar(context, showLeading: !besidePhoto),
                      Padding(padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxl), child: child),
                    ] else
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (topBar) ...[_bar(context), const SizedBox(height: 40)] else const SizedBox(height: 20),
                          child,
                        ],
                      ),
                    if (footer != null)
                      Padding(padding: const EdgeInsets.only(top: AppSpacing.xxl), child: footer!)
                    else if (centred)
                      const SizedBox(height: 48),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

  /// The photo already carries the logo, so next to it the bar leaves [leading] out.
  Widget _bar(BuildContext context, {bool showLeading = true}) => SizedBox(
        height: 48,
        child: Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: (showLeading ? leading : null) ??
                    (showBack && context.canPop()
                        ? _BackButton(onPressed: () => context.pop())
                        : const SizedBox.shrink()),
              ),
            ),
            const LanguageButton(),
          ],
        ),
      );
}

/// A gym photo with the logo and one line about Repsi. The left half of the desktop sign-in, and
/// with [compact] the top of the first screen on phones.
class AuthPhotoPanel extends StatelessWidget {
  final bool compact;
  final AuthAudience audience;
  final bool showBack;
  const AuthPhotoPanel({super.key, this.compact = false, this.audience = AuthAudience.everyone, this.showBack = false});

  @override
  Widget build(BuildContext context) {
    final pad = compact ? AppSpacing.xxl : 48.0;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: compact ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Material(
        color: AppColors.ink,
        clipBehavior: Clip.antiAlias,
        borderRadius: compact
            ? const BorderRadius.vertical(bottom: Radius.circular(AppSpacing.radiusSheet))
            : const BorderRadius.horizontal(right: Radius.circular(AppSpacing.radiusSheet)),
        child: Stack(
          fit: StackFit.expand,
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              layoutBuilder: (current, previous) =>
                  Stack(fit: StackFit.expand, children: [...previous, if (current != null) current]),
              child: Image.asset(
                audience.photo,
                key: ValueKey(audience),
                fit: BoxFit.cover,
                alignment: compact ? Alignment(audience.at.x, -0.72) : audience.at,
                excludeFromSemantics: true,
                frameBuilder: fadeInPhoto,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
            // Dark at the top for the logo and at the bottom for the words, clear in the middle.
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0, 0.28, 0.45, 1],
                  colors: [Color(0xB30A0A0A), Color(0x000A0A0A), Color(0x1A0A0A0A), Color(0xE60A0A0A)],
                ),
              ),
            ),
            SafeArea(
              bottom: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(pad, compact ? AppSpacing.sm : 36, compact ? AppSpacing.md : pad, compact ? 20 : 48),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      if (showBack && context.canPop())
                        IconButton(
                          tooltip: context.l10n.commonBack,
                          onPressed: () => context.pop(),
                          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                        ),
                      InkWell(
                        onTap: () => context.go(RouteNames.welcome),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: RepsiWhiteLogo(height: compact ? 24 : 28),
                        ),
                      ),
                      const Spacer(),
                      if (compact) const LanguageButton(color: Colors.white),
                    ]),
                    Expanded(
                      child: Align(
                        alignment: Alignment.bottomLeft,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 500),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Flexible(
                                child: Text(
                                  audience.title(context),
                                  overflow: TextOverflow.fade,
                                  style: AppTypography.display.copyWith(
                                    fontSize: compact ? 30 : 52,
                                    height: 1.08,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              if (!compact) ...[
                                const SizedBox(height: 16),
                                Text(
                                  audience.text(context),
                                  style: AppTypography.body
                                      .copyWith(fontSize: 17, height: 1.5, color: const Color(0xDEFFFFFF)),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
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
              fontWeight: FontWeight.w700,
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
