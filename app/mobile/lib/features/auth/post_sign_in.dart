import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import '../../app/routes/route_names.dart';
import 'providers/auth_provider.dart';

/// Where a freshly signed-in user lands: their role's home, an owner's active gym,
/// personal onboarding for new independent users, or the gym picker.
void goAfterSignIn(BuildContext context, AuthState auth) {
  final user = auth.user;
  if (user != null && (user.needsModeChoice || (user.isIndependent && auth.activeWorkspaceId == null))) {
    // Independent users go straight to their dashboard (or onboarding via signup).
    context.go(user.needsModeChoice ? RouteNames.personalOnboarding : RouteNames.userDashboard);
    return;
  }
  final role = user?.role.toUpperCase();
  if (role == 'TRAINER' || role == 'STAFF' || role == 'USER' || role == 'MEMBER' || role == 'ADMIN' || role == 'SUPER_ADMIN') {
    context.go(RouteNames.roleDashboard(user?.role));
    return;
  }
  final workspace = auth.activeWorkspaceId;
  context.go(workspace != null && workspace.isNotEmpty ? RouteNames.dashboard : RouteNames.selectWorkspace);
}
