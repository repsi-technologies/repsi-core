import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../shared/models/user_model.dart';
import '../../../../shared/navigation/repsi_bottom_nav.dart';
import '../../../ai/views/ai_workout_coach_view.dart';
import '../../../coaching/views/workout_plan_view.dart';
import 'member_activity_view.dart';
import 'member_home_view.dart';
import 'member_profile_view.dart';
import '../../../../l10n/l10n.dart';

/// Unified 5-tab mobile shell for both gym-connected members and independent fitness users.
List<RepsiNavItem> memberNavItems(BuildContext context) => [
      RepsiNavItem(icon: LucideIcons.house, label: context.l10n.commonHome),
      RepsiNavItem(icon: LucideIcons.dumbbell, label: 'Workouts'),
      RepsiNavItem(icon: LucideIcons.trendingUp, label: 'Progress'),
      RepsiNavItem(icon: LucideIcons.sparkles, label: 'AI Coach'),
      RepsiNavItem(icon: LucideIcons.user, label: 'Profile'),
    ];

class MemberShellView extends StatefulWidget {
  const MemberShellView({super.key});

  @override
  State<MemberShellView> createState() => _MemberShellViewState();
}

class _MemberShellViewState extends State<MemberShellView> {
  int _currentIndex = 0;

  void _select(int index) => setState(() => _currentIndex = index);

  @override
  Widget build(BuildContext context) {
    final pages = [
      MemberHomeView(
        onOpenWorkouts: () => _select(1),
        onOpenProgress: () => _select(2),
        onOpenAiCoach: () => _select(3),
      ),
      const WorkoutPlanView(embedded: true),
      const MemberActivityView(),
      const AiWorkoutCoachView(embedded: true),
      const MemberProfileView(),
    ];
    return PopScope(
      // Back from another tab returns to Home before leaving the app.
      canPop: _currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _select(0);
      },
      child: Scaffold(
        body: IndexedStack(index: _currentIndex, children: pages),
        bottomNavigationBar: RepsiBottomNav(
          currentIndex: _currentIndex,
          onTap: _select,
          role: UserRole.user,
          customItems: memberNavItems(context),
        ),
      ),
    );
  }
}
