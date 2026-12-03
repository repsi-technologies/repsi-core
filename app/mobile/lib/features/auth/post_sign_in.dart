import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import '../../app/routes/route_names.dart';
import 'providers/auth_provider.dart';

/// Where a freshly signed-in user lands: their role's home, an owner's active gym,
/// personal onboarding for new independent users, or the gym picker.
/// The page a signed-out visitor asked for (`?from=`), kept across the OTP, profile and Google
/// steps, which each navigate on their own and lose the login page's query string.
String? _pendingReturnTo;

void rememberReturnTo(String? target) {
  final safe = RouteNames.returnToTarget(target);
  if (safe != null) _pendingReturnTo = safe;
}

String? takeReturnTo() {
  final target = _pendingReturnTo;
  _pendingReturnTo = null;
  return target;
}

void goAfterSignIn(BuildContext context, AuthState auth) {
  final user = auth.user;
  if (user != null && (user.needsModeChoice || (user.isIndependent && auth.activeWorkspaceId == null))) {
    // Independent users go straight to their dashboard (or onboarding via signup).
    context.go(user.needsModeChoice ? RouteNames.personalOnboarding : RouteNames.userDashboard);
    return;
  }
  final role = user?.role.toUpperCase();
  if (role == 'TRAINER' || role == 'STAFF' || role == 'USER' || role == 'MEMBER' || role == 'ADMIN' || role == 'SUPER_ADMIN') {
    // The router's role guard still applies, so a member can't follow a link into owner pages.
    context.go(takeReturnTo() ?? RouteNames.roleDashboard(user?.role));
    return;
  }
  final workspace = auth.activeWorkspaceId;
  if (workspace == null || workspace.isEmpty) {
    // Pick a gym first; the remembered page is used on the next sign-in step that has one.
    context.go(RouteNames.selectWorkspace);
    return;
  }
  context.go(takeReturnTo() ?? RouteNames.dashboard);
}
