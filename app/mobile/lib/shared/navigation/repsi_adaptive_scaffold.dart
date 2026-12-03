import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_typography.dart';
import '../../app/theme/repsi_palette.dart';
import '../models/user_model.dart';
import '../widgets/repsi_white_logo.dart';
import '../../core/responsive/responsive.dart';
import 'repsi_bottom_nav.dart';

/// Layout breakpoints shared by every shell and wide-screen screen.
class RepsiBreakpoints {
  /// From here up the shell shows a compact icon rail instead of the bottom bar (tablets).
  static const double rail = Breakpoints.tablet;

  /// From here up the rail expands into a labelled sidebar (desktop / web dashboard).
  static const double sidebar = Breakpoints.desktop;

  static bool isWide(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= rail;
}

/// A shortcut shown under the main tabs in the sidebar only (phones reach these from More).
class RepsiSideLink {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// Section title shown above the first link of each group (labelled sidebar only).
  final String? group;

  /// Opens outside the app (the classic web dashboard): shown with an arrow so it's never a surprise.
  final bool external;

  const RepsiSideLink({
    required this.icon,
    required this.label,
    required this.onTap,
    this.group,
    this.external = false,
  });
}

/// One scaffold for every role shell: bottom bar on phones, icon rail on tablets,
/// labelled sidebar on desktop and the web dashboard. The pages stay the same.
class RepsiAdaptiveScaffold extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final UserRole role;
  final List<RepsiNavItem>? customItems;
  final Widget body;
  final Color? backgroundColor;

  /// Extra sidebar shortcuts on wide screens.
  final List<RepsiSideLink> sideLinks;

  /// Pages built for phones stay readable on a 1440px monitor: on wide screens the body is
  /// centred and capped at this width. Null lets dashboard pages use the full width.
  final double? maxBodyWidth;

  /// Pinned to the bottom of the rail/sidebar on wide screens (the shells pass
  /// `SidebarAccountCard`: who is signed in, and the account menu).
  final Widget? sidebarFooter;

  const RepsiAdaptiveScaffold({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.body,
    this.role = UserRole.user,
    this.customItems,
    this.backgroundColor,
    this.sideLinks = const [],
    this.maxBodyWidth,
    this.sidebarFooter,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final items = customItems ?? RepsiBottomNav.getItemsForRole(context, role);

    if (width < RepsiBreakpoints.rail) {
      return Scaffold(
        backgroundColor: backgroundColor,
        body: body,
        bottomNavigationBar: RepsiBottomNav(
          currentIndex: currentIndex,
          onTap: onTap,
          role: role,
          customItems: customItems,
        ),
      );
    }

    return Scaffold(
      backgroundColor: backgroundColor,
      body: Row(
        children: [
          RepsiSideNav(
            items: items,
            currentIndex: currentIndex,
            onTap: onTap,
            extended: width >= RepsiBreakpoints.sidebar,
            links: sideLinks,
            footer: sidebarFooter,
          ),
          Expanded(
            child: maxBodyWidth == null
                ? body
                : Align(
                    alignment: Alignment.topCenter,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: maxBodyWidth!),
                      child: body,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class RepsiSideNav extends StatelessWidget {
  final List<RepsiNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;
  final bool extended;
  final List<RepsiSideLink> links;
  final Widget? footer;

  const RepsiSideNav({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
    required this.extended,
    this.links = const [],
    this.footer,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final active = context.isDarkMode ? AppColors.primaryBright : AppColors.primary;

    return Container(
      width: extended ? 240 : 76,
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(right: BorderSide(color: palette.border)),
      ),
      child: SafeArea(
        right: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(extended ? 20 : 0, 20, 0, 24),
              child: Align(
                alignment: extended ? Alignment.centerLeft : Alignment.center,
                child: RepsiWhiteLogo(
                  height: extended ? 26 : null,
                  width: extended ? null : 48,
                  color: palette.text,
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (var i = 0; i < items.length; i++)
                    _tile(
                      context,
                      icon: i == currentIndex ? (items[i].activeIcon ?? items[i].icon) : items[i].icon,
                      label: items[i].label,
                      selected: i == currentIndex,
                      activeColor: active,
                      onTap: () => onTap(i),
                    ),
                  for (var i = 0; i < links.length; i++) ...[
                    if (i == 0 || links[i].group != links[i - 1].group)
                      extended && links[i].group != null
                          ? Padding(
                              padding: const EdgeInsets.fromLTRB(12, 18, 12, 6),
                              child: Text(
                                links[i].group!.toUpperCase(),
                                style: AppTypography.caption.copyWith(
                                  fontSize: 11,
                                  letterSpacing: 0.6,
                                  fontWeight: FontWeight.w700,
                                  color: palette.textMuted,
                                ),
                              ),
                            )
                          : Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Divider(height: 1, color: palette.border),
                            ),
                    _tile(
                      context,
                      icon: links[i].icon,
                      label: links[i].label,
                      selected: false,
                      activeColor: active,
                      onTap: links[i].onTap,
                      external: links[i].external,
                    ),
                  ],
                ],
              ),
            ),
            if (footer != null) ...[
              Divider(height: 1, color: palette.border),
              footer!,
            ],
          ],
        ),
      ),
    );
  }

  Widget _tile(
    BuildContext context, {
    required IconData icon,
    required String label,
    required bool selected,
    required Color activeColor,
    required VoidCallback onTap,
    bool external = false,
  }) {
    final palette = context.palette;
    final color = selected ? activeColor : palette.textSecondary;
    final tile = Material(
      color: selected ? palette.primarySoft : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: extended ? 12 : 0, vertical: 11),
          child: Row(
            mainAxisAlignment: extended ? MainAxisAlignment.start : MainAxisAlignment.center,
            children: [
              Icon(icon, size: 20, color: color),
              if (extended) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.body.copyWith(
                      fontSize: 14,
                      color: color,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
                if (external) Icon(Icons.north_east_rounded, size: 14, color: palette.textMuted),
              ],
            ],
          ),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Semantics(
        selected: selected,
        button: true,
        label: external ? '$label (opens the web dashboard)' : label,
        excludeSemantics: true,
        child: extended ? tile : Tooltip(message: label, child: tile),
      ),
    );
  }
}
