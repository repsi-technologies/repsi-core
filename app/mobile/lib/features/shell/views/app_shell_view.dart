import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../app/routes/route_names.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/models/user_model.dart';
import '../../../shared/navigation/repsi_adaptive_scaffold.dart';
import '../../../shared/navigation/sidebar_account_card.dart';
import '../../workspaces/providers/workspace_provider.dart';
import '../../auth/providers/auth_provider.dart';
import '../../../core/web/classic_web.dart';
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
    final slug = ref.read(authProvider).activeWorkspaceSlug;
    RepsiSideLink web(IconData icon, String label, String path) => RepsiSideLink(
          icon: icon,
          label: label,
          group: 'On the web',
          external: true,
          onTap: () => ClassicWeb.open(slug, path),
        );
    return [
      RepsiSideLink(icon: LucideIcons.userPlus, label: context.l10n.addMember, group: 'Quick actions', onTap: () => context.push(RouteNames.addMember)),
      RepsiSideLink(icon: LucideIcons.qrCode, label: 'Gym code & join requests', group: 'Quick actions', onTap: () => context.push(RouteNames.gymJoin)),
      RepsiSideLink(icon: LucideIcons.badgeCheck, label: 'Payment approvals', group: 'Gym', onTap: () => context.push(RouteNames.paymentApprovals)),
      RepsiSideLink(icon: LucideIcons.creditCard, label: context.l10n.membershipPlans, group: 'Gym', onTap: () => context.push(RouteNames.membershipPlans)),
      RepsiSideLink(icon: LucideIcons.lightbulb, label: context.l10n.businessInsights, group: 'Gym', onTap: () => context.push(RouteNames.aiInsights)),
      RepsiSideLink(icon: LucideIcons.bell, label: context.l10n.commonNotifications, group: 'Gym', onTap: () => context.push(RouteNames.notifications)),
      // Not in the app yet: open the classic web dashboard until each one is ported.
      web(LucideIcons.dumbbell, 'Trainers', 'trainers'),
      web(LucideIcons.calendarDays, 'Classes', 'classes'),
      web(LucideIcons.listChecks, 'Workouts', 'workouts'),
      web(LucideIcons.receipt, 'Receipts & day close', 'payments/finance'),
      web(LucideIcons.ticketPercent, 'Offers & coupons', 'memberships/offers'),
      web(LucideIcons.chartColumn, 'Reports', 'reports'),
      web(LucideIcons.target, 'CRM & leads', 'crm'),
      web(LucideIcons.megaphone, 'Broadcasts', 'broadcasts'),
      web(LucideIcons.globe, 'Website builder', 'website'),
      web(LucideIcons.settings, 'Settings & billing', 'settings'),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return RepsiAdaptiveScaffold(
      backgroundColor: context.palette.background,
      body: widget.navigationShell,
      currentIndex: widget.navigationShell.currentIndex,
      onTap: _onTabSelected,
      role: UserRole.owner,
      maxBodyWidth: 1280,
      sidebarFooter: const SidebarAccountCard(),
      sideLinks: _ownerLinks(context),
    );
  }
}
