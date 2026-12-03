import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../app/routes/route_names.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/models/user_model.dart';
import '../../../shared/navigation/repsi_adaptive_scaffold.dart';
import '../../workspaces/providers/workspace_provider.dart';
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

  @override
  Widget build(BuildContext context) {
    return RepsiAdaptiveScaffold(
      backgroundColor: context.palette.background,
      body: widget.navigationShell,
      currentIndex: widget.navigationShell.currentIndex,
      onTap: _onTabSelected,
      role: UserRole.owner,
      maxBodyWidth: 1280,
      sideLinks: [
        RepsiSideLink(
          icon: LucideIcons.userPlus,
          label: context.l10n.addMember,
          onTap: () => context.push(RouteNames.addMember),
        ),
        RepsiSideLink(
          icon: LucideIcons.lightbulb,
          label: context.l10n.businessInsights,
          onTap: () => context.push(RouteNames.aiInsights),
        ),
        RepsiSideLink(
          icon: LucideIcons.bell,
          label: context.l10n.commonNotifications,
          onTap: () => context.push(RouteNames.notifications),
        ),
      ],
    );
  }
}
