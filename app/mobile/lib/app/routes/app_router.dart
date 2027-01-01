import '../../features/members/views/add_member_view.dart';
import '../../features/trainer/views/add_trainer_view.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../shared/navigation/repsi_adaptive_scaffold.dart';
import '../../features/settings/settings_view.dart';
import '../../features/admin/admin_routes.dart';
import '../../features/admin/views/admin_shell_view.dart';
import '../../features/ai/views/ai_insights_view.dart';
import '../../features/ai/views/ai_workout_coach_view.dart';
import '../../features/auth/post_sign_in.dart';
import '../../features/auth/providers/auth_provider.dart';
import '../../features/auth/views/complete_profile_view.dart';
import '../../features/auth/views/email_link_views.dart';
import '../../features/auth/views/forgot_password_view.dart';
import '../../features/auth/views/support_mode.dart';
import '../../features/auth/views/login_view.dart';
import '../../features/auth/views/signup_view.dart';
import '../../features/auth/views/verify_otp_view.dart';
import '../../features/dashboard/views/dashboard_view.dart';
import '../../features/finance/views/owner_finance_view.dart';
import '../../features/gym_admin/views/gym_join_view.dart';
import '../../features/gym_admin/views/membership_plans_view.dart';
import '../../features/personal/views/join_gym_sheet.dart';
import '../../features/gym_admin/views/payment_approvals_view.dart';
import '../../features/member/presentation/views/exercise_library_view.dart';
import '../../features/member/presentation/views/member_shell_view.dart';
import '../../features/member/presentation/views/qr_attendance_view.dart';
import '../../features/members/views/member_detail_view.dart';
import '../../features/members/views/members_list_view.dart';
import '../../features/more/views/more_view.dart';
import '../../features/notifications/views/notification_inbox_view.dart';
import '../../features/gym_owner/onboarding/owner_onboarding_view.dart';
import '../../features/public/get_started/get_started_view.dart';
import '../../features/public/landing/landing_view.dart';
import '../../features/personal/views/personal_onboarding_view.dart';
import '../../features/operations/views/operations_view.dart';
import '../../features/shell/views/app_shell_view.dart';
import '../../features/splash/views/splash_view.dart';
import '../../features/coach/views/coach_setup_view.dart';
import '../../features/coach/views/coach_shell_view.dart';
import '../../features/trainer/views/trainer_shell_view.dart';
import '../../features/workspaces/views/workspace_selection_view.dart';
import '../../shared/animations/repsi_page_transition.dart';
import 'route_names.dart';

/// The owner's gym pages, closed until the gym's setup is finished.
const _ownerShellRoutes = {
  RouteNames.dashboard,
  RouteNames.members,
  RouteNames.operations,
  RouteNames.finance,
  RouteNames.more,
};

final appRouterProvider = Provider<GoRouter>((ref) {
  // One router for the app's lifetime: rebuilding it on every auth change would reset the
  // navigation stack (e.g. when the profile refreshes in the background).
  final refresh = ValueNotifier<int>(0);
  ref.listen(authProvider, (_, __) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: RouteNames.splash,
    // Lets the wide-screen sidebar highlight the page actually on screen.
    observers: [repsiNavObserver],
    // Unknown or stale URLs (old bookmarks, typos) go home instead of a red error screen.
    onException: (context, state, router) => router.go(RouteNames.splash),
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authProvider);
      final location = state.matchedLocation;
      // Keep `?from=` for sign-in steps that navigate themselves (OTP, Google, complete profile).
      rememberReturnTo(state.uri.queryParameters['from']);
      final isAuthRoute = location.startsWith('/auth') ||
          location == RouteNames.onboarding ||
          location == RouteNames.welcome ||
          location == RouteNames.acceptInvite ||
          location == RouteNames.getStarted;

      // Only the initial session restore parks users on the splash; a sign-in attempt
      // (`loading`) must leave the login form on screen. If user proceeds to onboarding/login, allow it.
      // A refreshed tab or a pasted link (/members/42) must land back on that page after the
      // session restores or the user signs in, so the target rides along as `?from=`.
      if (auth.status == AuthStatus.initial) {
        if (isAuthRoute) return null;
        return location == RouteNames.splash
            ? null
            : RouteNames.withReturnTo(RouteNames.splash, state.uri);
      }

      if (!auth.isAuthenticated) {
        if (isAuthRoute || location == RouteNames.splash) return null;
        return RouteNames.withReturnTo(RouteNames.login, state.uri);
      }

      final user = auth.user;
      final home = homeFor(auth);
      final needsSetup = user?.needsGymSetup == true || user?.needsModeChoice == true;

      // Entry points for a signed-in user: the server's view of the account decides where to go.
      // Nobody picks their role again at sign-in.
      if (location == RouteNames.login ||
          location == RouteNames.splash ||
          location == RouteNames.selectRole ||
          location == RouteNames.welcome ||
          location == RouteNames.onboarding) {
        if (needsSetup) return home;
        final from = RouteNames.returnTo(state.uri);
        // The sign-in page moves on by itself a moment later (goAfterSignIn) and needs the page too.
        if (from != null && location != RouteNames.login) takeReturnTo();
        return from ?? home;
      }

      // Setup screens only for accounts that still need them.
      if (location == RouteNames.getStarted && user?.needsModeChoice != true) return home;
      if (location == RouteNames.ownerOnboarding && !needsSetup) return home;

      // A solo trainer has their own five pages instead of the gym's; nobody else can open them.
      if (user?.isCoach == true && (_ownerShellRoutes.contains(location) || location == RouteNames.coachSetup)) {
        return RouteNames.coachDashboard;
      }
      if (user?.isCoach != true && location == RouteNames.coachDashboard) return home;

      // An owner whose gym hasn't launched finishes setup before the gym dashboard.
      if (user?.needsGymSetup == true && _ownerShellRoutes.contains(location)) {
        return RouteNames.ownerOnboarding;
      }
      // No gym and no personal mode yet: the member dashboard would be empty, so ask first.
      if (user?.needsModeChoice == true && location == RouteNames.userDashboard) {
        return RouteNames.getStarted;
      }

      // Enforce server-side role authorization
      final role = auth.user?.role.toUpperCase();
      final isAdmin = auth.user?.isSuperadmin == true ||
          role == 'SUPER_ADMIN' ||
          role == 'ADMIN';
      final isTrainer = role == 'TRAINER';
      final isMember = role == 'USER' || role == 'MEMBER';

      // Protect Super Admin routes
      if (location.startsWith('/admin') && !isAdmin) {
        return RouteNames.roleDashboard(auth.user?.role);
      }

      // If user is member, restrict access to owner-only routes
      if (isMember &&
          (location == RouteNames.paymentApprovals ||
              location == RouteNames.gymJoin ||
              location == RouteNames.membershipPlans ||
              location == RouteNames.ownerDashboard ||
              location == RouteNames.more ||
              location == RouteNames.operations ||
              location == RouteNames.finance)) {
        return RouteNames.userDashboard;
      }

      // Front-desk staff have the business's home, members and check-ins. The server refuses the rest.
      if (role == 'STAFF' &&
          (location == RouteNames.paymentApprovals ||
              location == RouteNames.gymJoin ||
              location == RouteNames.membershipPlans ||
              location == RouteNames.finance)) {
        return RouteNames.ownerDashboard;
      }

      // If user is trainer, restrict access to owner business/finance routes
      if (isTrainer &&
          (location == RouteNames.paymentApprovals ||
              location == RouteNames.gymJoin ||
              location == RouteNames.membershipPlans ||
              location == RouteNames.ownerDashboard ||
              location == RouteNames.more ||
              location == RouteNames.finance)) {
        return RouteNames.trainerDashboard;
      }

      return null;
    },
    routes: [
      GoRoute(path: '/', redirect: (_, __) => RouteNames.splash),
      GoRoute(
        path: RouteNames.splash,
        pageBuilder: (context, state) => buildRepsiPageTransition(
          context: context,
          state: state,
          child: const SplashView(),
        ),
      ),
      GoRoute(
        path: RouteNames.welcome,
        // The web app (my.repsi.app) opens straight on sign-in; repsi.app is the marketing site.
        // Installed apps keep the welcome page.
        redirect: (_, state) => kIsWeb
            ? Uri(path: RouteNames.login, queryParameters: state.uri.queryParameters.isEmpty ? null : state.uri.queryParameters).toString()
            : null,
        pageBuilder: (context, state) => buildRepsiPageTransition(
          context: context,
          state: state,
          child: const LandingView(),
        ),
      ),
      // Old intro-carousel links.
      GoRoute(path: RouteNames.onboarding, redirect: (_, __) => RouteNames.welcome),
      GoRoute(
        path: RouteNames.getStarted,
        pageBuilder: (context, state) => buildRepsiPageTransition(
          context: context,
          state: state,
          child: const GetStartedView(),
        ),
      ),
      GoRoute(
        path: RouteNames.ownerOnboarding,
        pageBuilder: (context, state) => buildRepsiPageTransition(
          context: context,
          state: state,
          child: const OwnerOnboardingView(),
        ),
      ),
      GoRoute(
        path: RouteNames.joinGym,
        pageBuilder: (context, state) => buildRepsiPageTransition(
          context: context,
          state: state,
          child: const JoinGymView(),
        ),
      ),
      GoRoute(
        path: RouteNames.login,
        pageBuilder: (context, state) => buildRepsiPageTransition(
          context: context,
          state: state,
          child: const LoginView(),
        ),
      ),
      GoRoute(
        path: RouteNames.signup,
        pageBuilder: (context, state) => buildRepsiPageTransition(
          context: context,
          state: state,
          child: SignupView(
            key: ValueKey(state.uri.queryParameters['as']),
            accountType: RouteNames.signupJourney(state.uri.queryParameters['as']),
          ),
        ),
      ),
      GoRoute(
        path: RouteNames.resetPassword,
        pageBuilder: (context, state) => buildRepsiPageTransition(
          context: context,
          state: state,
          child: ResetPasswordView(token: state.uri.queryParameters['token'] ?? ''),
        ),
      ),
      GoRoute(
        path: RouteNames.support,
        pageBuilder: (context, state) => buildRepsiPageTransition(
          context: context,
          state: state,
          child: SupportEntryView(token: state.uri.fragment),
        ),
      ),
      GoRoute(
        path: RouteNames.acceptInvite,
        pageBuilder: (context, state) => buildRepsiPageTransition(
          context: context,
          state: state,
          child: AcceptInviteView(token: state.uri.queryParameters['token'] ?? ''),
        ),
      ),
      GoRoute(
        path: RouteNames.forgotPassword,
        pageBuilder: (context, state) => buildRepsiPageTransition(
          context: context,
          state: state,
          child: const ForgotPasswordView(),
        ),
      ),
      GoRoute(
        path: RouteNames.verifyOtp,
        // Only reachable after a code was requested; a restored or deep-linked URL starts over.
        redirect: (_, state) => state.extra is VerifyOtpArgs ? null : RouteNames.login,
        pageBuilder: (context, state) => buildRepsiPageTransition(
          context: context,
          state: state,
          child: VerifyOtpView(args: state.extra! as VerifyOtpArgs),
        ),
      ),
      GoRoute(
        path: RouteNames.completeProfile,
        // A failed submit changes the auth state, which re-runs redirects without `extra`; the
        // remembered args keep the verified number on screen instead of bouncing to sign-in.
        redirect: (_, state) {
          final extra = state.extra;
          if (extra is CompleteProfileArgs) CompleteProfileArgs.current = extra;
          return CompleteProfileArgs.current != null ? null : RouteNames.login;
        },
        pageBuilder: (context, state) => buildRepsiPageTransition(
          context: context,
          state: state,
          child: CompleteProfileView(args: (state.extra as CompleteProfileArgs?) ?? CompleteProfileArgs.current!),
        ),
      ),
      GoRoute(
        path: RouteNames.personalOnboarding,
        pageBuilder: (context, state) => buildRepsiPageTransition(
          context: context,
          state: state,
          child: const PersonalOnboardingView(),
        ),
      ),
      GoRoute(
        path: RouteNames.selectWorkspace,
        pageBuilder: (context, state) => buildRepsiPageTransition(
          context: context,
          state: state,
          child: const WorkspaceSelectionView(),
        ),
      ),

      // Direct Role Shell Routes
      GoRoute(
        path: RouteNames.userDashboard,
        pageBuilder: (context, state) => buildRepsiPageTransition(
          context: context,
          state: state,
          child: const MemberShellView(),
        ),
      ),
      GoRoute(
        path: RouteNames.coachDashboard,
        pageBuilder: (context, state) =>
            buildRepsiPageTransition(context: context, state: state, child: const CoachShellView()),
      ),
      GoRoute(
        path: RouteNames.coachSetup,
        pageBuilder: (context, state) =>
            buildRepsiPageTransition(context: context, state: state, child: const CoachSetupView()),
      ),
      GoRoute(
        path: RouteNames.trainerDashboard,
        pageBuilder: (context, state) => buildRepsiPageTransition(
          context: context,
          state: state,
          child: const TrainerShellView(),
        ),
      ),
      // The platform team's pages: one frame (menu, search), an address for every page.
      GoRoute(path: '/admin', redirect: (_, state) => state.uri.path == '/admin' ? RouteNames.adminDashboard : null),
      ShellRoute(
        pageBuilder: (context, state, child) => buildRepsiPageTransition(
          context: context,
          state: state,
          child: AdminShellView(page: state.uri.pathSegments.elementAtOrNull(1) ?? '', child: child),
        ),
        routes: [
          GoRoute(
            path: '/admin/:page',
            pageBuilder: (context, state) => adminPageOf(state, state.pathParameters['page']!),
            routes: [
              GoRoute(
                path: ':item',
                pageBuilder: (context, state) => adminPageOf(state, state.pathParameters['page']!, item: state.pathParameters['item']),
              ),
            ],
          ),
        ],
      ),

      // Check-in shortcut
      GoRoute(
        path: RouteNames.checkIn,
        pageBuilder: (context, state) => buildRepsiPageTransition(
          context: context,
          state: state,
          child: const QrAttendanceView(),
        ),
      ),

      // Add Member shortcut
      GoRoute(
        path: RouteNames.addMember,
        pageBuilder: (context, state) => buildRepsiPageTransition(
          context: context,
          state: state,
          child: const AddMemberView(),
        ),
      ),

      // Add Trainer shortcut
      GoRoute(
        path: RouteNames.addTrainer,
        pageBuilder: (context, state) => buildRepsiPageTransition(
          context: context,
          state: state,
          child: const AddTrainerView(),
        ),
      ),

      // Exercise Library route
      GoRoute(
        path: RouteNames.exerciseLibrary,
        pageBuilder: (context, state) => buildRepsiPageTransition(
          context: context,
          state: state,
          child: const ExerciseLibraryView(),
        ),
      ),

      // Notifications route
      GoRoute(
        path: RouteNames.notifications,
        pageBuilder: (context, state) => buildRepsiPageTransition(
          context: context,
          state: state,
          child: const NotificationInboxView(),
        ),
      ),

      // AI Coach route
      GoRoute(
        path: RouteNames.aiCoach,
        pageBuilder: (context, state) => buildRepsiPageTransition(
          context: context,
          state: state,
          child: const AiWorkoutCoachView(),
        ),
      ),

      // AI Insights route
      GoRoute(
        path: RouteNames.aiInsights,
        pageBuilder: (context, state) => buildRepsiPageTransition(
          context: context,
          state: state,
          child: const AiInsightsView(),
        ),
      ),

      GoRoute(
        path: RouteNames.paymentApprovals,
        pageBuilder: (context, state) => buildRepsiPageTransition(
          context: context,
          state: state,
          child: const PaymentApprovalsView(),
        ),
      ),
      GoRoute(
        path: RouteNames.gymJoin,
        pageBuilder: (context, state) => buildRepsiPageTransition(
          context: context,
          state: state,
          child: const GymJoinView(),
        ),
      ),
      // Public join link / QR: signed-out visitors sign in first (?from=) and land back here.
      GoRoute(
        path: RouteNames.joinByLink,
        pageBuilder: (context, state) => buildRepsiPageTransition(
          context: context,
          state: state,
          child: JoinGymView(initialCode: state.pathParameters['code']),
        ),
      ),
      GoRoute(
        path: RouteNames.membershipPlans,
        pageBuilder: (context, state) => buildRepsiPageTransition(
          context: context,
          state: state,
          child: const MembershipPlansView(),
        ),
      ),

      // Member Detail route
      GoRoute(
        path: RouteNames.memberDetail,
        pageBuilder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          return buildRepsiPageTransition(
            context: context,
            state: state,
            child: MemberDetailView(memberId: id),
          );
        },
      ),

      GoRoute(
        path: RouteNames.settings,
        pageBuilder: (context, state) => buildRepsiPageTransition(context: context, state: state, child: const SettingsView()),
      ),

      // Owner App Shell Route
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShellView(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RouteNames.dashboard,
                builder: (_, __) => const DashboardView(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RouteNames.members,
                builder: (_, __) => const MembersListView(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RouteNames.operations,
                builder: (_, __) => const OperationsView(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RouteNames.finance,
                builder: (_, __) => const OwnerFinanceView(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RouteNames.more,
                builder: (_, __) => const MoreView(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
