import '../../tools_off/tools_off.dart';
import '../../gym_admin/views/member_sections_view.dart';
import '../../updates/update_gate.dart';
import 'package:flutter/material.dart';
import '../../auth/widgets/verify_email_banner.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../app/routes/route_names.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/models/user_model.dart';
import '../../../shared/navigation/repsi_adaptive_scaffold.dart';
import '../../../shared/navigation/sidebar_account_card.dart';
import '../../workspaces/providers/workspace_provider.dart';
import '../../owner_tools/owner_tools.dart';
import '../../coaching/views/trainer_requests_view.dart';
import '../../auth/providers/auth_provider.dart';
import '../../staff/views/my_shift_view.dart';
import '../../staff/views/staff_admin_views.dart';
import '../../../shared/navigation/repsi_bottom_nav.dart';
import '../../../app/theme/repsi_palette.dart';

class AppShellView extends ConsumerStatefulWidget {
  final StatefulNavigationShell navigationShell;

  const AppShellView({
    super.key,
    required this.navigationShell,
  });

  @override
  ConsumerState<AppShellView> createState() => _AppShellViewState();
}

class _AppShellViewState extends ConsumerState<AppShellView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(workspaceProvider.notifier).fetchWorkspaces();
    });
  }

  void _onTabSelected(int index) {
    widget.navigationShell.goBranch(
      index,
      initialLocation: index == widget.navigationShell.currentIndex,
    );
  }

  List<RepsiSideLink> _ownerLinks(BuildContext context) {
    void open(Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    RepsiSideLink route(String group, IconData icon, String label, String path) =>
        RepsiSideLink(icon: icon, label: label, group: group, onTap: () => context.push(path));
    RepsiSideLink page(String group, IconData icon, String label, Widget page) =>
        RepsiSideLink(icon: icon, label: label, group: group, onTap: () => open(page));
    // Owner tools by the job they belong to, so the list reads like the gym's day.
    List<RepsiSideLink> tools(String group) =>
        [
          for (final t in ownerTools)
            if (t.group == group) RepsiSideLink(icon: t.icon, label: t.label, group: group, onTap: () => openTool(context, t.tool, t.page)),
        ];
    final l = context.l10n;
    return [
      route('Members', LucideIcons.userPlus, l.addMember, RouteNames.addMember),
      route('Members', LucideIcons.qrCode, l.uiJoinRequests, RouteNames.gymJoin),
      page('Members', LucideIcons.tags, l.uiMemberSections, const MemberSectionsView()),
      route('Money', LucideIcons.badgeCheck, l.uiPaymentApprovals, RouteNames.paymentApprovals),
      route('Money', LucideIcons.creditCard, l.membershipPlans, RouteNames.membershipPlans),
      ...tools('Money'),
      ...tools('Training'),
      ...tools('Grow'),
      route('Grow', LucideIcons.lightbulb, l.businessInsights, RouteNames.aiInsights),
      ...tools('Team'),
      route('Team', LucideIcons.userRoundPlus, l.addTrainer, RouteNames.addTrainer),
      page('Team', LucideIcons.inbox, l.trainerRequests, const TrainerRequestsView()),
      page('Team', LucideIcons.shieldCheck, l.staffAndPermissions, const StaffPermissionsView()),
      page('Team', LucideIcons.clock3, l.staffAttendance, const StaffAttendanceView()),
      ...tools('Business'),
      route('Business', LucideIcons.bell, l.commonNotifications, RouteNames.notifications),
      route('Business', LucideIcons.settings, l.commonSettings, RouteNames.settings),
    ];
  }

  /// Front-desk staff have no Finance page, so their tabs skip it.
  static const _staffTabs = [0, 1, 2, 4];

  List<RepsiSideLink> _staffLinks(BuildContext context) {
    final l = context.l10n;
    return [
      RepsiSideLink(icon: LucideIcons.userPlus, label: l.addMember, group: 'Members', onTap: () => context.push(RouteNames.addMember)),
      RepsiSideLink(
          icon: LucideIcons.clock3,
          label: l.myShiftAttendance,
          group: 'Me',
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MyShiftView()))),
      RepsiSideLink(icon: LucideIcons.bell, label: l.commonNotifications, group: 'Me', onTap: () => context.push(RouteNames.notifications)),
      RepsiSideLink(icon: LucideIcons.settings, label: l.commonSettings, group: 'Me', onTap: () => context.push(RouteNames.settings)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final staff = ref.watch(authProvider.select((s) => s.user?.isFrontDesk ?? false));
    final current = widget.navigationShell.currentIndex;
    final items = RepsiBottomNav.getItemsForRole(context, UserRole.owner);
    return UpdateGate(child: RepsiAdaptiveScaffold(
      backgroundColor: context.palette.background,
      body: VerifyEmailGate(child: widget.navigationShell),
      currentIndex: staff ? _staffTabs.indexOf(current).clamp(0, 3) : current,
      onTap: staff ? (i) => _onTabSelected(_staffTabs[i]) : _onTabSelected,
      customItems: staff ? [for (final i in _staffTabs) items[i]] : null,
      role: UserRole.owner,
      maxBodyWidth: 1280,
      sidebarFooter: const SidebarAccountCard(),
      sideLinks: staff ? _staffLinks(context) : _ownerLinks(context),
    ));
  }
}
