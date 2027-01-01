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

/// Where a signed-in user's app starts, decided by the server's view of the account (role,
/// gym, personal mode, unfinished setup), never by a choice the user makes again at sign-in.
String homeFor(AuthState auth) {
  final user = auth.user;
  if (user == null) return RouteNames.welcome;
  if (user.needsGymSetup) return RouteNames.ownerOnboarding;
  if (user.needsModeChoice) return RouteNames.getStarted;
  if (user.isIndependent && (auth.activeWorkspaceId ?? '').isEmpty) return RouteNames.userDashboard;
  if (user.isCoach) return RouteNames.coachDashboard;
  return RouteNames.roleDashboard(user.role);
}

/// Which sign-up journey the visitor picked: `gym_owner`, `trainer`, `member`, `independent`, or null when they came
/// through the plain sign-in screen. Null creates an account with no mode, and the router then
/// asks "How will you use Repsi?" once. Kept across the WhatsApp code and complete-profile
/// screens, which navigate on their own.
String? _signupIntent;

void rememberSignupIntent(String accountType) {
  _signupIntent = const {'gym_owner', 'trainer', 'member'}.contains(accountType) ? accountType : 'independent';
}

/// What the server calls a journey: a gym member starts as an individual, then joins their gym.
String? serverAccountType(String? journey) => journey == 'member' ? 'independent' : journey;

/// The sign-in screen is role-neutral: forget any journey picked earlier.
void clearSignupIntent() => _signupIntent = null;

String? get signupIntent => _signupIntent;

/// After creating (or signing into) an account from a sign-up journey: owners set up their gym,
/// individuals set up their fitness profile. An existing account with a gym or personal mode
/// already goes home, so a returning user is never pushed through setup again.
void goAfterSignup(BuildContext context, AuthState auth, String? accountType) {
  final user = auth.user;
  if (user == null) return;
  if (accountType == 'gym_owner' && (user.needsModeChoice || user.needsGymSetup)) {
    context.go(RouteNames.ownerOnboarding);
    return;
  }
  if (accountType == 'trainer' && (user.needsModeChoice || (user.workspaceId ?? '').isEmpty)) {
    context.go(RouteNames.coachSetup);
    return;
  }
  if (accountType == 'member' && (user.workspaceId ?? '').isEmpty) {
    context.go(RouteNames.joinGym);
    return;
  }
  if (accountType == 'independent' && (user.needsModeChoice || (user.isIndependent && auth.activeWorkspaceId == null))) {
    context.go(RouteNames.personalOnboarding);
    return;
  }
  goAfterSignIn(context, auth);
}

void goAfterSignIn(BuildContext context, AuthState auth) {
  final user = auth.user;
  if (user != null && user.isSuperadmin && auth.activeWorkspaceId == null) {
    // Platform super admin without a gym open: straight to the admin console.
    final target = takeReturnTo() ?? '';
    context.go(target.startsWith('/admin') ? target : RouteNames.adminDashboard);
    return;
  }
  if (user != null && user.needsGymSetup) {
    // An owner whose gym hasn't launched: resume setup where they left off.
    context.go(RouteNames.ownerOnboarding);
    return;
  }
  if (user != null && user.needsModeChoice) {
    // Signed in, but neither a gym nor personal mode yet: ask once what they're here for.
    context.go(RouteNames.getStarted);
    return;
  }
  if (user != null && user.isIndependent && auth.activeWorkspaceId == null) {
    context.go(takeReturnTo() ?? RouteNames.userDashboard);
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
  context.go(takeReturnTo() ?? homeFor(auth));
}
