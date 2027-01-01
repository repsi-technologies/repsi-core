class ApiEndpoints {
  // Auth
  static const String login = '/auth/login';
  static const String googleLogin = '/auth/google';
  static const String register = '/auth/register';
  static const String registerMember = '/auth/register/member';
  static const String me = '/auth/me';
  static const String myLanguage = '/auth/me/language';
  static const String forgotPassword = '/auth/forgot-password';
  static const String logout = '/auth/logout';
  static const String changePassword = '/auth/me/password';
  static const String deleteAccount = '/auth/me';
  static const String phoneOtpRequest = '/auth/otp/request';
  static const String phoneOtpVerify = '/auth/otp/verify';
  static const String emailOtpRequest = '/auth/email-otp/request';
  static const String emailOtpVerify = '/auth/email-otp/verify';
  static const String myEmailOtpRequest = '/auth/me/email/request-otp';
  static const String myEmailVerify = '/auth/me/email/verify';
  static const String signup = '/auth/signup';
  static const String myAvatar = '/auth/me/avatar';
  static const String activateIndependent = '/auth/independent/activate';
  static const String switchWorkspace = '/auth/switch-workspace';
  static const String myWorkspaces = '/auth/me/workspaces';

  // Invitations & Gym Join
  static const String joinByCode = '/invitations/join-by-code';
  static const String myJoinRequests = '/invitations/my-join-requests';

  // Personal Fitness (Independent & Gym-linked)
  static const String personalHome = '/personal/home';
  static const String personalProfile = '/personal/profile';
  static const String personalPlans = '/personal/plans';
  static String personalPlanDetail(String id) => '/personal/plans/$id';
  static const String personalActivities = '/personal/activities';
  static String personalActivityDetail(String id) => '/personal/activities/$id';
  static String personalActivityStream(String id) => '/personal/activities/$id/stream';
  static String personalActivityRecords(String id) => '/personal/activities/$id/records';
  static const String personalFoodImport = '/personal/nutrition/food-logs/import';
  static const String personalPhysique = '/personal/physique';
  static const String personalPhysiqueWeek = '/personal/physique/week';
  static const String personalPhysiqueApplyCalories = '/personal/physique/apply-calories';
  static const String personalPhysiquePhotos = '/personal/physique/photos';
  static String personalPhysiquePhoto(String id) => '/personal/physique/photos/$id';
  static String personalPhysiquePhotoFile(String id) => '/personal/physique/photos/$id/file';
  static String personalActivitySameRoute(String id) => '/personal/activities/$id/same-route';
  static const String personalShoes = '/personal/shoes';
  static String personalShoe(String id) => '/personal/shoes/$id';
  static const String personalActivityHistory = '/personal/activities/history';
  static const String personalActivityStats = '/personal/activity-stats';
  static const String personalRecords = '/personal/records';
  static const String personalActivitiesSync = '/personal/activities/sync';
  static String personalPreviousExercise(String key) => '/personal/activities/previous-exercise/$key';
  static const String personalMeasurements = '/personal/measurements';
  static String personalMeasurementDetail(String id) => '/personal/measurements/$id';
  static const String personalProgress = '/personal/progress';
  static const String personalAchievements = '/personal/achievements';
  static const String personalFoods = '/personal/foods';
  static String personalFoodDetail(String id) => '/personal/foods/$id';
  static String personalFoodBarcode(String code) => '/personal/foods/barcode/${Uri.encodeComponent(code)}';
  static const String personalMeals = '/personal/meals';
  static const String personalRecentFoods = '/personal/nutrition/recent-foods';
  static String personalMealDetail(String id) => '/personal/meals/$id';
  static String personalMealLog(String id) => '/personal/meals/$id/log';
  static const String personalNutritionDay = '/personal/nutrition/day';
  static const String personalNutritionTrends = '/personal/nutrition/trends';
  static const String personalNutritionCalculate = '/personal/nutrition/calculate-targets';
  static const String personalFoodLogs = '/personal/nutrition/food-logs';
  static String personalFoodLogDetail(String id) => '/personal/nutrition/food-logs/$id';
  static const String personalWater = '/personal/nutrition/water';
  static String personalWaterDetail(String id) => '/personal/nutrition/water/$id';

  // Workspaces
  static const String workspaces = '/workspaces';
  static String workspaceDetail(String id) => '/workspaces/$id';
  static const String completeOnboarding = '/workspaces/onboarding/complete';

  // Dashboard
  static const String dashboardMetrics = '/dashboard/metrics';

  // Members
  static const String members = '/members';
  static String memberDetail(String id) => '/members/$id';
  static String memberDocuments(String id) => '/members/$id/documents';

  // Memberships
  static const String memberships = '/memberships';
  static String membershipDetail(String id) => '/memberships/$id';
  static const String membershipPlans = '/memberships/plans';

  // Attendance
  static const String checkIn = '/attendance/check-in';
  static const String checkOut = '/attendance/check-out';
  static const String attendanceCheckIn = checkIn;
  static const String attendanceQrCheckIn = '/attendance/qr-check-in';
  static const String attendanceCheckOut = checkOut;
  static const String attendanceSummary = '/attendance/summary';
  static const String attendanceCurrentlyInside = '/attendance/currently-inside';
  static const String trialStatus = '/billing/trial-status';
  static const String saasSubscription = '/saas-billing/subscription';
  static const String attendanceScanQr = '/attendance/scan-qr';
  static const String myAttendance = '/attendance/member/me';
  static const String myAttendancePass = '/attendance/member/me/pass';
  static const String myMemberProfile = '/members/me';

  // Health sync
  static const String healthDaily = '/health/daily';

  // Payments & Expenses
  static const String payments = '/payments';
  static const String paymentsSummary = '/payments/summary';
  static const String expenses = '/expenses';

  // Trainers & Classes & Workouts
  static const String trainers = '/trainers';
  static String trainerDetail(String id) => '/trainers/$id';
  static const String classes = '/classes';
  static String classDetail(String id) => '/classes/$id';
  static const String workoutPlans = '/workouts/plans';

  // Notifications
  static const String notifications = '/notifications';
  static String markNotificationRead(String id) => '/notifications/$id/read';
  static const String markAllNotificationsRead = '/notifications/mark-all-read';
  static const String notificationPreferences = '/notifications/preferences';
  static const String registerDevice = '/notifications/devices';

  // AI & Smart Engine
  static const String aiStatus = '/ai/status';
  static const String aiAssistant = '/ai/assistant';
  static const String aiWorkoutQuestions = '/ai/workout/questions';
  static const String aiWorkoutSuggest = '/ai/workout/suggest';
  static const String aiDietQuestions = '/ai/diet/questions';
  static const String aiDietSuggest = '/ai/diet/suggest';
  static const String aiCoachAsk = '/ai/coach/ask';
  static const String aiAge = '/ai/age';
  static const String aiConnection = '/ai/connection';
  static const String aiConnectionTest = '/ai/connection/test';
  static const String aiFoodPhoto = '/ai/food-photo';
  static const String aiInsights = '/ai/insights';
  static const String aiAnswerReports = '/ai/answer-reports';
  static const String aiReminders = '/ai/reminders';

  // Reports
  static const String reportsSummary = '/reports/summary';
  static const String revenueTrends = '/reports/revenue-trends';

  // Global Search
  static const String globalSearch = '/search/global';

  // Website Builder
  static const String website = '/website';

  // Users & Staff
  static const String users = '/users';
}
