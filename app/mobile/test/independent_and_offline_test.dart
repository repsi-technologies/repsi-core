import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mobile/app/theme/app_theme.dart';
import 'package:mobile/core/api/api_client.dart';
import 'package:mobile/core/offline/offline_workout_queue.dart';
import 'package:mobile/core/providers/storage_provider.dart';
import 'package:mobile/core/storage/secure_storage_service.dart';
import 'package:mobile/features/ai/views/ai_workout_coach_view.dart';
import 'package:mobile/features/auth/providers/auth_provider.dart';
import 'package:mobile/features/auth/services/auth_service.dart';
import 'package:mobile/features/member/presentation/views/member_profile_view.dart';
import 'package:mobile/features/member/presentation/views/member_shell_view.dart';
import 'package:mobile/features/member/presentation/views/running_tracker_view.dart';
import 'package:mobile/features/personal/views/activity_logger_view.dart';
import 'package:mobile/features/personal/views/personal_onboarding_view.dart';
import 'package:mobile/l10n/l10n.dart';
import 'package:mobile/shared/models/user_model.dart';
import 'package:mobile/shared/navigation/repsi_bottom_nav.dart';

class _TestAuth extends AuthNotifier {
  _TestAuth(SecureStorageService storage, {String? workspaceId, String? fitnessMode})
      : super(authService: AuthService(apiClient: ApiClient(storage: storage)), storage: storage) {
    state = AuthState(
      status: AuthStatus.authenticated,
      token: 'test-token',
      activeWorkspaceId: workspaceId,
      user: UserModel(
        id: 'u1',
        email: 'athlete@example.com',
        fullName: 'Solo Athlete',
        isSuperadmin: false,
        isActive: true,
        role: 'USER',
        workspaceId: workspaceId,
        fitnessMode: fitnessMode,
      ),
    );
  }
}

Widget _harness(Widget home) {
  GoogleFonts.config.allowRuntimeFetching = false;
  return MaterialApp(
    theme: AppTheme.light(),
    locale: const Locale('en'),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: home,
  );
}

void main() {
  test('UserModel distinguishes independent vs gym-connected context cleanly', () {
    final solo = UserModel.fromJson({
      'id': 'u1',
      'email': 'a@example.com',
      'full_name': 'Solo User',
      'is_superadmin': false,
      'is_active': true,
      'role': 'USER',
      'workspace_id': null,
      'fitness_mode': 'independent',
    });
    expect(solo.hasGym, isFalse);
    expect(solo.isIndependent, isTrue);

    final gym = UserModel.fromJson({
      'id': 'u1',
      'email': 'a@example.com',
      'full_name': 'Gym User',
      'is_superadmin': false,
      'is_active': true,
      'role': 'USER',
      'workspace_id': 'ws-123',
      'fitness_mode': 'independent',
    });
    expect(gym.hasGym, isTrue);
    expect(gym.isIndependent, isFalse);
  });

  test('OfflineWorkoutQueue queues idempotently, preserves failed syncs, and removes synced items', () async {
    SharedPreferences.setMockInitialValues({});
    final queue = await OfflineWorkoutQueue.open();

    await queue.enqueue({
      'activity_type': 'strength',
      'title': 'Offline Push',
      'duration_seconds': 1800,
      'client_ref': 'ref-1',
    });
    await queue.enqueue({
      'activity_type': 'running',
      'title': 'Offline Run',
      'duration_seconds': 1200,
      'client_ref': 'ref-2',
    });
    // Same client_ref updates rather than duplicating
    await queue.enqueue({
      'activity_type': 'strength',
      'title': 'Offline Push Updated',
      'duration_seconds': 2000,
      'client_ref': 'ref-1',
    });

    final pending = queue.listPending();
    expect(pending.length, 2);
    expect(pending.first.payload['title'], 'Offline Push Updated');

    await queue.markFailed(['ref-2'], 'Timeout');
    expect(queue.listPending().last.retryCount, 1);
    expect(queue.listPending().last.lastError, 'Timeout');

    await queue.removeSynced(['ref-1']);
    expect(queue.listPending().map((e) => e.clientRef), ['ref-2']);
  });

  testWidgets('MemberShellView renders 5 unified tabs and conditional independent vs gym views cleanly', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    final storage = SecureStorageService();

    // Independent Profile omits gym-only items (QR Gym Check-In) and shows Join a Gym
    await tester.pumpWidget(ProviderScope(
      overrides: [
        secureStorageServiceProvider.overrideWithValue(storage),
        authProvider.overrideWith((_) => _TestAuth(storage, fitnessMode: 'independent')),
      ],
      child: _harness(const MemberProfileView()),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Join a Gym'), findsOneWidget);
    expect(find.text('Fitness Profile & Goals'), findsOneWidget);

    // Unified 5-tab bar: Home, Workouts, Progress, AI Coach, Profile
    await tester.pumpWidget(_harness(Builder(
      builder: (context) => Scaffold(
        bottomNavigationBar: RepsiBottomNav(
          currentIndex: 0,
          onTap: (_) {},
          role: UserRole.user,
          customItems: memberNavItems(context),
        ),
      ),
    )));
    await tester.pump();
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Workouts'), findsOneWidget);
    expect(find.text('Progress'), findsOneWidget);
    expect(find.text('AI Coach'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);

    // Independent Home, Onboarding, Logger & AI Coach render without overflow or uncaught exceptions
    for (final screen in const [
      PersonalOnboardingView(),
      ActivityLoggerView(),
      AiWorkoutCoachView(embedded: true),
    ]) {
      await tester.pumpWidget(ProviderScope(
        overrides: [
          secureStorageServiceProvider.overrideWithValue(storage),
          authProvider.overrideWith((_) => _TestAuth(storage, fitnessMode: 'independent')),
        ],
        child: _harness(screen),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(tester.takeException(), isNull, reason: 'Failed rendering ${screen.runtimeType}');
    }

    // Independent 5-tab bar: Home, Activity, Workouts, Nutrition, Profile
    await tester.pumpWidget(_harness(Builder(
      builder: (context) => Scaffold(
        bottomNavigationBar: RepsiBottomNav(
          currentIndex: 0,
          onTap: (_) {},
          role: UserRole.user,
          customItems: memberNavItems(context, hasGym: false),
        ),
      ),
    )));
    await tester.pump();
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Activity'), findsOneWidget);
    expect(find.text('Workouts'), findsOneWidget);
    expect(find.text('Nutrition'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  test('GpsTrackerMath computes Haversine distance, pace, duration, and calories accurately', () {
    // Approx 1.11 km between 13.00,80.00 and 13.01,80.00
    final dist = GpsTrackerMath.haversineMeters(13.00, 80.00, 13.01, 80.00);
    expect(dist, closeTo(1111.9, 15.0));
    expect(GpsTrackerMath.formatDuration(65), '01:05');
    expect(GpsTrackerMath.formatDuration(3665), '01:01:05');
    expect(GpsTrackerMath.formatPaceSecPerKm(315), '5:15 /km');
    expect(GpsTrackerMath.estimateCalories(activityType: 'running', distanceKm: 5.0, durationSeconds: 1500), 325);
  });
}
