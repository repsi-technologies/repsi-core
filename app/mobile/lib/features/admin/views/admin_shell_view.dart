import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/responsive/responsive.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/models/user_model.dart';
import '../../../shared/navigation/repsi_adaptive_scaffold.dart';
import '../../../shared/navigation/repsi_bottom_nav.dart';
import '../../../shared/navigation/sidebar_account_card.dart';
import '../../updates/update_gate.dart';
import '../admin_nav.dart';
import '../data/admin_client.dart';
import '../widgets/admin_kit.dart' show adminGutter;
import '../widgets/admin_search.dart';

/// The frame around every platform page: the full menu beside it on computers and tablets, five tabs
/// under it on phones, and search from anywhere (Ctrl+K).
class AdminShellView extends ConsumerStatefulWidget {
  const AdminShellView({super.key, required this.page, required this.child});

  /// The open page, e.g. `gyms`.
  final String page;
  final Widget child;

  @override
  ConsumerState<AdminShellView> createState() => _AdminShellViewState();
}

class _AdminShellViewState extends ConsumerState<AdminShellView> {
  static const _tabs = ['dashboard', 'gyms', 'users', 'analytics', 'more'];

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_key);
  }

  @override
  void didUpdateWidget(AdminShellView old) {
    super.didUpdateWidget(old);
    // Counts drop as work gets done, so read them again on each page change.
    if (old.page != widget.page) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? ref.invalidate(adminTasksProvider) : null);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_key);
    super.dispose();
  }

  bool _key(KeyEvent e) {
    final keys = HardwareKeyboard.instance;
    if (e is! KeyDownEvent || e.logicalKey != LogicalKeyboardKey.keyK || !(keys.isControlPressed || keys.isMetaPressed)) return false;
    showAdminSearch(context);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(adminMeProvider).valueOrNull;
    final counts = ref.watch(adminTaskCountsProvider);
    final open = adminSection(widget.page);
    final wide = MediaQuery.sizeOf(context).width >= RepsiBreakpoints.rail;
    final tab = _tabs.indexOf(widget.page);

    return UpdateGate(
      child: RepsiAdaptiveScaffold(
        role: UserRole.admin,
        currentIndex: wide ? (widget.page == 'dashboard' ? 0 : -1) : (tab < 0 ? 4 : tab),
        onTap: (i) => context.go('/admin/${_tabs[i]}'),
        customItems: [
          RepsiNavItem(icon: LucideIcons.layoutDashboard, label: context.l10n.commonHome),
          RepsiNavItem(icon: LucideIcons.building2, label: 'Gyms', inSidebar: false),
          RepsiNavItem(icon: LucideIcons.users, label: context.l10n.navUsers, inSidebar: false),
          RepsiNavItem(icon: LucideIcons.chartNoAxesColumn, label: context.l10n.navAnalytics, inSidebar: false),
          RepsiNavItem(icon: LucideIcons.ellipsis, label: context.l10n.commonMore, inSidebar: false),
        ],
        selectedLink: open?.name,
        sideLinks: [
          for (final s in adminSections)
            if (s.group.isNotEmpty && (me?.can(s.permission) ?? false))
              RepsiSideLink(icon: s.icon, label: s.name, group: s.group, count: counts(s), onTap: () => context.go(s.path)),
        ],
        sidebarFooter: const SidebarAccountCard(),
        maxBodyWidth: 1320,
        body: !wide
            ? widget.child
            : Column(children: [
                const _TopBar(),
                Expanded(child: widget.child),
              ]),
      ),
    );
  }
}

/// How much is waiting behind a menu item.
final adminTaskCountsProvider = Provider.autoDispose<int Function(AdminSection)>((ref) {
  final tasks = asList(ref.watch(adminTasksProvider).valueOrNull?['tasks']);
  final counts = {for (final t in tasks) '${t['key']}': asNum(t['count']).toInt()};
  return (s) => s.tasks.fold(0, (n, key) => n + (counts[key] ?? 0));
});

class _TopBar extends StatelessWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return LayoutBuilder(builder: (context, box) => Padding(
      padding: EdgeInsets.fromLTRB(adminGutter(box.maxWidth), 14, adminGutter(box.maxWidth), 0),
      child: Row(children: [
        Flexible(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Semantics(
              button: true,
              label: 'Search or jump to a page',
              excludeSemantics: true,
              child: Material(
                color: p.surface,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusDefault), side: BorderSide(color: p.border)),
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusDefault),
                  onTap: () => showAdminSearch(context),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    child: Row(children: [
                      Icon(LucideIcons.search, size: 16, color: p.textMuted),
                      const SizedBox(width: 10),
                      Expanded(
                          child: Text('Search or jump to a page',
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.bodySecondary.copyWith(color: p.textMuted))),
                      if (context.isDesktopUp)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(
                              color: p.surfaceSecondary, borderRadius: BorderRadius.circular(AppSpacing.radiusBadge), border: Border.all(color: p.border)),
                          child: Text('Ctrl K', style: AppTypography.caption.copyWith(fontSize: 12, color: p.textMuted)),
                        ),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ]),
    ));
  }
}
