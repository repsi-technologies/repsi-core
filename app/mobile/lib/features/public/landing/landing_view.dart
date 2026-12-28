import '../../../l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/routes/route_names.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/responsive/responsive.dart';
import '../../../shared/widgets/language_selector_sheet.dart';
import '../../../shared/widgets/repsi_white_logo.dart';
import 'widgets/product_previews.dart';
import '../../../app/theme/app_spacing.dart';

/// The first screen for signed-out visitors. Phones see [_MobileWelcome] (one button into
/// sign-in); tablet and web keep the full page with the gym owner / individual journeys.
class LandingView extends StatelessWidget {
  const LandingView({super.key});

  static void startAs(BuildContext context, String accountType) {
    HapticFeedback.selectionClick();
    context.push(RouteNames.signupAs(accountType));
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: AppColors.ink,
      ),
      child: Scaffold(
        backgroundColor: AppColors.ink,
        body: LayoutBuilder(
          builder: (context, constraints) {
            final device = Breakpoints.of(constraints.maxWidth);
            // Phones get one calm screen with one button; the long marketing page is for web.
            if (device == DeviceClass.mobile) return const _MobileWelcome();
            final desktop = device == DeviceClass.desktop || device == DeviceClass.wide;
            final gutter = switch (device) {
              DeviceClass.mobile => 20.0,
              DeviceClass.tablet => 32.0,
              _ => 56.0,
            };
            return Stack(
              children: [
                const Positioned.fill(child: _Glow()),
                SafeArea(
                  child: SingleChildScrollView(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1280),
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: gutter),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _TopBar(compact: device == DeviceClass.mobile),
                              SizedBox(height: desktop ? 56 : 28),
                              if (desktop) const _DesktopHero() else _StackedHero(tablet: device == DeviceClass.tablet),
                              SizedBox(height: desktop ? 96 : 56),
                              _Audiences(columns: desktop ? 3 : (device == DeviceClass.tablet ? 2 : 1)),
                              SizedBox(height: desktop ? 72 : 48),
                              const _Footer(),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

// ─── Top bar ──────────────────────────────────────────────────────────────

class _TopBar extends StatelessWidget {
  final bool compact;
  const _TopBar({required this.compact});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 64,
      child: Row(
        children: [
          const RepsiWhiteLogo(height: 28),
          const Spacer(),
          // Very narrow phones with large text: the sign-in screens still offer the language.
          if (MediaQuery.sizeOf(context).width >= 360) ...[
            const LanguageButton(color: AppColors.inkText),
            const SizedBox(width: 4),
          ],
          TextButton(
            onPressed: () => context.push(RouteNames.login),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.inkText,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              textStyle: AppTypography.button.copyWith(fontSize: 14),
            ),
            child: const Text('Log in'),
          ),
          if (!compact) ...[
            const SizedBox(width: 8),
            FilledButton(
              onPressed: () => context.push(RouteNames.getStarted),
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: AppColors.ink,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusButton)),
                textStyle: AppTypography.button.copyWith(fontSize: 14),
              ),
              child: const Text('Get started'),
            ),
          ],
        ],
      ),
    );
  }
}

// ─── Hero ─────────────────────────────────────────────────────────────────

class _DesktopHero extends StatelessWidget {
  const _DesktopHero();

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const Expanded(
          flex: 11,
          child: _Reveal(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Eyebrow(),
                SizedBox(height: 22),
                _Headline(size: 60),
                SizedBox(height: 20),
                _Lede(maxWidth: 520),
                SizedBox(height: 36),
                _RoleCards(horizontal: true),
                SizedBox(height: 20),
                _MemberHint(),
              ],
            ),
          ),
        ),
        const SizedBox(width: 48),
        Expanded(
          flex: 9,
          child: _Reveal(delay: const Duration(milliseconds: 120), child: const _Showcase(height: 540)),
        ),
      ],
    );
  }
}

class _StackedHero extends StatelessWidget {
  final bool tablet;
  const _StackedHero({required this.tablet});

  @override
  Widget build(BuildContext context) {
    return _Reveal(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Eyebrow(),
          const SizedBox(height: 16),
          _Headline(size: tablet ? 48 : 36),
          const SizedBox(height: 14),
          const _Lede(maxWidth: 560),
          const SizedBox(height: 28),
          _RoleCards(horizontal: tablet),
          const SizedBox(height: 16),
          const _MemberHint(),
          const SizedBox(height: 40),
          _Showcase(height: tablet ? 440 : 340),
        ],
      ),
    );
  }
}

class _Eyebrow extends StatelessWidget {
  const _Eyebrow();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(color: AppColors.primaryBright, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
            'One platform · two experiences',
            style: AppTypography.caption.copyWith(
              color: AppColors.primaryBright,
              fontWeight: FontWeight.w600,
              fontSize: 12.5,
            ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Headline extends StatelessWidget {
  final double size;
  const _Headline({required this.size});

  @override
  Widget build(BuildContext context) {
    final base = AppTypography.display.copyWith(
      fontSize: size,
      height: 1.04,
      fontWeight: FontWeight.w700,
      color: AppColors.inkText,
    );
    return Semantics(
      header: true,
      child: Text.rich(
        TextSpan(children: [
          const TextSpan(text: 'Your Fitness.\nYour Community.\n'),
          TextSpan(text: 'Your Progress.', style: base.copyWith(color: AppColors.primaryBright)),
        ]),
        style: base,
      ),
    );
  }
}

class _Lede extends StatelessWidget {
  final double maxWidth;
  const _Lede({required this.maxWidth});

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Text(
        'One platform to run your gym, train your members, and track your own fitness journey: '
        'check-ins, memberships, payments, workouts, runs and meals.',
        style: AppTypography.body.copyWith(fontSize: 17, height: 1.55, color: AppColors.inkTextSecondary),
      ),
    );
  }
}

class _MemberHint extends StatelessWidget {
  const _MemberHint();

  @override
  Widget build(BuildContext context) {
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 6,
      children: [
        Text(
          'Member of a gym on REPSI?',
          style: AppTypography.bodySmall.copyWith(color: AppColors.inkTextSecondary),
        ),
        _InlineLink(label: 'Sign in with the number your gym has', onTap: () => context.push(RouteNames.login)),
      ],
    );
  }
}

// ─── Role entry points ────────────────────────────────────────────────────

class _RoleCards extends StatelessWidget {
  final bool horizontal;
  const _RoleCards({required this.horizontal});

  @override
  Widget build(BuildContext context) {
    final owner = RoleChoiceCard(
      icon: LucideIcons.building2,
      title: 'I\'m a Gym Owner',
      body: 'Manage your gym, members, trainers and business.',
      onTap: () => LandingView.startAs(context, 'gym_owner'),
    );
    final individual = RoleChoiceCard(
      icon: LucideIcons.activity,
      title: 'I\'m an Individual',
      body: 'Track workouts, build habits and reach your fitness goals.',
      onTap: () => LandingView.startAs(context, 'independent'),
    );
    final trainer = RoleChoiceCard(
      icon: LucideIcons.clipboardList,
      title: context.l10n.startTrainer,
      body: context.l10n.startTrainerText,
      onTap: () => LandingView.startAs(context, 'trainer'),
    );
    if (!horizontal) {
      return Column(children: [owner, const SizedBox(height: 12), trainer, const SizedBox(height: 12), individual]);
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: owner), const SizedBox(width: 14), Expanded(child: trainer), const SizedBox(width: 14), Expanded(child: individual),
        ],
      ),
    );
  }
}

/// A large, tappable choice used on the landing page and the account-type step.
/// Lifts and lights its border on hover (desktop) and focus (keyboard).
class RoleChoiceCard extends StatefulWidget {
  final IconData icon;
  final String title;
  final String body;
  final VoidCallback onTap;
  final bool onInk;

  /// A photo across the top of the card, when there is room for one.
  final String? photo;

  const RoleChoiceCard({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    required this.onTap,
    this.onInk = true,
    this.photo,
  });

  @override
  State<RoleChoiceCard> createState() => _RoleChoiceCardState();
}

class _RoleChoiceCardState extends State<RoleChoiceCard> {
  bool _hover = false;
  bool _focus = false;

  @override
  Widget build(BuildContext context) {
    final lit = _hover || _focus;
    final dark = widget.onInk || Theme.of(context).brightness == Brightness.dark;
    final surface = dark ? AppColors.inkSurface : Colors.white;
    final border = lit ? AppColors.primary : (dark ? AppColors.inkBorder : AppColors.surface);
    final text = dark ? AppColors.inkText : AppColors.text;
    final secondary = dark ? AppColors.inkTextSecondary : AppColors.textSecondary;
    final accent = dark ? AppColors.primaryBright : AppColors.primaryDark;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return Semantics(
      button: true,
      label: '${widget.title}. ${widget.body}',
      excludeSemantics: true,
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        onShowHoverHighlight: (v) => setState(() => _hover = v),
        onShowFocusHighlight: (v) => setState(() => _focus = v),
        actions: {ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => widget.onTap())},
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            transform: Matrix4.translationValues(0, lit && !reduceMotion ? -3 : 0, 0),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
              border: Border.all(color: border, width: lit ? 1.5 : 1),
              boxShadow: lit
                  ? [BoxShadow(color: AppColors.primary.withValues(alpha: 0.22), blurRadius: 32, offset: const Offset(0, 12))]
                  : const [],
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              if (widget.photo != null)
                SizedBox(
                  height: 116,
                  child: Image.asset(
                    widget.photo!,
                    fit: BoxFit.cover,
                    alignment: const Alignment(0, -0.45),
                    excludeFromSemantics: true,
                    errorBuilder: (_, __, ___) => const ColoredBox(color: AppColors.tealSoft),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: lit ? 0.22 : 0.14),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusTile),
                  ),
                  child: Icon(widget.icon, color: accent, size: 22),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title,
                        style: AppTypography.heading.copyWith(fontSize: 18, fontWeight: FontWeight.w700, color: text),
                      ),
                      const SizedBox(height: 6),
                      Text(widget.body, style: AppTypography.bodySmall.copyWith(height: 1.45, color: secondary)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                AnimatedSlide(
                  duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 180),
                  offset: Offset(lit ? 0.2 : 0, 0),
                  child: Icon(Icons.arrow_forward_rounded, color: lit ? accent : secondary, size: 20),
                ),
              ],
            ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

// ─── Product showcase ─────────────────────────────────────────────────────

class _Showcase extends StatelessWidget {
  final double height;
  const _Showcase({required this.height});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: const ProductPreviewFrame(
        child: SizedBox(
          width: 600,
          height: 560,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(right: 0, top: 0, child: InsightsPreview()),
              Positioned(left: 0, bottom: 0, child: PassPreview()),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Who it's for ─────────────────────────────────────────────────────────

class _Audiences extends StatelessWidget {
  final int columns;
  const _Audiences({required this.columns});

  static const _items = [
    (
      LucideIcons.building2,
      'For gym owners',
      'Members, memberships and renewals, payments and approvals, attendance, trainers and reports.'
    ),
    (
      LucideIcons.activity,
      'For individuals',
      'Workouts and plans, GPS runs and rides, steps, meals and water, progress and personal records.'
    ),
    (
      LucideIcons.qrCode,
      'For gym members',
      'Your gym pass and check-in, membership and payments, workouts from your trainer.'
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final cards = [
      for (final (icon, title, body) in _items)
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: AppColors.inkSurface.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
            border: Border.all(color: AppColors.inkBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: AppColors.primaryBright, size: 22),
              const SizedBox(height: 14),
              Text(title, style: AppTypography.heading.copyWith(fontSize: 17, color: AppColors.inkText)),
              const SizedBox(height: 8),
              Text(body, style: AppTypography.bodySmall.copyWith(height: 1.5, color: AppColors.inkTextSecondary)),
            ],
          ),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Built for everyone in the gym, and everyone without one.',
          style: AppTypography.heading.copyWith(fontSize: columns == 1 ? 22 : 28, color: AppColors.inkText),
        ),
        const SizedBox(height: 24),
        LayoutBuilder(builder: (context, constraints) {
          const gap = 16.0;
          final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [for (final c in cards) SizedBox(width: width, child: c)],
          );
        }),
      ],
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 24),
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.inkBorder))),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: 12,
        spacing: 24,
        children: [
          Text('© REPSI', style: AppTypography.bodySmall.copyWith(color: AppColors.inkTextSecondary)),
          Wrap(spacing: 20, children: [
            _InlineLink(label: 'Log in', onTap: () => context.push(RouteNames.login)),
            _InlineLink(label: 'Create an account', onTap: () => context.push(RouteNames.getStarted)),
          ]),
        ],
      ),
    );
  }
}

class _InlineLink extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _InlineLink({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        child: Text(
          label,
          style: AppTypography.bodySmall.copyWith(color: AppColors.primaryBright, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

// ─── Atmosphere & motion ──────────────────────────────────────────────────

class _Glow extends StatelessWidget {
  const _Glow();

  @override
  Widget build(BuildContext context) {
    return const IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0.7, -0.6),
            radius: 0.9,
            colors: [Color(0x33FF6A2B), Color(0x000F4A4C)],
          ),
        ),
      ),
    );
  }
}

/// Fades and lifts its child in once, unless the system asks for reduced motion.
class _Reveal extends StatefulWidget {
  final Widget child;
  final Duration delay;
  const _Reveal({required this.child, this.delay = Duration.zero});

  @override
  State<_Reveal> createState() => _RevealState();
}

class _RevealState extends State<_Reveal> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));
  late final Animation<double> _t = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c.status == AnimationStatus.dismissed) {
      if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
        _c.value = 1;
      } else {
        Future.delayed(widget.delay, () {
          if (mounted) _c.forward();
        });
      }
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _t,
      builder: (context, child) => Opacity(
        opacity: _t.value,
        child: Transform.translate(offset: Offset(0, 16 * (1 - _t.value)), child: child),
      ),
      child: widget.child,
    );
  }
}

/// Phone welcome: brand, three things REPSI does, one "Get started" button that opens the
/// role-neutral sign-in. The role question comes after sign-in, only for new accounts.
class _MobileWelcome extends StatelessWidget {
  const _MobileWelcome();

  @override
  Widget build(BuildContext context) {
    Widget feature(IconData icon, String title, String body) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Row(children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(AppSpacing.radiusTile)),
              child: Icon(icon, color: AppColors.primaryBright, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: AppTypography.labelLarge.copyWith(color: AppColors.inkText, fontWeight: FontWeight.w700)),
                Text(body, style: AppTypography.caption.copyWith(color: AppColors.inkTextSecondary, height: 1.35)),
              ]),
            ),
          ]),
        );

    return Stack(children: [
      const Positioned.fill(child: _Glow()),
      SafeArea(
        child: LayoutBuilder(
          builder: (context, c) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: c.maxHeight - 36),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(children: [
                      const RepsiWhiteLogo(height: 26, color: AppColors.inkText),
                      const Spacer(),
                      IconButton(
                        tooltip: 'App language',
                        onPressed: () => LanguageSelectorSheet.show(context),
                        icon: const Icon(LucideIcons.languages, color: AppColors.inkTextSecondary, size: 20),
                      ),
                    ]),
                    const Spacer(),
                    _Reveal(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Train.\nTrack.',
                            style: AppTypography.heading.copyWith(color: AppColors.inkText, fontSize: 64, height: 0.95, fontWeight: FontWeight.w700)),
                        Text('Progress.',
                            style: AppTypography.heading.copyWith(color: AppColors.primaryBright, fontSize: 64, height: 1.0, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 12),
                        Text('Your workouts, runs, meals and gym in one app.',
                            style: AppTypography.body.copyWith(color: AppColors.inkTextSecondary, height: 1.4)),
                      ]),
                    ),
                    const SizedBox(height: 32),
                    _Reveal(
                      delay: const Duration(milliseconds: 150),
                      child: Column(children: [
                        feature(LucideIcons.footprints, 'Track runs and workouts', 'GPS routes, plans and personal bests.'),
                        feature(LucideIcons.droplet, 'Eat and drink better', 'Calories, macros and water in a tap.'),
                        feature(LucideIcons.building2, 'Run or join a gym', 'Members, payments and check-ins.'),
                      ]),
                    ),
                    const Spacer(),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: () {
                        HapticFeedback.mediumImpact();
                        context.push(RouteNames.login);
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: AppColors.ink,
                        minimumSize: const Size.fromHeight(56),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusButton)),
                        textStyle: AppTypography.button.copyWith(fontSize: 17, fontWeight: FontWeight.w700),
                      ),
                      child: const Text('Get started'),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'New or returning, continue with Google or your mobile number.',
                      textAlign: TextAlign.center,
                      style: AppTypography.caption.copyWith(color: AppColors.inkTextSecondary),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}
