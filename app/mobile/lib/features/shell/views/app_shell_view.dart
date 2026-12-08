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
import '../../staff/views/staff_admin_views.dart';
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
    RepsiSideLink tool(IconData icon, String label, Widget page) => RepsiSideLink(
          icon: icon,
          label: label,
          group: 'Manage',
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page)),
        );
    return [
      RepsiSideLink(icon: LucideIcons.userPlus, label: context.l10n.addMember, group: 'Quick actions', onTap: () => context.push(RouteNames.addMember)),
      RepsiSideLink(icon: LucideIcons.qrCode, label: 'Gym code & join requests', group: 'Quick actions', onTap: () => context.push(RouteNames.gymJoin)),
      RepsiSideLink(icon: LucideIcons.badgeCheck, label: 'Payment approvals', group: 'Gym', onTap: () => context.push(RouteNames.paymentApprovals)),
      RepsiSideLink(icon: LucideIcons.creditCard, label: context.l10n.membershipPlans, group: 'Gym', onTap: () => context.push(RouteNames.membershipPlans)),
      RepsiSideLink(icon: LucideIcons.tags, label: 'Member sections', group: 'Gym',
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MemberSectionsView()))),
      RepsiSideLink(icon: LucideIcons.lightbulb, label: context.l10n.businessInsights, group: 'Gym', onTap: () => context.push(RouteNames.aiInsights)),
      RepsiSideLink(icon: LucideIcons.bell, label: context.l10n.commonNotifications, group: 'Gym', onTap: () => context.push(RouteNames.notifications)),
      // Everything that was under More on phones.
      RepsiSideLink(icon: LucideIcons.userPlus, label: context.l10n.addTrainer, group: 'Staff', onTap: () => context.push(RouteNames.addTrainer)),
      RepsiSideLink(icon: LucideIcons.inbox, label: context.l10n.trainerRequests, group: 'Staff',
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TrainerRequestsView()))),
      RepsiSideLink(icon: LucideIcons.shieldCheck, label: context.l10n.staffAndPermissions, group: 'Staff',
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const StaffPermissionsView()))),
      RepsiSideLink(icon: LucideIcons.clock3, label: context.l10n.staffAttendance, group: 'Staff',
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const StaffAttendanceView()))),
      for (final t in ownerTools) tool(t.icon, t.label, t.page),
      RepsiSideLink(icon: LucideIcons.settings, label: 'Settings', group: 'Manage', onTap: () => context.push(RouteNames.settings)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return UpdateGate(child: RepsiAdaptiveScaffold(
      backgroundColor: context.palette.background,
      body: VerifyEmailGate(child: widget.navigationShell),
      currentIndex: widget.navigationShell.currentIndex,
      onTap: _onTabSelected,
      role: UserRole.owner,
      maxBodyWidth: 1280,
      sidebarFooter: const SidebarAccountCard(),
      sideLinks: _ownerLinks(context),
    ));
  }
}
