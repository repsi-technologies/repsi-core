class RouteNames {
  static const String splash = '/splash';

  /// Public landing page: what REPSI is, plus the gym-owner / individual entry points.
  static const String welcome = '/welcome';

  /// Legacy intro carousel URL; now redirects to [welcome].
  static const String onboarding = '/onboarding';

  /// "How will you use REPSI?" Signed out: picks the sign-up journey. Signed in without a gym or
  /// personal mode yet: picks gym setup, personal fitness or joining a gym.
  static const String getStarted = '/get-started';

  /// Gym owner setup wizard (business, hours & region, launch). Resumes from the server's state.
  static const String ownerOnboarding = '/owner/onboarding';

  /// Join a gym by code, without a code in the link.
  static const String joinGym = '/join';
  static const String login = '/auth/login';
  static const String signup = '/auth/signup';
  static const String verifyEmail = '/auth/verify-email';
  static const String forgotPassword = '/auth/forgot-password';
  /// Links from emails: `?token=`.
  static const String resetPassword = '/auth/reset-password';
  static const String acceptInvite = '/invite/accept';
  /// Read-only support view, opened from the control center with the token in the `#fragment`.
  static const String support = '/auth/support';
  static const String verifyOtp = '/auth/verify-otp';
  static const String completeProfile = '/auth/complete-profile';
  static const String personalOnboarding = '/auth/personal-onboarding';
  static const String selectRole = '/auth/select-role';
  static const String selectWorkspace = '/auth/select-workspace';

  /// Sign-up for one journey: `gym_owner`, `trainer`, `member` (joins a gym next) or `independent`.
  static String signupAs(String accountType) => Uri(path: signup, queryParameters: {
        'as': switch (accountType) { 'gym_owner' => 'owner', 'trainer' || 'member' => accountType, _ => 'individual' },
      }).toString();

  /// The journey named by `?as=` on the sign-up page.
  static String signupJourney(String? as) =>
      switch (as) { 'owner' => 'gym_owner', 'trainer' || 'member' => as!, _ => 'independent' };

  // Role dashboards
  static const String userDashboard = '/member/dashboard';
  static const String trainerDashboard = '/trainer/dashboard';
  static const String ownerDashboard = '/dashboard';

  /// A solo trainer's own space, and the page that creates it.
  static const String coachDashboard = '/coach/dashboard';
  static const String coachSetup = '/coach/setup';
  static const String adminDashboard = '/admin/dashboard';

  /// `base?from=<target>` for a page the user asked for before they were signed in.
  static String withReturnTo(String base, Uri target) {
    final from = target.toString();
    if (returnToTarget(from) == null) return base;
    return Uri(path: base, queryParameters: {'from': from}).toString();
  }

  /// The `?from=` target on [uri], if it is a safe in-app page.
  static String? returnTo(Uri uri) => returnToTarget(uri.queryParameters['from']);

  /// Only same-app absolute paths: never another origin (`//evil.com`, `https:`), never back
  /// into the sign-in flow or the splash (that would loop).
  static String? returnToTarget(String? from) {
    if (from == null || from.isEmpty) return null;
    if (!from.startsWith('/') || from.startsWith('//') || from.contains('\\')) return null;
    final path = Uri.tryParse(from)?.path ?? '';
    if (path == '/' ||
        path == splash ||
        path == welcome ||
        path == onboarding ||
        path == getStarted ||
        path == ownerOnboarding ||
        path.startsWith('/auth')) {
      return null;
    }
    return from;
  }

  static String roleDashboard(String? role) {
    final clean = role?.replaceAll('_', '').toUpperCase();
    switch (clean) {
      case 'ADMIN':
      case 'SUPERADMIN':
        return adminDashboard;
      case 'TRAINER':
      case 'STAFF':
        return trainerDashboard;
      case 'USER':
      case 'MEMBER':
        return userDashboard;
      case 'OWNER':
      case 'MANAGER':
      default:
        return ownerDashboard;
    }
  }

  // Owner / Standard tabs
  static const String dashboard = '/dashboard';
  static const String members = '/members';
  static const String operations = '/operations';
  static const String attendance = '/attendance';
  static const String finance = '/finance';
  static const String more = '/more';

  // Secondary screens
  static const String checkIn = '/check-in';
  static const String memberDetail = '/members/:id';
  static const String addMember = '/members/add';
  static const String memberships = '/memberships';
  static const String membershipPlans = '/memberships/plans';
  static const String paymentApprovals = '/payments/approvals';
  static const String gymJoin = '/gym/join';
  static const String joinByLink = '/join/:code';
  static const String payments = '/payments';
  static const String recordPayment = '/payments/record';
  static const String expenses = '/expenses';
  static const String trainers = '/trainers';
  static const String addTrainer = '/trainers/add';
  static const String classes = '/classes';
  static const String workouts = '/workouts';
  static const String exerciseLibrary = '/member/exercises';
  static const String reports = '/reports';
  static const String analytics = '/analytics';
  static const String settings = '/settings';
  static const String notifications = '/notifications';

  // AI & Advanced Features
  static const String aiCoach = '/ai/coach';
  static const String aiInsights = '/ai/insights';
}
