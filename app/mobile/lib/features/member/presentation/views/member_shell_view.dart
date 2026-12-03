import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../l10n/l10n.dart';
import '../../../../shared/models/user_model.dart';
import '../../../../shared/navigation/repsi_bottom_nav.dart';
import '../../../../shared/navigation/repsi_adaptive_scaffold.dart';
import '../../../../shared/navigation/sidebar_account_card.dart';
import '../../../ai/views/ai_workout_coach_view.dart';
import '../../../auth/providers/auth_provider.dart';
import '../../../coaching/views/workout_plan_view.dart';
import '../../../personal/views/personal_activity_hub_view.dart';
import '../../../personal/views/personal_nutrition_view.dart';
import 'member_activity_view.dart';
import 'member_home_view.dart';
import 'member_profile_view.dart';

/// 5-tab mobile shell:
/// - Independent users: Home, Activity (GPS + Steps), Workouts, Nutrition, Profile
/// - Gym-connected members: Home, Workouts, Progress, AI Coach, Profile
List<RepsiNavItem> memberNavItems(BuildContext context, {bool hasGym = true}) => hasGym
    ? [
        RepsiNavItem(icon: LucideIcons.house, label: context.l10n.commonHome),
        RepsiNavItem(icon: LucideIcons.dumbbell, label: 'Workouts'),
        RepsiNavItem(icon: LucideIcons.trendingUp, label: 'Progress'),
        RepsiNavItem(icon: LucideIcons.sparkles, label: 'AI Coach'),
        RepsiNavItem(icon: LucideIcons.user, label: 'Profile'),
      ]
    : [
        RepsiNavItem(icon: LucideIcons.house, label: context.l10n.commonHome),
        RepsiNavItem(icon: LucideIcons.footprints, label: 'Activity'),
        RepsiNavItem(icon: LucideIcons.dumbbell, label: 'Workouts'),
        RepsiNavItem(icon: LucideIcons.utensils, label: 'Nutrition'),
        RepsiNavItem(icon: LucideIcons.user, label: 'Profile'),
      ];

class MemberShellView extends ConsumerStatefulWidget {
  const MemberShellView({super.key});

  @override
  ConsumerState<MemberShellView> createState() => _MemberShellViewState();
}

class _MemberShellViewState extends ConsumerState<MemberShellView> {
  int _currentIndex = 0;

  void _select(int index) => setState(() => _currentIndex = index);

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider.select((s) => s.user));
    final hasGym = user?.hasGym ?? false;
    final navItems = memberNavItems(context, hasGym: hasGym);

    final pages = hasGym
        ? [
            MemberHomeView(
              onOpenWorkouts: () => _select(1),
              onOpenProgress: () => _select(2),
              onOpenAiCoach: () => _select(3),
            ),
            const WorkoutPlanView(embedded: true),
            const MemberActivityView(),
            const AiWorkoutCoachView(embedded: true),
            const MemberProfileView(),
          ]
        : [
            MemberHomeView(
              onOpenActivity: () => _select(1),
              onOpenWorkouts: () => _select(2),
              onOpenNutrition: () => _select(3),
              onOpenProgress: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MemberActivityView())),
              onOpenAiCoach: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AiWorkoutCoachView())),
            ),
            const PersonalActivityHubView(),
            const WorkoutPlanView(embedded: true),
            const PersonalNutritionView(embedded: true),
            const MemberProfileView(),
          ];

    return PopScope(
      canPop: _currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _select(0);
      },
      child: RepsiAdaptiveScaffold(
        body: IndexedStack(index: _currentIndex, children: pages),
        currentIndex: _currentIndex,
        onTap: _select,
        role: UserRole.user,
        customItems: navItems,
        maxBodyWidth: 840,
        sidebarFooter: const SidebarAccountCard(),
      ),
    );
  }
}
