import '../../../updates/update_gate.dart';
import 'package:flutter/material.dart';
import '../../../auth/widgets/verify_email_banner.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../app/theme/repsi_palette.dart';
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
import '../../../workouts/views/workout_days_view.dart';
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
            // Independent users: day types (Leg Day, Chest Day…) ticked on a calendar.
            const WorkoutDaysView(),
            const PersonalNutritionView(embedded: true),
            const MemberProfileView(),
          ];
    // On laptops the home dashboard spreads over two columns; the other tabs are reading
    // lists and stay a comfortable single column, centred.
    final shaped = [
      for (final (i, page) in pages.indexed) i == 0 ? page : _ReadingWidth(child: page),
    ];

    return PopScope(
      canPop: _currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _select(0);
      },
      child: UpdateGate(child: RepsiAdaptiveScaffold(
        body: VerifyEmailGate(child: IndexedStack(index: _currentIndex, children: shaped)),
        backgroundColor: context.palette.background,
        currentIndex: _currentIndex,
        onTap: _select,
        role: UserRole.user,
        customItems: navItems,
        maxBodyWidth: 1240,
        sidebarFooter: const SidebarAccountCard(),
      )),
    );
  }
}

/// Keeps list-style tabs at a readable width inside the wide shell.
class _ReadingWidth extends StatelessWidget {
  final Widget child;
  const _ReadingWidth({required this.child});

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 860), child: child),
      );
}
