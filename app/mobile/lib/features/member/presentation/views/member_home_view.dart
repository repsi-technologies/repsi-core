import '../../../coach/coach_api.dart' show injuriesProvider;
import '../../../coach/views/coach_client_view.dart' show editInjuries;
import '../../../personal/views/mode_toggle.dart';
import '../../../coach/views/form_checks_view.dart';
import '../../../coach/views/my_sessions_view.dart';
import 'dart:async';

import '../../../../core/widget/home_widget_sync.dart';
import '../../../health/data/health_models.dart';

import 'package:flutter/material.dart';
import '../../../notifications/views/notification_bell.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/api/api_error.dart';
import '../../../../core/providers/storage_provider.dart';
import '../../../../shared/animations/repsi_press.dart';
import '../../../../shared/animations/repsi_stagger.dart';
import '../../../../shared/widgets/repsi_avatar.dart';
import '../../../../shared/widgets/repsi_button.dart';
import '../../../../shared/widgets/repsi_card.dart';
import '../../../../shared/widgets/repsi_skeleton.dart';
import '../../../attendance/providers/attendance_provider.dart';
import '../../../auth/providers/auth_provider.dart';
import '../../../events/events_view.dart';
import '../../../coaching/data/coaching_api.dart';
import '../../../coaching/data/coaching_models.dart';
import '../../../coaching/views/goal_setup_view.dart';
import '../../../coaching/views/my_trainer_view.dart';
import '../../../coaching/views/workout_plan_view.dart';
import '../../../health/providers/health_provider.dart';
import '../../data/member_repository.dart' show gymPaymentInstructionsProvider;
import '../../data/member_self_provider.dart';
import 'membership_payments_view.dart';
import 'qr_attendance_view.dart';
import '../../../trainer/views/trainer_diet_plan_view.dart';
import 'member_classes_view.dart';
import '../../../ai/views/ai_workout_coach_view.dart';
import '../../../personal/data/personal_repository.dart';
import '../widgets/home_dashboard.dart';
import '../../../activity/views/activity_history_view.dart';
import '../../../personal/providers/personal_provider.dart';
import '../../../workouts/start_workout.dart';
import '../../../workouts/views/pick_workout_view.dart';
import '../../../personal/views/health_steps_view.dart';
import '../../../personal/views/partner_shop_view.dart';
import '../../../personal/views/join_gym_sheet.dart';
import '../../../personal/views/personal_nutrition_view.dart';
import 'member_activity_view.dart';
import '../../../activity/engine/activity_kind.dart';
import '../../../activity/views/record_view.dart';
import '../../../../l10n/l10n.dart';
import '../../../../app/theme/repsi_palette.dart';
import '../../../../shared/money.dart';

class MemberHomeView extends ConsumerStatefulWidget {
  /// Switches the member shell to Activity, Workouts, Nutrition, Progress, or AI Coach tabs.
  final VoidCallback? onOpenActivity;
  final VoidCallback? onOpenWorkouts;
  final VoidCallback? onOpenNutrition;
  final VoidCallback? onOpenProgress;
  final VoidCallback? onOpenAiCoach;

  const MemberHomeView({
    super.key,
    this.onOpenActivity,
    this.onOpenWorkouts,
    this.onOpenNutrition,
    this.onOpenProgress,
    this.onOpenAiCoach,
  });

  @override
  ConsumerState<MemberHomeView> createState() => _MemberHomeViewState();
}

class _MemberHomeViewState extends ConsumerState<MemberHomeView> {
  @override
  void initState() {
    super.initState();
    // Reads the server copy and, if the member already connected Health Connect, refreshes it.
    Future.microtask(() => ref.read(healthProvider.notifier).load());
    Future.microtask(() => ref.read(personalFitnessProvider.notifier).refreshAll());
    Future.microtask(_promptForGoalOnce);
    Future.microtask(_enterGymIfMember);
  }

  /// One app, not two modes: a member who belongs to a gym always gets its modules on this same
  /// home. A personal-only session (older app, or after leaving and rejoining) moves into the gym;
  /// personal data is the user's either way.
  Future<void> _enterGymIfMember() async {
    final user = ref.read(authProvider).user;
    if (user == null || user.hasGym) return;
    try {
      final gyms = await ref.read(authServiceProvider).getMyWorkspaces();
      if (worksSomewhere(gyms)) return; // they chose Personal with the switch above
      final gym = gyms.where((g) {
        final role = '${g['role'] ?? ''}'.toUpperCase();
        return role == 'USER' || role == 'MEMBER';
      }).firstOrNull;
      final id = gym?['workspace_id']?.toString();
      if (id == null || id.isEmpty || !mounted) return;
      await ref.read(authProvider.notifier).switchWorkspace(id);
    } catch (_) {
      // Offline: stays personal until next time.
    }
  }

  /// New members are asked for their goal once per account; afterwards the home card invites them.
  Future<void> _promptForGoalOnce() async {
    final user = ref.read(authProvider).user;
    // Asked once per account (remembered on the server, so a skip holds on every device).
    if (user == null || !user.hasGym || user.goalPrompted) return;
    final userId = user.id;
    final prefs = ref.read(sharedPreferencesProvider);
    final key = 'repsi_goal_prompted_$userId';
    if (prefs?.getBool(key) == true) {
      // Asked on this device before the account remembered it: tell the server once.
      unawaited(ref.read(authProvider.notifier).markGoalPrompted());
      return;
    }
    try {
      final overview = await ref.read(coachingOverviewProvider.future);
      if (!mounted) return;
      if (overview.goal != null) {
        unawaited(ref.read(authProvider.notifier).markGoalPrompted());
        return;
      }
      await prefs?.setBool(key, true);
      await ref.read(authProvider.notifier).markGoalPrompted();
      if (!mounted) return;
      await Navigator.of(context).push(
          MaterialPageRoute(fullscreenDialog: true, builder: (_) => const GoalSetupView(openPlanWhenDone: false)));
    } catch (_) {
      // No member profile in this gym yet, or offline: the home card covers it later.
    }
  }

  Future<void> _refresh() async {
    final hasGym = ref.read(authProvider).user?.hasGym ?? false;
    await ref.read(personalFitnessProvider.notifier).refreshAll();
    if (hasGym) {
      ref.invalidate(memberSelfProvider);
      ref.invalidate(myAttendanceProvider);
      ref.invalidate(coachingOverviewProvider);
      ref.invalidate(workoutSuggestionsProvider);
    }
    await Future.wait([
      ref.read(healthProvider.notifier).load(),
      if (hasGym) ...[
        ref.read(memberSelfProvider.future).then((_) {}, onError: (_) {}),
        ref.read(myAttendanceProvider.future).then((_) {}, onError: (_) {}),
        ref.read(coachingOverviewProvider.future).then((_) {}, onError: (_) {}),
      ],
    ]);
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return context.l10n.greetingMorning;
    if (hour < 17) return context.l10n.greetingAfternoon;
    return context.l10n.greetingEvening;
  }

  Future<void> _addWater() async {
    await ref.read(personalRepositoryProvider).logWater({
      'amount_ml': 250,
      'client_ref': 'water-${DateTime.now().microsecondsSinceEpoch}',
    });
    await ref.read(personalFitnessProvider.notifier).refreshAll();
  }

  void _push(Widget page) => Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final palette = context.palette;
    final user = ref.watch(authProvider.select((s) => s.user));
    final hasGym = user?.hasGym ?? false;
    final fullName = user?.fullName ?? '';
    final firstName = fullName.trim().split(' ').firstOrNull ?? '';
    // One app for everyone: the personal tools are always here; joining a gym adds its modules
    // (pass, trainer, diet plan, fees, trainer's plan) to the same home instead of a second mode.
    void openTrainerPlan() => _push(const WorkoutPlanView());
    final actions = [
      if (hasGym) ...[
        if (!user!.inCoachingSpace) (LucideIcons.qrCode, l.myPass, () => _push(const QrAttendanceView())),
        (LucideIcons.receipt, context.l10n.uiFees, () => _push(const MembershipPaymentsView())),
        (LucideIcons.userRound, l.myTrainer, () => _push(const MyTrainerView())),
        (LucideIcons.video, l.coachMySessions, () => _push(const MySessionsView())),
        if (user.inCoachingSpace) (LucideIcons.scanEye, l.coachFormChecks, () => _push(const FormChecksView())),
        if (user.inCoachingSpace) (LucideIcons.heartPulse, l.coachInjuries, () async {
          final mine = await ref.read(injuriesProvider('me').future).then<String?>((v) => v, onError: (_) => null);
          if (context.mounted) await editInjuries(context, ref, 'me', mine);
        }),
        (LucideIcons.clipboardList, context.l10n.uiTrainerPlan, openTrainerPlan),
        (LucideIcons.salad, l.dietPlan, () => _push(const TrainerDietPlanView())),
        if (!user.inCoachingSpace) (LucideIcons.calendarDays, context.l10n.trainerClasses, () => _push(const MemberClassesView())),
        (LucideIcons.calendarHeart, context.l10n.uiEvents, () => _push(const EventsView(manage: false))),
      ],
      (LucideIcons.footprints, context.l10n.uiStartWalk, () => _push(const RecordView(initialKind: ActivityKind.walk))),
      (LucideIcons.zap, context.l10n.uiStartRun, () => _push(const RecordView(initialKind: ActivityKind.run))),
      (LucideIcons.house, context.l10n.uiHomeWorkout, () => _push(const PickWorkoutView(home: true))),
      (LucideIcons.dumbbell, context.l10n.uiGymWorkout, () => _push(const PickWorkoutView(home: false))),
      (LucideIcons.utensils, context.l10n.uiLogFood, widget.onOpenNutrition ?? () => _push(const PersonalNutritionView())),
      (LucideIcons.heartPulse, context.l10n.uiHealthData, () => _push(const HealthStepsView())),
      (LucideIcons.trendingUp, context.l10n.uiProgress, widget.onOpenProgress ?? () => _push(const MemberActivityView())),
      (LucideIcons.brainCircuit, l.aiCoach, widget.onOpenAiCoach ?? () => _push(const AiWorkoutCoachView())),
      (LucideIcons.shoppingBag, context.l10n.uiShop, () => _push(const PartnerShopView())),
      if (!hasGym) (LucideIcons.building2, context.l10n.uiJoinGym, () => _push(const JoinGymView())),
    ];
    Widget hero(bool wide) => _PersonalHomeHeroSection(
          onStartWorkout: () => startWorkout(context, ref),
          onOpenActivity: widget.onOpenActivity ?? () => _push(const RecordView()),
          onOpenWorkouts: widget.onOpenWorkouts ?? () => _push(const WorkoutPlanView()),
          onOpenNutrition: widget.onOpenNutrition ?? () => _push(const PersonalNutritionView()),
          onOpenAiCoach: widget.onOpenAiCoach ?? () => _push(const AiWorkoutCoachView()),
          onOpenProgress: widget.onOpenProgress,
          onOpenHealth: () => _push(const HealthStepsView()),
          onAddWater: _addWater,
          onOpenHistory: () => _push(const ActivityHistoryView()),
          wide: wide,
        );
    var i = 0;

    return Scaffold(
      backgroundColor: palette.background,
      floatingActionButton: AiCoachFab(onTap: widget.onOpenAiCoach ?? () => _push(const AiWorkoutCoachView())),
      body: SafeArea(
        child: LayoutBuilder(builder: (context, box) {
          // Two columns once the body is laptop-wide (sidebar already takes its share).
          final wide = box.maxWidth >= 900;
          final pad = wide ? 28.0 : AppSpacing.pageHorizontalPadding;
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              // Bottom room so the floating AI button never covers the last tile.
              padding: EdgeInsets.fromLTRB(pad, wide ? 24 : 12, pad, 96),
              children: [
                RepsiStaggerItem(
                  index: i++,
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_greeting(),
                                style: AppTypography.caption
                                    .copyWith(color: palette.textSecondary, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 2),
                            Text(
                              firstName.isEmpty ? l.letsTrain : firstName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.heading
                                  .copyWith(color: palette.text),
                            ),
                          ],
                        ),
                      ),
                      const NotificationBell(),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const ModeToggle(),
                // Gym modules first when the member belongs to one: goal/plan, fees, attendance.
                if (hasGym && wide) ...[
                  RepsiStaggerItem(
                    index: i++,
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(flex: 6, child: _CoachingSection(onOpenWorkouts: openTrainerPlan)),
                      const SizedBox(width: 20),
                      Expanded(
                        flex: 5,
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          const _MembershipCard(),
                          if (!(user?.inCoachingSpace ?? false)) ...[const SizedBox(height: 16), const _AttendanceCard()],
                        ]),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 20),
                ] else if (hasGym) ...[
                  RepsiStaggerItem(index: i++, child: _CoachingSection(onOpenWorkouts: openTrainerPlan)),
                  const SizedBox(height: 12),
                  RepsiStaggerItem(index: i++, child: const _MembershipCard()),
                  // A trainer's client has no gym door to check in at.
                  if (!(user?.inCoachingSpace ?? false)) ...[
                    const SizedBox(height: 12),
                    RepsiStaggerItem(index: i++, child: const _AttendanceCard()),
                  ],
                  const SizedBox(height: 20),
                ],
                RepsiStaggerItem(index: i++, child: hero(wide)),
                const SizedBox(height: 12),
                // Health Connect: connect, sync and today's synced numbers (manual logging elsewhere).
                RepsiStaggerItem(index: i++, child: const _ActivityCard()),
                const SizedBox(height: 20),
                Text(l.quickAccess, style: AppTypography.sectionHeading.copyWith(fontSize: 16, color: palette.text)),
                const SizedBox(height: 10),
                LayoutBuilder(builder: (context, c) {
                  const gap = 10.0;
                  final cols = wide ? 4 : 3;
                  final width = (c.maxWidth - gap * (cols - 1)) / cols;
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (final (n, a) in actions.indexed)
                        SizedBox(
                          width: width,
                          child: RepsiStaggerItem(
                            index: i + n,
                            delay: const Duration(milliseconds: 40),
                            child: _QuickAction(icon: a.$1, label: a.$2, onTap: a.$3),
                          ),
                        ),
                    ],
                  );
                }),
              ],
            ),
          );
        }),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _QuickAction({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return RepsiCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: palette.primarySoft, borderRadius: BorderRadius.circular(AppSpacing.radiusTile)),
              child: Icon(icon, color: AppColors.primary, size: 20),
            ),
            const SizedBox(height: 8),
            Text(label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.caption.copyWith(color: palette.text, fontWeight: FontWeight.w600, height: 1.25)),
          ],
        ),
      ),
    );
  }
}

/// Goal + plan hero (or the invitation to set one) and the member's trainer.
class _CoachingSection extends ConsumerWidget {
  final VoidCallback onOpenWorkouts;
  const _CoachingSection({required this.onOpenWorkouts});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final palette = context.palette;
    final overview = ref.watch(coachingOverviewProvider);
    return overview.when(
      loading: () => const RepsiSkeleton(height: 150),
      // No member profile in this gym (403) or offline: the rest of home still works.
      error: (_, __) => const SizedBox.shrink(),
      data: (o) {
        final assigned = ref.watch(activeGymAssignmentProvider).valueOrNull;
        final plan = ref.watch(workoutSuggestionsProvider).valueOrNull;
        final trainer = o.trainers.firstOrNull;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (assigned != null)
              _AssignedHomeCard(program: assigned, onTap: onOpenWorkouts)
            else if (o.goal == null)
              _SetGoalCard(
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    fullscreenDialog: true, builder: (_) => const GoalSetupView(openPlanWhenDone: false))),
              )
            else if (plan != null)
              GoalHeroCard(plan: plan, onTap: onOpenWorkouts)
            else
              const RepsiSkeleton(height: 150),
            const SizedBox(height: 12),
            RepsiCard(
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MyTrainerView())),
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  if (trainer != null)
                    RepsiAvatar(name: trainer.name, imageUrl: trainer.photoUrl, size: 44)
                  else
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(color: palette.primarySoft, shape: BoxShape.circle),
                      child: const Icon(Icons.sports_rounded, color: AppColors.primary),
                    ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          trainer?.name ?? (o.hasPendingRequest ? l.requestPendingTitle : l.getATrainer),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodySmall
                              .copyWith(fontWeight: FontWeight.w700, color: palette.text, fontSize: 15),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          trainer != null
                              ? (trainer.specialization ?? l.yourTrainer)
                              : (o.hasPendingRequest ? l.requestPendingShort : l.getATrainerHint),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.caption.copyWith(color: palette.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(trainer != null ? Icons.chat_bubble_outline_rounded : Icons.chevron_right_rounded,
                      color: trainer != null ? AppColors.primary : palette.textMuted),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _AssignedHomeCard extends StatelessWidget {
  final TemplateWorkoutProgram program;
  final VoidCallback onTap;
  const _AssignedHomeCard({required this.program, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return RepsiPress(
      onTap: onTap,
      pressedScale: 0.98,
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          color: AppColors.ink,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(LucideIcons.brainCircuit, size: 12, color: Colors.white),
                      const SizedBox(width: 4),
                      Text(
                        program.badge ?? context.l10n.uiAssignedPlan,
                        style: const TextStyle(
                            color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 0.5),
                      ),
                    ],
                  ),
                ),
                Text(
                  '${program.trainingDays} Days',
                  style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              program.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.heading
                  .copyWith(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800, height: 1.15),
            ),
            if (program.description.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                program.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 13),
              ),
            ],
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.play_arrow_rounded, color: AppColors.onPrimary, size: 18),
                  const SizedBox(width: 6),
                  Text(context.l10n.uiStartWorkout,
                      style: TextStyle(color: AppColors.onPrimary, fontSize: 13, fontWeight: FontWeight.w800)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SetGoalCard extends StatelessWidget {
  final VoidCallback onTap;
  const _SetGoalCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return RepsiPress(
      onTap: onTap,
      pressedScale: 0.98,
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          color: AppColors.ink,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.setGoalCardTitle,
                      style: AppTypography.heading
                          .copyWith(color: AppColors.inkText, fontSize: 20, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text(l.setGoalCardBody,
                      style: AppTypography.bodySmall.copyWith(color: AppColors.inkTextSecondary, height: 1.4)),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text(l.setMyGoal,
                          style: AppTypography.bodySmall.copyWith(color: AppColors.onPrimary, fontWeight: FontWeight.w700)),
                      const SizedBox(width: 6),
                      const Icon(Icons.arrow_forward_rounded, color: AppColors.onPrimary, size: 16),
                    ]),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.primary.withValues(alpha: 0.16),
              ),
              child: const Icon(Icons.flag_rounded, color: AppColors.primaryBright, size: 32),
            ),
          ],
        ),
      ),
    );
  }
}

class _MembershipCard extends ConsumerWidget {
  const _MembershipCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(memberSelfProvider);
    return RepsiCard(
      padding: const EdgeInsets.all(16),
      child: profile.when(
        loading: () => const RepsiSkeleton(height: 48),
        error: (e, _) => _InlineError(
          message: e is ApiError ? e.message : context.l10n.errorLoadMembership,
          onRetry: () => ref.invalidate(memberSelfProvider),
        ),
        data: (member) {
          final m = member.membership;
          if (m == null) {
            return Text(context.l10n.noMembershipYet,
                style: AppTypography.bodySecondary.copyWith(color: context.palette.textSecondary));
          }
          final days = m.daysLeft.inDays;
          final expired = m.daysLeft.isNegative;
          final soon = !expired && days <= 7;
          // Fees the gym set (e.g. at join approval) are surfaced here, not only on the payments screen.
          final due = ref.watch(gymPaymentInstructionsProvider).valueOrNull?.amountDue ?? 0;
          final status = Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Plan name and pricing stay on the membership screen; home shows status only.
                    Text(context.l10n.commonMembership,
                        style: AppTypography.sectionHeading.copyWith(color: context.palette.text)),
                    const SizedBox(height: 2),
                    Text(
                      expired
                          ? context.l10n.memberExpiredOn(L10n.date(m.endDate))
                          : context.l10n.memberValidUntil(L10n.date(m.endDate)),
                      style: AppTypography.bodySecondary.copyWith(color: context.palette.textSecondary),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: expired
                      ? context.palette.errorSoft
                      : (soon ? context.palette.warningSoft : context.palette.successSoft),
                  borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                ),
                child: Text(
                  expired
                      ? context.l10n.commonExpired
                      : (soon ? context.l10n.commonDaysLeft(days) : context.l10n.commonActive),
                  style: AppTypography.caption.copyWith(
                    fontWeight: FontWeight.w700,
                    color: expired
                        ? context.palette.errorDark
                        : (soon ? context.palette.warningDark : context.palette.successDark),
                  ),
                ),
              ),
            ],
          );
          if (due <= 0) return status;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            status,
            const SizedBox(height: 12),
            RepsiPress(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MembershipPaymentsView())),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: context.palette.warningSoft,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                ),
                child: Row(children: [
                  Icon(LucideIcons.receipt, size: 16, color: context.palette.warningDark),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('${Money.format(due)} due',
                        style: AppTypography.bodySmall
                            .copyWith(fontWeight: FontWeight.w700, color: context.palette.warningDark)),
                  ),
                  Text(context.l10n.uiPayNow,
                      style: AppTypography.bodySmall.copyWith(fontWeight: FontWeight.w700, color: context.palette.primaryDark)),
                  const Icon(LucideIcons.chevronRight, size: 16, color: AppColors.primary),
                ]),
              ),
            ),
          ]);
        },
      ),
    );
  }
}

class _AttendanceCard extends ConsumerWidget {
  const _AttendanceCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final attendance = ref.watch(myAttendanceProvider);
    return RepsiCard(
      padding: const EdgeInsets.all(16),
      child: attendance.when(
        loading: () => const RepsiSkeleton(height: 84),
        error: (e, _) => _InlineError(
          message: e is ApiError ? e.message : context.l10n.errorLoadYourAttendance,
          onRetry: () => ref.invalidate(myAttendanceProvider),
        ),
        data: (a) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _Metric(
                    value: '${a.streakDays}',
                    label: context.l10n.commonDayStreak,
                    icon: Icons.local_fire_department_rounded,
                    color: AppColors.primary),
                _Metric(
                    value: '${a.thisWeekVisits}',
                    label: context.l10n.commonThisWeek,
                    icon: Icons.event_available_rounded,
                    color: context.palette.success),
                _Metric(
                    value: '${a.thisMonthVisits}',
                    label: context.l10n.commonThisMonth,
                    icon: Icons.calendar_month_rounded,
                    color: context.palette.info),
              ],
            ),
            const SizedBox(height: 14),
            RepsiButton(
              text: a.isInside
                  ? context.l10n.memberCheckedInSince(DateFormat.jm().format(a.activeVisit!.checkInTime))
                  : context.l10n.checkInWithQr,
              variant: a.isInside ? RepsiButtonVariant.outline : RepsiButtonVariant.primary,
              isFullWidth: true,
              leadingIcon:
                  Icon(a.isInside ? Icons.check_circle_outline_rounded : Icons.qr_code_scanner_rounded, size: 18),
              onPressed: () async {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => const QrAttendanceView()));
                ref.invalidate(myAttendanceProvider);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _ActivityCard extends ConsumerWidget {
  const _ActivityCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final health = ref.watch(healthProvider);
    final notifier = ref.read(healthProvider.notifier);
    final nf = NumberFormat.decimalPattern();

    Widget body;
    if (health.availability == HealthAvailability.unsupported && !health.connected) {
      // iPhone (PWA), web and other non-Health-Connect devices: offer manual logging instead of a
      // dead end.
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.l10n.healthAndroidOnly,
              style: AppTypography.bodySecondary.copyWith(color: context.palette.textSecondary)),
          const SizedBox(height: 12),
          RepsiButton(
            text: context.l10n.healthLogManually,
            variant: RepsiButtonVariant.outline,
            isFullWidth: true,
            leadingIcon: const Icon(Icons.directions_walk_rounded, size: 18),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HealthStepsView())),
          ),
        ],
      );
    } else if (!health.connected) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            health.availability == HealthAvailability.available
                ? context.l10n.healthConnectPitch
                : context.l10n.healthConnectNeeded,
            style: AppTypography.bodySecondary.copyWith(color: context.palette.textSecondary),
          ),
          const SizedBox(height: 12),
          RepsiButton(
            text: switch (health.availability) {
              HealthAvailability.available => context.l10n.healthConnect,
              HealthAvailability.updateRequired => context.l10n.healthUpdate,
              _ => context.l10n.healthInstall,
            },
            variant: RepsiButtonVariant.outline,
            isFullWidth: true,
            isLoading: health.syncing,
            onPressed: notifier.connect,
          ),
        ],
      );
    } else {
      final today = health.summary.today;
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _Metric(
                  value: nf.format(today?.steps ?? 0),
                  label: context.l10n.steps,
                  icon: Icons.directions_walk_rounded,
                  color: context.palette.info),
              _Metric(
                value: nf.format((today?.activeCalories ?? 0).round()),
                label: context.l10n.activeKcal,
                icon: Icons.local_fire_department_rounded,
                color: AppColors.primary,
              ),
              _Metric(
                value: ((today?.distanceMeters ?? 0) / 1000).toStringAsFixed(1),
                label: 'km',
                icon: Icons.route_rounded,
                color: context.palette.success,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            [
              context.l10n.healthAverageSteps(nf.format(health.summary.averageSteps)),
              if (health.summary.lastSyncedAt != null)
                context.l10n.healthSyncedAt(DateFormat.jm().format(health.summary.lastSyncedAt!)),
            ].join(' · '),
            style: AppTypography.caption.copyWith(color: context.palette.textSecondary),
          ),
          Wrap(
            children: [
              TextButton(
                onPressed: health.syncing ? null : () => notifier.sync(force: true),
                child: Text(context.l10n.syncNow),
              ),
              TextButton(
                onPressed: health.syncing ? null : () => _confirmDisconnect(context, notifier),
                child: Text(context.l10n.disconnect),
              ),
            ],
          ),
        ],
      );
    }

    return RepsiCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                  child: Text(context.l10n.todaysActivity,
                      style: AppTypography.sectionHeading.copyWith(fontSize: 16, color: context.palette.text))),
              if (health.syncing)
                const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
            ],
          ),
          const SizedBox(height: 10),
          body,
          if (health.error != null) ...[
            const SizedBox(height: 8),
            Text(health.error!, style: AppTypography.caption.copyWith(color: context.palette.error)),
          ],
        ],
      ),
    );
  }

  Future<void> _confirmDisconnect(BuildContext context, HealthNotifier notifier) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.l10n.healthDisconnectTitle),
        content: Text(context.l10n.healthDisconnectBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(context.l10n.commonCancel)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(context.l10n.disconnect)),
        ],
      ),
    );
    if (ok == true) await notifier.disconnect();
  }
}

class _Metric extends StatelessWidget {
  final String value;
  final String label;
  final IconData icon;
  final Color color;

  const _Metric({required this.value, required this.label, required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: AppTypography.heading.copyWith(fontSize: 20, color: context.palette.text)),
          ),
          Text(label, style: AppTypography.caption.copyWith(color: context.palette.textSecondary)),
        ],
      ),
    );
  }
}

class _InlineError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _InlineError({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(Icons.error_outline_rounded, color: context.palette.error, size: 20),
        const SizedBox(width: 8),
        Expanded(
            child: Text(message, style: AppTypography.bodySecondary.copyWith(color: context.palette.textSecondary))),
        TextButton(onPressed: onRetry, child: Text(context.l10n.commonRetry)),
      ],
    );
  }
}

class _PersonalHomeHeroSection extends ConsumerWidget {
  final VoidCallback onStartWorkout;
  final VoidCallback onOpenActivity;
  final VoidCallback onOpenWorkouts;
  final VoidCallback onOpenNutrition;
  final VoidCallback onOpenAiCoach;
  final VoidCallback? onOpenProgress;
  final VoidCallback onOpenHealth;
  final Future<void> Function() onAddWater;
  final VoidCallback onOpenHistory;
  final bool wide;

  const _PersonalHomeHeroSection({
    this.wide = false,
    required this.onStartWorkout,
    required this.onOpenActivity,
    required this.onOpenWorkouts,
    required this.onOpenNutrition,
    required this.onOpenAiCoach,
    required this.onOpenHealth,
    required this.onAddWater,
    required this.onOpenHistory,
    this.onOpenProgress,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final state = ref.watch(personalFitnessProvider);
    final health = ref.watch(healthProvider);
    final home = state.home;
    final planned = plannedToday(state, DateTime.now());
    final streak = (home?['streak_days'] as num?)?.toInt() ?? 0;
    final weekSessions = (home?['weekly_sessions'] as num?)?.toInt() ?? 0;
    final profile = state.profile ?? (home?['profile'] as Map<String, dynamic>?);

    final summary = home?['today_summary'] is Map
        ? Map<String, dynamic>.from(home!['today_summary'] as Map)
        : const <String, dynamic>{};
    final serverSteps = (summary['steps'] as num?)?.toInt() ?? 0;
    final stepsToday = serverSteps > 0 ? serverSteps : health.summary.todaySteps;
    final stepGoal = (summary['step_goal'] as num?)?.toInt() ?? (profile?['daily_step_goal'] as num?)?.toInt() ?? 10000;
    final activeMin = (summary['active_minutes'] as num?)?.toInt() ?? 0;
    final calories = (summary['calories_burned'] as num?)?.toInt() ?? 0;
    final waterMl = (summary['water_ml'] as num?)?.toInt() ?? 0;
    final waterGoal = (summary['water_goal_ml'] as num?)?.toInt() ?? 2500;
    final ach = home?['achievements_summary'] is Map
        ? Map<String, dynamic>.from(home!['achievements_summary'] as Map)
        : const <String, dynamic>{};
    // Same numbers on the Android home screen widget (deduplicated, no-op elsewhere).
    if (home != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => HomeWidgetSync.push(
            steps: stepsToday,
            stepGoal: stepGoal,
            streakDays: streak,
            waterMl: waterMl,
            todayWorkout: planned.map((r) => r.name).join(' + '),
          ));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.pendingOffline.isNotEmpty) ...[
          RepsiCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                const Icon(LucideIcons.cloudOff, size: 18, color: AppColors.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${state.pendingOffline.length} workout(s) saved offline waiting to sync',
                    style: AppTypography.caption.copyWith(color: palette.text, fontWeight: FontWeight.w600),
                  ),
                ),
                TextButton(
                  onPressed: () => ref.read(personalFitnessProvider.notifier).syncOfflineQueue(),
                  child: Text(context.l10n.uiSyncNow),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (wide) ...[
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              flex: 7,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                TodayActivityCard(
                  steps: stepsToday,
                  stepGoal: stepGoal,
                  streak: streak,
                  activeMinutes: activeMin,
                  calories: calories,
                  waterMl: waterMl,
                  waterGoal: waterGoal,
                  startLabel: planned.length == 1 ? context.l10n.uiStartNamed(planned.single.name) : context.l10n.uiStartWorkout,
                  onStart: onStartWorkout,
                  onSteps: onOpenHealth,
                ),
                const SizedBox(height: 16),
                HomeStatTiles(
                  weekly: '$weekSessions',
                  milestones: '${ach['earned_count'] ?? 0}/${ach['total_count'] ?? 7}',
                  distance: '${home?['weekly_distance_km'] ?? 0} km',
                  onTap: onOpenProgress,
                ),
              ]),
            ),
            const SizedBox(width: 20),
            Expanded(
              flex: 5,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                TodayProgressCard(
                  waterMl: waterMl,
                  waterGoal: waterGoal,
                  steps: stepsToday,
                  stepGoal: stepGoal,
                  onAddWater: onAddWater,
                  onSteps: onOpenHealth,
                  onViewAll: onOpenProgress,
                  caloriesEaten: (summary['calories_consumed'] as num?)?.round() ?? 0,
                  calorieGoal: (summary['calorie_goal'] as num?)?.round() ?? 2000,
                  onFood: onOpenNutrition,
                ),
                const SizedBox(height: 16),
                RecentActivityCard(onSeeAll: onOpenHistory, onRecord: onOpenActivity),
              ]),
            ),
          ]),
        ] else ...[
          TodayActivityCard(
            steps: stepsToday,
            stepGoal: stepGoal,
            streak: streak,
            activeMinutes: activeMin,
            calories: calories,
            waterMl: waterMl,
            waterGoal: waterGoal,
            startLabel: planned.length == 1 ? context.l10n.uiStartNamed(planned.single.name) : context.l10n.uiStartWorkout,
            onStart: onStartWorkout,
            onSteps: onOpenHealth,
          ),
          const SizedBox(height: 12),
          HomeStatTiles(
            weekly: '$weekSessions',
            milestones: '${ach['earned_count'] ?? 0}/${ach['total_count'] ?? 7}',
            distance: '${home?['weekly_distance_km'] ?? 0} km',
            onTap: onOpenProgress,
          ),
          const SizedBox(height: 12),
          TodayProgressCard(
            waterMl: waterMl,
            waterGoal: waterGoal,
            steps: stepsToday,
            stepGoal: stepGoal,
            onAddWater: onAddWater,
            onSteps: onOpenHealth,
            onViewAll: onOpenProgress,
            caloriesEaten: (summary['calories_consumed'] as num?)?.round() ?? 0,
            calorieGoal: (summary['calorie_goal'] as num?)?.round() ?? 2000,
            onFood: onOpenNutrition,
          ),
          const SizedBox(height: 18),
          RecentActivityCard(onSeeAll: onOpenHistory, onRecord: onOpenActivity),
        ],
      ],
    );
  }
}
