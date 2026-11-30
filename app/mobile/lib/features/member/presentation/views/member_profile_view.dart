import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../shared/animations/repsi_stagger.dart';
import '../../../../shared/widgets/repsi_card.dart';
import '../../../ai/views/ai_workout_coach_view.dart';
import '../../../auth/providers/auth_provider.dart';
import '../../../auth/views/account_security_dialogs.dart';
import '../../../auth/widgets/my_profile_photo.dart';
import '../../../notifications/views/notification_inbox_view.dart';
import 'membership_payments_view.dart';
import 'qr_attendance_view.dart';
import 'trainer_chat_view.dart';
import '../../../coaching/views/my_trainer_view.dart';
import '../../../coaching/views/workout_plan_view.dart';
import '../../../personal/data/personal_repository.dart';
import '../../../personal/views/health_steps_view.dart';
import '../../../personal/views/join_gym_sheet.dart';
import '../../../personal/views/personal_onboarding_view.dart';
import 'member_activity_view.dart';
import '../../../../shared/widgets/theme_mode_sheet.dart';
import '../../../../l10n/l10n.dart';
import '../../../../shared/widgets/language_selector_sheet.dart';
import '../../../../app/theme/repsi_palette.dart';

class MemberProfileView extends ConsumerWidget {
  const MemberProfileView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    final hasGym = user?.hasGym ?? false;
    final menuItems = [
      {
        'icon': LucideIcons.slidersHorizontal,
        'title': 'Fitness Profile & Goals',
        'route': 'personalProfile',
        'badge': null,
      },
      if (!hasGym) ...[
        {
          'icon': LucideIcons.trendingUp,
          'title': 'Progress & Body Measurements',
          'route': 'progress',
          'badge': null,
        },
        {
          'icon': LucideIcons.heartPulse,
          'title': 'Steps & Health Connect',
          'route': 'healthSteps',
          'badge': null,
        },
        {
          'icon': LucideIcons.award,
          'title': 'Goals & Achievements',
          'route': 'achievements',
          'badge': null,
        },
      ],
      {
        'icon': LucideIcons.building2,
        'title': hasGym ? 'Switch or Join Gym' : 'Join a Gym',
        'route': 'joinGym',
        'badge': hasGym ? 'GYM' : 'SOLO',
      },
      if (hasGym) ...[
        {
          'icon': LucideIcons.userRound,
          'title': context.l10n.myTrainer,
          'route': 'trainer',
          'badge': null
        },
        {
          'icon': LucideIcons.messageCircle,
          'title': context.l10n.messages,
          'route': 'messages',
          'badge': null
        },
        {
          'icon': LucideIcons.receipt,
          'title': context.l10n.paymentsAndInvoices,
          'route': 'payments',
          'badge': null
        },
        {
          'icon': LucideIcons.qrCode,
          'title': context.l10n.qrGymCheckIn,
          'route': 'attendance',
          'badge': null
        },
      ],
      {
        'icon': LucideIcons.flag,
        'title': context.l10n.myGoalAndPlan,
        'route': 'goal',
        'badge': null
      },
      {
        'icon': LucideIcons.brainCircuit,
        'title': context.l10n.aiWorkoutCoach,
        'route': 'aiCoach',
        'badge': 'AI'
      },
      {
        'icon': LucideIcons.bell,
        'title': context.l10n.notificationsAndAlerts,
        'route': 'notifications',
        'badge': null
      },
      {
        'icon': LucideIcons.languages,
        'title': context.l10n.commonLanguage,
        'route': 'language',
        'badge': null
      },
      {
        'icon': LucideIcons.sunMoon,
        'title': context.l10n.appearance,
        'route': 'theme',
        'badge': null
      },
      {
        'icon': LucideIcons.keyRound,
        'title': context.l10n.changePassword,
        'route': 'password',
        'badge': null
      },
      {
        'icon': LucideIcons.trash2,
        'title': context.l10n.deleteAccount,
        'route': 'delete',
        'badge': null
      },
    ];
    final userName =
        (user?.fullName.isNotEmpty == true) ? user!.fullName : context.l10n.commonMember;
    final userEmail = user?.email ?? '';

    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          context.l10n.commonMore,
          style: AppTypography.heading
              .copyWith(fontSize: 20, fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.pageHorizontalPadding,
            vertical: 12,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // User summary card
              RepsiStaggerItem(
                index: 0,
                child: RepsiCard(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      const MyProfilePhoto(size: 52),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              userName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.headingSmall.copyWith(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: context.palette.text,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              userEmail,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.caption.copyWith(
                                color: context.palette.textSecondary,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Menu Options
              ...List.generate(menuItems.length, (index) {
                final item = menuItems[index];
                final badge = item['badge'];

                return RepsiStaggerItem(
                  index: index + 1,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: RepsiCard(
                      onTap: () {
                        final route = item['route'];
                        if (route == 'personalProfile') {
                          Navigator.push(
                              context, MaterialPageRoute(builder: (_) => const PersonalOnboardingView(editMode: true)));
                        } else if (route == 'progress') {
                          Navigator.push(context, MaterialPageRoute(builder: (_) => const MemberActivityView()));
                        } else if (route == 'healthSteps') {
                          Navigator.push(context, MaterialPageRoute(builder: (_) => const HealthStepsView()));
                        } else if (route == 'achievements') {
                          _showAchievementsSheet(context, ref);
                        } else if (route == 'joinGym') {
                          Navigator.push(context, MaterialPageRoute(builder: (_) => const JoinGymView()));
                        } else if (route == 'trainer') {
                          Navigator.push(context, MaterialPageRoute(builder: (_) => const MyTrainerView()));
                        } else if (route == 'messages') {
                          Navigator.push(context, MaterialPageRoute(builder: (_) => const TrainerChatView()));
                        } else if (route == 'goal') {
                          Navigator.push(context, MaterialPageRoute(builder: (_) => const WorkoutPlanView()));
                        } else if (route == 'theme') {
                          ThemeModeSheet.show(context);
                        } else if (route == 'aiCoach') {
                          Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => const AiWorkoutCoachView()));
                        } else if (route == 'notifications') {
                          Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) =>
                                      const NotificationInboxView()));
                        } else if (route == 'payments') {
                          Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => const MembershipPaymentsView()));
                        } else if (route == 'attendance') {
                          Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => const QrAttendanceView()));
                        } else if (route == 'language') {
                          LanguageSelectorSheet.show(context);
                        } else if (route == 'password') {
                          showChangePasswordDialog(context, ref);
                        } else if (route == 'delete') {
                          showDeleteAccountDialog(context, ref);
                        }
                      },
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 15),
                      child: Row(
                        children: [
                          Icon(item['icon'] as IconData,
                              size: 20, color: context.palette.textSecondary),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              item['title'] as String,
                              style: AppTypography.headingSmall.copyWith(
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                                color: context.palette.text,
                              ),
                            ),
                          ),
                          if (badge != null) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: context.palette.primarySoft,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                badge as String,
                                style: TextStyle(
                                  color: context.palette.primaryDark,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          Icon(Icons.chevron_right_rounded,
                              size: 20, color: context.palette.textMuted),
                        ],
                      ),
                    ),
                  ),
                );
              }),
              const SizedBox(height: 12),

              // Sign Out button
              RepsiStaggerItem(
                index: menuItems.length + 1,
                child: RepsiCard(
                  onTap: () async {
                    await ref.read(authProvider.notifier).logout();
                    if (context.mounted) {
                      context.go(RouteNames.login);
                    }
                  },
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                  child: Row(
                    children: [
                      Icon(Icons.logout_rounded,
                          size: 20, color: context.palette.error),
                      const SizedBox(width: 14),
                      Text(
                        context.l10n.commonSignOut,
                        style: AppTypography.headingSmall.copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: context.palette.error,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showAchievementsSheet(BuildContext context, WidgetRef ref) async {
    final data = await ref.read(personalRepositoryProvider).fetchAchievements();
    if (!context.mounted) return;
    final milestones = (data['milestones'] as List? ?? const []).whereType<Map>().toList();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Goals & Achievements (${data['earned_count']}/${data['total_count']})',
                style: AppTypography.headingMedium,
              ),
              const SizedBox(height: 4),
              Text(
                'Current streak: ${data['current_streak_days']} days • Best: ${data['longest_streak_days']} days',
                style: AppTypography.caption,
              ),
              const SizedBox(height: 12),
              for (final m in milestones)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    m['earned'] == true ? LucideIcons.circleCheck : LucideIcons.circle,
                    color: m['earned'] == true ? const Color(0xFF047857) : context.palette.textMuted,
                  ),
                  title: Text(m['title']?.toString() ?? ''),
                  subtitle: Text('${m['description']} (${m['progress']} / ${m['target']})'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
