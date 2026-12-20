import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../auth/post_sign_in.dart';
import '../../../app/routes/route_names.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../shared/widgets/repsi_white_logo.dart';
import '../../auth/providers/auth_provider.dart';

import '../../../l10n/l10n.dart';
/// Brand splash shown while the saved session is restored. It never blocks: a minimum display
/// time keeps the animation from flashing, and a safety timer guarantees we move on.
class SplashView extends ConsumerStatefulWidget {
  const SplashView({super.key});

  @override
  ConsumerState<SplashView> createState() => _SplashViewState();
}

class _SplashViewState extends ConsumerState<SplashView> with SingleTickerProviderStateMixin {
  static const _backdrop = AppColors.ink;

  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<double> _scale;
  late final Animation<double> _taglineFade;

  bool _minTimeElapsed = false;
  bool _hasNavigated = false;
  bool _showSlowHint = false;

  Timer? _minTimer;
  Timer? _slowTimer;
  Timer? _safetyTimer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
    _fade = CurvedAnimation(parent: _controller, curve: const Interval(0, 0.55, curve: Curves.easeOut));
    _scale = Tween<double>(begin: 0.92, end: 1).animate(
      CurvedAnimation(parent: _controller, curve: const Interval(0, 0.7, curve: Curves.easeOutCubic)),
    );
    _taglineFade = CurvedAnimation(parent: _controller, curve: const Interval(0.45, 1, curve: Curves.easeOut));
    _controller.forward();

    // The web page already shows the logo while the app downloads, so a refresh doesn't wait again.
    _minTimer = Timer(kIsWeb ? Duration.zero : const Duration(milliseconds: 600), () {
      _minTimeElapsed = true;
      _navigateIfReady();
    });
    _slowTimer = Timer(const Duration(milliseconds: 3000), () {
      if (mounted && !_hasNavigated) setState(() => _showSlowHint = true);
    });
    _safetyTimer = Timer(const Duration(milliseconds: 5000), _navigate);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    precacheImage(const AssetImage('assets/logos/repsi-logo-white.png'), context).catchError((_) {});
  }

  void _navigateIfReady() {
    if (!mounted || !_minTimeElapsed) return;
    if (ref.read(authProvider).status == AuthStatus.initial) return;
    _navigate();
  }

  void _navigate() {
    if (_hasNavigated || !mounted) return;
    _hasNavigated = true;
    _minTimer?.cancel();
    _slowTimer?.cancel();
    _safetyTimer?.cancel();

    // If still in initial status, force unauthenticated state so router permits proceeding
    if (ref.read(authProvider).status == AuthStatus.initial) {
      ref.read(authProvider.notifier).forceResolveSession();
    }

    final auth = ref.read(authProvider);
    // The router already left the splash (session restored: it sent a refreshed tab back to its
    // page). This widget is only still mounted for the exit transition; navigating now would
    // throw the user from /members to the dashboard.
    if (ModalRoute.of(context)?.isCurrent == false) return;
    final current = GoRouter.of(context).routerDelegate.currentConfiguration.uri;
    // A deep link (refreshed tab, link from an email) waits here as `?from=`.
    final from = RouteNames.returnTo(current);
    if (auth.isAuthenticated) {
      if (from != null) takeReturnTo();
      final home = homeFor(auth);
      final setup = home == RouteNames.ownerOnboarding || home == RouteNames.getStarted;
      context.go(setup ? home : (from ?? home));
    } else if (from != null) {
      context.go(Uri(path: RouteNames.login, queryParameters: {'from': from}).toString());
    } else {
      context.go(RouteNames.welcome);
    }
  }

  @override
  void dispose() {
    _minTimer?.cancel();
    _slowTimer?.cancel();
    _safetyTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AuthState>(authProvider, (_, __) => _navigateIfReady());

    return Scaffold(
      backgroundColor: _backdrop,
      // Calm and confident: a single centred mark on solid ink, a hairline loader, and a quiet
      // footer. No glow or gradient.
      body: SafeArea(
        child: SizedBox.expand(
          child: Column(
            children: [
              const Spacer(flex: 6),
              Semantics(
                label: 'Repsi',
                child: FadeTransition(
                  opacity: _fade,
                  child: ScaleTransition(scale: _scale, child: const RepsiWhiteLogo(width: 168)),
                ),
              ),
              const SizedBox(height: 18),
              FadeTransition(
                opacity: _taglineFade,
                child: Text(
                  context.l10n.appTagline,
                  textAlign: TextAlign.center,
                  style: AppTypography.caption.copyWith(color: Colors.white.withValues(alpha: 0.55), letterSpacing: 0.4),
                ),
              ),
              const Spacer(flex: 5),
              SizedBox(
                width: 64,
                child: LinearProgressIndicator(
                  minHeight: 1.5,
                  color: Colors.white.withValues(alpha: 0.85),
                  backgroundColor: Colors.white.withValues(alpha: 0.10),
                ),
              ),
              SizedBox(
                height: 56,
                child: Center(
                  child: _showSlowHint
                      ? TextButton(
                          onPressed: _navigate,
                          child: Text(
                            context.l10n.splashSlow,
                            textAlign: TextAlign.center,
                            style: AppTypography.caption.copyWith(color: Colors.white70),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
