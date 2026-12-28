import '../../../personal/views/mode_toggle.dart' show mySpacesProvider;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../shared/animations/repsi_stagger.dart';
import '../../../ai/views/ai_connection_view.dart';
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
import '../../../owner_tools/records/member_records_views.dart';
import 'member_activity_view.dart';
import 'member_classes_view.dart';
import '../../../../shared/widgets/theme_mode_sheet.dart';
import '../../../../l10n/l10n.dart';
import '../../../../shared/widgets/language_selector_sheet.dart';
import '../../../../app/theme/repsi_palette.dart';

import '../../../../shared/widgets/dash_widgets.dart';
import '../../../../app/theme/app_colors.dart';
class MemberProfileView extends ConsumerWidget {
  const MemberProfileView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    final hasGym = user?.hasGym ?? false;
    final menuItems = [
      {
        'icon': LucideIcons.slidersHorizontal,
        'title': context.l10n.uiFitnessProfile,
        'route': 'personalProfile',
        'badge': null,
      },
      if (!hasGym) ...[
        {
          'icon': LucideIcons.trendingUp,
          'title': context.l10n.uiProgressBody,
          'route': 'progress',
          'badge': null,
        },
        {
          'icon': LucideIcons.heartPulse,
          'title': context.l10n.uiStepsHealth,
          'route': 'healthSteps',
          'badge': null,
        },
        {
          'icon': LucideIcons.award,
          'title': context.l10n.uiAchievements,
          'route': 'achievements',
          'badge': null,
        },
      ],
      {
        'icon': LucideIcons.building2,
        'title': hasGym ? context.l10n.uiSwitchGym : context.l10n.uiJoinGym,
        'route': 'joinGym',
        'badge': null,
      },
      if (hasGym) ...[
        {'icon': LucideIcons.calendarDays, 'title': context.l10n.trainerClasses, 'route': 'classes', 'badge': null},
        {'icon': LucideIcons.fileText, 'title': context.l10n.uiDocuments, 'route': 'documents', 'badge': null},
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
        'badge': null
      },
      {
        'icon': LucideIcons.plugZap,
        'title': context.l10n.uiOwnAi,
        'route': 'aiConnection',
        'badge': null
      },
      if (!(ref.watch(mySpacesProvider).valueOrNull ?? const []).any((g) => g['kind'] == 'coaching'))
        {
          'icon': LucideIcons.clipboardList,
          'title': context.l10n.coachStartOwn,
          'route': 'coachSetup',
          'badge': null
        },
      {
        'icon': LucideIcons.bell,
        'title': context.l10n.notificationsAndAlerts,
        'route': 'notifications',
        'badge': null
      },
      {
        // One settings page (theme light/dark/system, language, updates): no duplicate rows here.
        'icon': LucideIcons.settings,
        'title': context.l10n.uiSettingsMore,
        'route': 'settings',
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

    void open(String route) {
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
    } else if (route == 'classes') {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const MemberClassesView()));
    } else if (route == 'documents') {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const MemberDocumentsView(memberId: null, mine: true)));
    } else if (route == 'trainer') {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const MyTrainerView()));
    } else if (route == 'messages') {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const TrainerChatView()));
    } else if (route == 'goal') {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const WorkoutPlanView()));
    } else if (route == 'coachSetup') {
      context.push(RouteNames.coachSetup);
    } else if (route == 'theme') {
      ThemeModeSheet.show(context);
    } else if (route == 'aiCoach') {
      Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => const AiWorkoutCoachView()));
    } else if (route == 'aiConnection') {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const AiConnectionView()));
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
    } else if (route == 'settings') {
      context.push(RouteNames.settings);
    } else if (route == 'language') {
      LanguageSelectorSheet.show(context);
    } else if (route == 'password') {
      showChangePasswordDialog(context, ref);
    } else if (route == 'delete') {
      showDeleteAccountDialog(context, ref);
    }
    }

    final palette = context.palette;
    const settingsRoutes = {'notifications', 'settings', 'password', 'delete'};
    final fitness = menuItems.where((m) => !settingsRoutes.contains(m['route'])).toList();
    final settings = menuItems.where((m) => settingsRoutes.contains(m['route'])).toList();

    Widget group(List<Map<String, Object?>> items) => DashCard(
          padding: EdgeInsets.zero,
          child: Column(children: [
            for (final (i, item) in items.indexed) ...[
              if (i > 0) Divider(height: 1, indent: 46, color: palette.border),
              DashListRow(
                icon: item['icon'] as IconData,
                title: item['title'] as String,
                trailing: item['badge'] == null ? null : DashPill(item['badge'] as String),
                onTap: () => open(item['route'] as String),
              ),
            ],
          ]),
        );

    Widget label(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
          child: Text(text, style: AppTypography.labelLarge.copyWith(color: palette.text, fontWeight: FontWeight.w700, fontSize: 16)),
        );

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.pageHorizontalPadding, 12, AppSpacing.pageHorizontalPadding, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                IconButton(
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  icon: Icon(Icons.arrow_back_rounded, color: palette.text),
                  onPressed: () => context.canPop() ? context.pop() : context.go(RouteNames.dashboard),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: DashPageHeader(context.l10n.uiProfile, actions: [
                    DashHeaderAction(icon: LucideIcons.settings, tooltip: context.l10n.commonSettings, onTap: () => context.push(RouteNames.settings)),
                  ]),
                ),
              ]),
              RepsiStaggerItem(
                index: 0,
                child: DashCard(
                  onTap: () => open('personalProfile'),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(2),
                        decoration: const BoxDecoration(color: AppColors.tealSoft, shape: BoxShape.circle),
                        child: const MyProfilePhoto(size: 60),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(userName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.headingSmall.copyWith(fontSize: 18, fontWeight: FontWeight.w800, color: palette.text)),
                            if (userEmail.isNotEmpty)
                              Text(userEmail,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.caption.copyWith(color: palette.textSecondary, fontSize: 13)),
                            if ((user?.repId ?? '').isNotEmpty)
                              // Repsi ID: a gym can invite this person as a member or trainer with it.
                              InkWell(
                                onTap: () {
                                  Clipboard.setData(ClipboardData(text: user.repId!));
                                  ScaffoldMessenger.of(context)
                                      .showSnackBar(SnackBar(content: Text(context.l10n.uiRepIdCopied)));
                                },
                                // Long-press (or tap the QR icon) to show it as a QR a gym can scan.
                                onLongPress: () => _showRepQr(context, user.repId!),
                                child: Text(context.l10n.uiRepId(user!.repId!),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.caption.copyWith(color: palette.textMuted, fontSize: 11)),
                              ),
                            const SizedBox(height: 4),
                            Row(children: [
                              Flexible(
                                child: Text(context.l10n.uiEditProfile,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.caption.copyWith(color: context.palette.primaryDark, fontWeight: FontWeight.w700)),
                              ),
                              const Icon(LucideIcons.chevronRight, size: 14, color: AppColors.primary),
                            ]),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              label(context.l10n.uiMyFitness),
              RepsiStaggerItem(index: 1, child: group(fitness)),
              label(context.l10n.uiAppSettings),
              RepsiStaggerItem(index: 2, child: group(settings)),
              const SizedBox(height: 16),
              RepsiStaggerItem(
                index: 3,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    await ref.read(authProvider.notifier).logout();
                    if (context.mounted) context.go(RouteNames.login);
                  },
                  icon: const Icon(LucideIcons.logOut, size: 18),
                  label: Text(context.l10n.commonSignOut),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: palette.error,
                    side: BorderSide(color: palette.border),
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusButton)),
                  ),
                ),
              ),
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
                    color: m['earned'] == true ? AppColors.primary : context.palette.textMuted,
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


/// The user's Repsi ID as a QR: a gym owner scans it from "Add trainer" / "Add member".
void _showRepQr(BuildContext context, String repId) {
  showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(context.l10n.uiMyRepId),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.all(8),
          child: QrImageView(data: 'repsi:rep:$repId', size: 200, backgroundColor: Colors.white, gapless: true),
        ),
        const SizedBox(height: 12),
        SelectableText(repId, style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1.2)),
        const SizedBox(height: 4),
        const Text('A gym or studio scans this to add you as a member or trainer.', textAlign: TextAlign.center),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(context.l10n.uiClose))],
    ),
  );
}
