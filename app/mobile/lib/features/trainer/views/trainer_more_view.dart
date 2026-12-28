import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/routes/route_names.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../shared/animations/repsi_stagger.dart';
import '../../../shared/widgets/dash_widgets.dart';
import '../../auth/providers/auth_provider.dart';
import '../../auth/widgets/my_profile_photo.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/widgets/language_selector_sheet.dart';
import '../../../shared/widgets/theme_mode_sheet.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../member/presentation/views/qr_attendance_view.dart';
import '../../owner_tools/classes/owner_classes_view.dart';
import '../../owner_tools/records/gym_records_views.dart';
import '../../owner_tools/workouts/owner_workouts_view.dart';
import '../../staff/data/staff_api.dart';
import '../../staff/views/my_shift_view.dart';
import '../../../app/theme/repsi_palette.dart';

class TrainerMoreView extends ConsumerWidget {
  /// Switches the trainer shell to another tab (clients, schedule, plans).
  final ValueChanged<int>? onSelectTab;

  const TrainerMoreView({super.key, this.onSelectTab});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    final l = context.l10n;
    final perms = ref.watch(myPermissionsProvider).valueOrNull ?? const <String>{};
    void push(Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    final menuItems = <(IconData, String, VoidCallback)>[
      (LucideIcons.clock3, l.myShiftAttendance, () => push(const MyShiftView())),
      if (perms.contains('attendance.record'))
        (LucideIcons.scanLine, l.markMemberAttendance, () => push(const QrAttendanceView(staffScanner: true))),
      (LucideIcons.messageSquare, l.messages, () => onSelectTab?.call(3)),
      (LucideIcons.users, l.myClients, () => onSelectTab?.call(1)),
      (LucideIcons.calendarDays, l.mySchedule, () => onSelectTab?.call(2)),
      if (perms.contains('bookings.manage')) (LucideIcons.calendarCheck, l.trainerClasses, () => push(const OwnerClassesView())),
      (LucideIcons.listChecks, l.coachWorkouts, () => push(const OwnerWorkoutsView())),
      (LucideIcons.utensils, l.coachDiets, () => push(const DietPlansView())),
      (LucideIcons.bell, l.commonNotifications, () => context.push(RouteNames.notifications)),
      (LucideIcons.languages, l.commonLanguage, () => LanguageSelectorSheet.show(context)),
      (LucideIcons.sunMoon, l.appearance, () => ThemeModeSheet.show(context)),
    ];

    return Scaffold(
      backgroundColor: context.palette.background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.pageHorizontalPadding, 16, AppSpacing.pageHorizontalPadding, 24),
          children: [
            DashPageHeader(l.commonMore),
            RepsiStaggerItem(
              index: 0,
              child: DashCard(
                child: Row(children: [
                  const MyProfilePhoto(size: 52),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(user?.fullName ?? l.commonTrainer,
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.headingSmall.copyWith(color: context.palette.text)),
                      if ((user?.gymName ?? '').isNotEmpty)
                        Text(user!.gymName!,
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.bodySmall.copyWith(color: context.palette.textSecondary)),
                    ]),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 14),
            RepsiStaggerItem(
              index: 1,
              child: DashCard(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(children: [
                  for (final (icon, title, onTap) in menuItems) DashListRow(icon: icon, title: title, onTap: onTap),
                ]),
              ),
            ),
            const SizedBox(height: 14),
            TextButton.icon(
              onPressed: () async {
                await ref.read(authProvider.notifier).logout();
                if (context.mounted) context.go(RouteNames.login);
              },
              icon: const Icon(LucideIcons.logOut, size: 18),
              label: Text(l.commonSignOut),
              style: TextButton.styleFrom(foregroundColor: context.palette.error, minimumSize: const Size.fromHeight(48)),
            ),
          ],
        ),
      ),
    );
  }
}
