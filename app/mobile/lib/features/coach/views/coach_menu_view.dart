import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/routes/route_names.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/providers/api_provider.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/navigation/repsi_adaptive_scaffold.dart';
import '../../../shared/widgets/dash_widgets.dart';
import '../../../shared/widgets/language_selector_sheet.dart';
import '../../../shared/widgets/theme_mode_sheet.dart';
import '../../auth/providers/auth_provider.dart';
import '../../auth/views/sign_out_dialog.dart';
import '../../auth/widgets/my_profile_photo.dart';
import '../../member/presentation/views/trainer_chat_view.dart';
import '../../owner_tools/broadcasts/owner_broadcasts_view.dart';
import '../../owner_tools/crm/owner_crm_view.dart';
import '../../owner_tools/records/gym_records_views.dart' show MemberPaymentSettingsView;
import '../../owner_tools/records/records_kit.dart';
import '../../owner_tools/reports/owner_reports_view.dart';
import '../../owner_tools/settings/owner_gym_settings_view.dart';
import '../../owner_tools/website/owner_website_view.dart';
import '../../tools_off/tools_off.dart';
import '../coach_api.dart' show coachSettingsProvider;
import 'form_checks_view.dart';

/// Everything a solo trainer can open besides the five tabs. A tool Repsi has turned off says so.
List<RepsiSideLink> coachLinks(BuildContext context, {required String group}) {
  final l = context.l10n;
  RepsiSideLink page(IconData icon, String label, Widget page, [String? tool]) => RepsiSideLink(
      icon: icon, label: label, group: group, onTap: () => openTool(context, tool, page));
  return [
    page(LucideIcons.messageSquare, l.messages, const TrainerChatView(asTrainer: true), 'messages'),
    page(LucideIcons.video, l.coachFormChecks, const FormChecksView()),
    page(LucideIcons.wallet, l.coachHowPaid, const MemberPaymentSettingsView(), 'payments'),
    page(LucideIcons.globe, l.coachWebsite, const OwnerWebsiteView(), 'website'),
    page(LucideIcons.target, l.coachEnquiries, const OwnerCrmView(), 'crm'),
    page(LucideIcons.megaphone, l.coachBroadcast, const OwnerBroadcastsView(), 'broadcasts'),
    page(LucideIcons.chartColumn, l.coachReports, const OwnerReportsView(), 'reports'),
    page(LucideIcons.creditCard, l.coachSubscription, const OwnerGymSettingsView()),
  ];
}

class CoachMenuView extends ConsumerWidget {
  const CoachMenuView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n, p = context.palette;
    final user = ref.watch(authProvider).user;
    final links = coachLinks(context, group: '');
    Widget group(List<Widget> rows) => Padding(
        padding: const EdgeInsets.only(bottom: 16), child: DashCard(padding: EdgeInsets.zero, child: Column(children: rows)));
    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(backgroundColor: p.background, title: Text(l.commonMore, style: AppTypography.heading.copyWith(color: p.text))),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 32), children: [
        Row(children: [
          const MyProfilePhoto(size: 60),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(user?.fullName ?? '', style: AppTypography.sectionHeading.copyWith(color: p.text)),
              Text(user?.gymName ?? '', style: AppTypography.caption.copyWith(color: p.textSecondary)),
            ]),
          ),
        ]),
        const SizedBox(height: 20),
        group([
          DashListRow(icon: LucideIcons.badgeCheck, title: l.coachMyDetails, subtitle: l.coachMyDetailsHint, onTap: () => editCoachDetails(context, ref)),
          for (final k in links) DashListRow(icon: k.icon, title: k.label, onTap: k.onTap),
        ]),
        group([
          DashListRow(icon: LucideIcons.bell, title: l.commonNotifications, onTap: () => context.push(RouteNames.notifications)),
          DashListRow(icon: LucideIcons.languages, title: l.commonLanguage, onTap: () => LanguageSelectorSheet.show(context)),
          DashListRow(icon: LucideIcons.sunMoon, title: l.appearance, onTap: () => ThemeModeSheet.show(context)),
          DashListRow(icon: LucideIcons.settings, title: l.commonSettings, onTap: () => context.push(RouteNames.settings)),
        ]),
        TextButton.icon(
          onPressed: () => SignOutDialog.show(context),
          icon: Icon(LucideIcons.logOut, size: 18, color: p.error),
          label: Text(l.commonSignOut, style: TextStyle(color: p.error)),
        ),
      ]),
    );
  }
}

/// Public details and the saved meeting link.
Future<void> editCoachDetails(BuildContext context, WidgetRef ref) async {
  final l = context.l10n;
  final api = ref.read(apiClientProvider);
  final Json now;
  try {
    now = await ref.read(coachSettingsProvider.future);
  } catch (_) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.errorGeneric)));
    return;
  }
  if (!context.mounted) return;
  final saved = await RecordForm.open(
      context,
      RecordForm(
        title: l.coachMyDetails,
        saveLabel: l.commonSave,
        initial: now,
        fields: [
          FieldSpec('default_meeting_link', l.coachMeetingLink, hint: 'https://meet.google.com/…'),
          FieldSpec('specialization', l.coachSpecialization),
          FieldSpec('experience', l.coachExperience),
          FieldSpec('bio', l.coachBio, kind: FieldKind.lines),
        ],
        onSave: (v) => api.put<dynamic>('/coach/settings', data: {for (final e in v.entries) e.key: e.value ?? ''}),
      ));
  if (saved) ref.invalidate(coachSettingsProvider);
}
