import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/app/routes/route_names.dart';
import 'package:mobile/features/auth/post_sign_in.dart';
import 'package:mobile/features/auth/providers/auth_provider.dart';
import 'package:mobile/shared/models/user_model.dart';

AuthState _signedIn({
  String role = 'USER',
  String? workspaceId,
  String? fitnessMode,
  bool onboardingRequired = false,
  bool superadmin = false,
}) =>
    AuthState(
      status: AuthStatus.authenticated,
      token: 't',
      activeWorkspaceId: workspaceId,
      user: UserModel(
        id: 'u1',
        email: 'a@example.com',
        fullName: 'A B',
        isSuperadmin: superadmin,
        isActive: true,
        role: role,
        workspaceId: workspaceId,
        fitnessMode: fitnessMode,
        onboardingRequired: onboardingRequired,
      ),
    );

void main() {
  group('homeFor: the server decides where a signed-in user lands', () {
    test('owner with an unfinished gym resumes gym setup', () {
      expect(homeFor(_signedIn(role: 'OWNER', workspaceId: 'w1', onboardingRequired: true)), RouteNames.ownerOnboarding);
    });

    test('owner with a launched gym goes to the gym dashboard', () {
      expect(homeFor(_signedIn(role: 'OWNER', workspaceId: 'w1')), RouteNames.ownerDashboard);
    });

    test('new account with neither a gym nor personal mode is asked once', () {
      expect(homeFor(_signedIn(onboardingRequired: true)), RouteNames.getStarted);
    });

    test('independent user goes to the personal dashboard', () {
      expect(homeFor(_signedIn(fitnessMode: 'independent')), RouteNames.userDashboard);
    });

    test('gym member, trainer and platform admin go to their own homes', () {
      expect(homeFor(_signedIn(role: 'USER', workspaceId: 'w1')), RouteNames.userDashboard);
      expect(homeFor(_signedIn(role: 'TRAINER', workspaceId: 'w1')), RouteNames.trainerDashboard);
      expect(homeFor(_signedIn(role: 'SUPER_ADMIN', superadmin: true)), RouteNames.adminDashboard);
    });

    test('signed out goes to the landing page', () {
      expect(homeFor(const AuthState(status: AuthStatus.unauthenticated)), RouteNames.welcome);
    });
  });

  test('sign-up links carry the chosen journey', () {
    expect(RouteNames.signupAs('gym_owner'), '/auth/signup?as=owner');
    expect(RouteNames.signupAs('independent'), '/auth/signup?as=individual');
  });

  test('setup pages are never used as a post-sign-in return target', () {
    for (final path in [RouteNames.welcome, RouteNames.getStarted, RouteNames.ownerOnboarding]) {
      expect(RouteNames.returnToTarget(path), isNull, reason: path);
    }
    expect(RouteNames.returnToTarget('/members/42'), '/members/42');
  });
}
