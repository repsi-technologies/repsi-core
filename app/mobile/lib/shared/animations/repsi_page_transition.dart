import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/responsive/responsive.dart';
import 'repsi_motion.dart';

/// Pages opened with MaterialPageRoute. Beside the desktop sidebar only the content changes, so the
/// new page covers the old one at once and its content fades in: no slide, and no glimpse of the
/// dashboard when going from one sidebar link to the next. Phones keep the platform's own transition.
class RepsiPageTransitionsBuilder extends PageTransitionsBuilder {
  final PageTransitionsBuilder phone;
  const RepsiPageTransitionsBuilder(this.phone);

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation,
      Animation<double> secondaryAnimation, Widget child) {
    if (MediaQuery.sizeOf(context).width < Breakpoints.tablet) {
      return phone.buildTransitions(route, context, animation, secondaryAnimation, child);
    }
    final fade = animation.drive(CurveTween(curve: const Interval(0, 0.5, curve: Curves.easeOut)));
    final leave = animation.drive(CurveTween(curve: const Interval(0.5, 1)));
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) => animation.status == AnimationStatus.reverse
          ? FadeTransition(opacity: leave, child: child)
          : ColoredBox(
              color: Theme.of(context).scaffoldBackgroundColor,
              child: FadeTransition(opacity: fade, child: child),
            ),
      child: child,
    );
  }
}

const repsiPageTransitions = PageTransitionsTheme(builders: {
  TargetPlatform.android: RepsiPageTransitionsBuilder(ZoomPageTransitionsBuilder()),
  TargetPlatform.iOS: RepsiPageTransitionsBuilder(CupertinoPageTransitionsBuilder()),
  TargetPlatform.macOS: RepsiPageTransitionsBuilder(CupertinoPageTransitionsBuilder()),
  TargetPlatform.windows: RepsiPageTransitionsBuilder(ZoomPageTransitionsBuilder()),
  TargetPlatform.linux: RepsiPageTransitionsBuilder(ZoomPageTransitionsBuilder()),
});

/// Repsi Custom Page Transition
/// Fade 0 -> 1 and subtle slide Offset(0.04, 0) -> Offset.zero
/// Duration: 400ms, Curve: easeOutCubic
CustomTransitionPage<T> buildRepsiPageTransition<T>({
  required BuildContext context,
  required GoRouterState state,
  required Widget child,
}) {
  return CustomTransitionPage<T>(
    key: state.pageKey,
    child: child,
    transitionDuration: RepsiMotion.page,
    reverseTransitionDuration: RepsiMotion.page,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curvedAnimation = CurvedAnimation(
        parent: animation,
        curve: RepsiMotion.easeOut,
      );

      final slideAnimation = Tween<Offset>(
        begin: const Offset(0.04, 0.0),
        end: Offset.zero,
      ).animate(curvedAnimation);

      final fadeAnimation = Tween<double>(
        begin: 0.0,
        end: 1.0,
      ).animate(curvedAnimation);

      return SlideTransition(
        position: slideAnimation,
        child: FadeTransition(
          opacity: fadeAnimation,
          child: child,
        ),
      );
    },
  );
}

/// Standalone PageRoute for Navigator.push
class RepsiPageRoute<T> extends PageRouteBuilder<T> {
  final Widget page;

  RepsiPageRoute({required this.page, super.settings})
      : super(
          pageBuilder: (context, animation, secondaryAnimation) => page,
          transitionDuration: RepsiMotion.page,
          reverseTransitionDuration: RepsiMotion.page,
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final curvedAnimation = CurvedAnimation(
              parent: animation,
              curve: RepsiMotion.easeOut,
            );

            return SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.04, 0.0),
                end: Offset.zero,
              ).animate(curvedAnimation),
              child: FadeTransition(
                opacity: Tween<double>(begin: 0.0, end: 1.0).animate(curvedAnimation),
                child: child,
              ),
            );
          },
        );
}
