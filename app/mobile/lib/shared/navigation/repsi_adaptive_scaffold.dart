import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/theme/app_typography.dart';
import '../../app/theme/repsi_palette.dart';
import '../models/user_model.dart';
import '../widgets/repsi_white_logo.dart';
import '../../core/responsive/responsive.dart';
import 'repsi_bottom_nav.dart';
import 'sidebar_account_card.dart';
import 'sidebar_theme_switch.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';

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

  /// Work waiting there, shown beside the label.
  final int count;

  const RepsiSideLink({
    required this.icon,
    required this.label,
    required this.onTap,
    this.group,
    this.external = false,
    this.count = 0,
  });
}

/// What the signed-in shell shows in the sidebar. The sidebar itself is drawn once, around the
/// whole app, by [RepsiWideNavFrame], so pages opened from it (plans, gym code, tools…) keep it.
class WideNavConfig {
  final Object owner;
  final BuildContext hostContext;
  final List<RepsiNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<RepsiSideLink> links;
  final bool accountFooter;

  /// The link whose page the shell itself is showing (its pages are routes, not pushed on top).
  final String? selectedLink;

  const WideNavConfig({
    required this.owner,
    required this.hostContext,
    required this.items,
    required this.currentIndex,
    required this.onTap,
    required this.links,
    required this.accountFooter,
    this.selectedLink,
  });
}

/// The active shell's sidebar, or null (signed out, splash, onboarding).
final wideNavController = ValueNotifier<WideNavConfig?>(null);

/// Tells the sidebar when pages are pushed or popped, so it highlights what is really on screen
/// (a shortcut's page, not the tab underneath it). Registered on the app's root navigator.
class RepsiNavObserver extends NavigatorObserver {
  final changes = ValueNotifier<int>(0);
  void _bump() => changes.value++;
  @override
  void didPush(Route route, Route? previousRoute) => _bump();
  @override
  void didPop(Route route, Route? previousRoute) => _bump();
  @override
  void didRemove(Route route, Route? previousRoute) => _bump();
  @override
  void didReplace({Route? newRoute, Route? oldRoute}) => _bump();
}

final repsiNavObserver = RepsiNavObserver();

/// One scaffold for every role shell: bottom bar on phones; on tablets and desktop the shell
/// hands its tabs to [RepsiWideNavFrame], which keeps the sidebar on every page.
class RepsiAdaptiveScaffold extends StatefulWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final UserRole role;
  final List<RepsiNavItem>? customItems;
  final Widget body;
  final Color? backgroundColor;

  /// Extra sidebar shortcuts on wide screens.
  final List<RepsiSideLink> sideLinks;

  /// Label of the shortcut whose page is in [body], for shells whose shortcuts are routes.
  final String? selectedLink;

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
    this.selectedLink,
    this.maxBodyWidth,
    this.sidebarFooter,
  });

  @override
  State<RepsiAdaptiveScaffold> createState() => _RepsiAdaptiveScaffoldState();
}

class _RepsiAdaptiveScaffoldState extends State<RepsiAdaptiveScaffold> {
  void _register(List<RepsiNavItem> items) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      wideNavController.value = WideNavConfig(
        owner: this,
        hostContext: context,
        items: items,
        currentIndex: widget.currentIndex,
        onTap: widget.onTap,
        links: widget.sideLinks,
        accountFooter: widget.sidebarFooter != null,
        selectedLink: widget.selectedLink,
      );
    });
  }

  @override
  void dispose() {
    // Not during the tree lock: clear after this frame, unless another shell took over.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (wideNavController.value?.owner == this) wideNavController.value = null;
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final items = widget.customItems ?? RepsiBottomNav.getItemsForRole(context, widget.role);

    if (width < RepsiBreakpoints.rail) {
      return Scaffold(
        backgroundColor: widget.backgroundColor,
        body: widget.body,
        bottomNavigationBar: RepsiBottomNav(
          currentIndex: widget.currentIndex,
          onTap: widget.onTap,
          role: widget.role,
          customItems: widget.customItems,
        ),
      );
    }

    _register(items);
    return Scaffold(
      backgroundColor: widget.backgroundColor,
      body: widget.maxBodyWidth == null
          ? widget.body
          : Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: widget.maxBodyWidth!),
                child: widget.body,
              ),
            ),
    );
  }
}

/// Wraps the whole app (MaterialApp.builder): on tablets and desktop, while a signed-in shell is
/// up, the sidebar stays beside every page, including ones pushed over the shell. The sidebar can
/// be collapsed to an icon rail; the choice is remembered.
class RepsiWideNavFrame extends StatefulWidget {
  const RepsiWideNavFrame({super.key, required this.child, this.prefs});
  final Widget child;
  final SharedPreferences? prefs;

  static const prefKey = 'sidebar_expanded';

  @override
  State<RepsiWideNavFrame> createState() => _RepsiWideNavFrameState();
}

class _RepsiWideNavFrameState extends State<RepsiWideNavFrame> {
  // The sidebar needs an Overlay above it for tooltips; the app's own sits inside the Navigator.
  late final OverlayEntry _entry = OverlayEntry(builder: _buildFrame);
  bool? _expanded;

  @override
  void initState() {
    super.initState();
    _expanded = widget.prefs?.getBool(RepsiWideNavFrame.prefKey);
    wideNavController.addListener(_refresh);
    repsiNavObserver.changes.addListener(_onRouteChange);
  }

  /// The shortcut whose page is open over the shell; cleared once the shell is back on top.
  String? _openedLink;

  void _onRouteChange() {
    // Navigator callbacks can arrive mid-build: rebuild after this frame.
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  @override
  void didUpdateWidget(RepsiWideNavFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    _refresh();
  }

  @override
  void dispose() {
    wideNavController.removeListener(_refresh);
    repsiNavObserver.changes.removeListener(_onRouteChange);
    super.dispose();
  }

  void _refresh() {
    if (_entry.mounted) _entry.markNeedsBuild();
  }

  void _toggle(bool currentlyExpanded) {
    _expanded = !currentlyExpanded;
    widget.prefs?.setBool(RepsiWideNavFrame.prefKey, _expanded!);
    _refresh();
  }

  /// Back to the shell before switching tab or opening a shortcut, so pages don't pile up.
  void _toShell(WideNavConfig cfg) {
    if (!cfg.hostContext.mounted) return;
    final route = ModalRoute.of(cfg.hostContext);
    final nav = Navigator.maybeOf(cfg.hostContext);
    if (route != null && nav != null && !route.isCurrent) nav.popUntil((r) => r == route);
  }

  // Keeps the app's Navigator (and every open page) when the sidebar appears or goes away.
  final _childKey = GlobalKey(debugLabel: 'repsi-app-body');

  Widget _buildFrame(BuildContext context) {
    final cfg = wideNavController.value;
    final width = MediaQuery.sizeOf(context).width;
    final show = cfg != null && width >= RepsiBreakpoints.rail && cfg.hostContext.mounted;
    // Own semantics container: a page's modal barrier (BlockSemantics) must not hide the sidebar
    // from screen readers and keyboard users.
    final body = Expanded(
      child: Semantics(container: true, explicitChildNodes: true, child: KeyedSubtree(key: _childKey, child: widget.child)),
    );
    if (!show) return Row(textDirection: TextDirection.ltr, children: [body]);
    final extended = _expanded ?? width >= RepsiBreakpoints.sidebar;
    // A page pushed over the shell: the tab underneath isn't what's on screen.
    final onShell = ModalRoute.of(cfg.hostContext)?.isCurrent ?? true;
    if (onShell) _openedLink = null;
    return Material(
      color: context.palette.background,
      child: Row(
        children: [
          RepsiSideNav(
            items: cfg.items,
            currentIndex: onShell ? cfg.currentIndex : -1,
            selectedLink: onShell ? cfg.selectedLink : _openedLink,
            onTap: (i) {
              _openedLink = null;
              _toShell(cfg);
              cfg.onTap(i);
              _refresh();
            },
            extended: extended,
            onToggle: () => _toggle(extended),
            links: [
              for (final l in cfg.links)
                RepsiSideLink(
                  icon: l.icon,
                  label: l.label,
                  group: l.group,
                  external: l.external,
                  count: l.count,
                  onTap: () {
                    if (!l.external) {
                      _toShell(cfg);
                      _openedLink = l.label;
                    }
                    l.onTap();
                  },
                ),
            ],
            footer: cfg.accountFooter ? SidebarAccountCard(sheetContext: cfg.hostContext, extended: extended) : null,
          ),
          body,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Overlay(initialEntries: [_entry]);
}

class RepsiSideNav extends StatelessWidget {
  final List<RepsiNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;
  final bool extended;
  final List<RepsiSideLink> links;
  final Widget? footer;

  /// Label of the shortcut whose page is open (highlighted instead of a tab).
  final String? selectedLink;

  /// Collapses the sidebar to icons / expands it again.
  final VoidCallback? onToggle;

  const RepsiSideNav({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
    required this.extended,
    this.links = const [],
    this.footer,
    this.onToggle,
    this.selectedLink,
  });

  @override
  Widget build(BuildContext context) {
    const active = Colors.white;

    // Black in both themes; the hairline separates it from the dark page.
    return Container(
      width: extended ? 248 : 76,
      decoration: BoxDecoration(
        color: AppColors.ink,
        border: Border(right: BorderSide(color: context.isDarkMode ? AppColors.inkBorder : AppColors.ink)),
      ),
      child: SafeArea(
        right: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(extended ? 20 : 0, 16, extended ? 8 : 0, onToggle == null ? 24 : 12),
              child: extended
                  ? Row(children: [
                      RepsiWhiteLogo(height: 26, color: Colors.white),
                      const Spacer(),
                      if (onToggle != null) _toggleButton(collapse: true),
                    ])
                  : Column(children: [
                      RepsiWhiteLogo(width: 48, color: Colors.white),
                      if (onToggle != null) ...[const SizedBox(height: 8), _toggleButton(collapse: false)],
                    ]),
            ),
            Expanded(
              // Not a lazy list: the open page's link must exist to be scrolled to.
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (var i = 0; i < items.length; i++)
                    // "More" is a phone tab: on wide screens its pages are sidebar links.
                    if (items[i].inSidebar)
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
                              padding: const EdgeInsets.fromLTRB(12, 16, 12, 4),
                              child: Text(
                                links[i].group!,
                                style: AppTypography.caption.copyWith(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.inkTextSecondary,
                                ),
                              ),
                            )
                          : Padding(
                              padding: const EdgeInsets.fromLTRB(8, 6, 8, 10),
                              child: const Divider(height: 1, color: AppColors.inkBorder),
                            ),
                    _tile(
                      context,
                      icon: links[i].icon,
                      label: links[i].label,
                      selected: selectedLink != null && links[i].label == selectedLink,
                      activeColor: active,
                      onTap: links[i].onTap,
                      external: links[i].external,
                      count: links[i].count,
                    ),
                  ],
                ]),
              ),
            ),
            if (footer != null) ...[
              SidebarThemeSwitch(extended: extended),
              const Divider(height: 1, color: AppColors.inkBorder),
              footer!,
            ],
          ],
        ),
      ),
    );
  }

  Widget _toggleButton({required bool collapse}) => IconButton(
        tooltip: collapse ? 'Hide sidebar' : 'Show sidebar',
        onPressed: onToggle,
        icon: Icon(collapse ? Icons.keyboard_double_arrow_left_rounded : Icons.keyboard_double_arrow_right_rounded,
            size: 20, color: AppColors.inkTextSecondary),
      );

  Widget _tile(
    BuildContext context, {
    required IconData icon,
    required String label,
    required bool selected,
    required Color activeColor,
    required VoidCallback onTap,
    bool external = false,
    int count = 0,
  }) {
    final color = selected ? activeColor : AppColors.inkTextSecondary;
    final tile = Material(
      color: selected ? const Color(0xFF262626) : Colors.transparent,
      borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: extended ? 12 : 0, vertical: extended ? 9 : 11),
          child: Row(
            mainAxisAlignment: extended ? MainAxisAlignment.start : MainAxisAlignment.center,
            children: [
              Icon(icon, size: 20, color: selected ? AppColors.primary : color),
              if (extended) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.body.copyWith(
                      fontSize: 15,
                      color: color,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ),
                if (external) const Icon(Icons.north_east_rounded, size: 14, color: AppColors.inkTextSecondary),
                if (count > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(AppSpacing.radiusBadge)),
                    child: Text(count > 99 ? '99+' : '$count',
                        style: AppTypography.caption.copyWith(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.onPrimary)),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Semantics(
        selected: selected,
        button: true,
        label: external
            ? '$label (opens the web dashboard)'
            : count > 0
                ? '$label, $count waiting'
                : label,
        excludeSemantics: true,
        child: _InView(open: selected, child: extended ? tile : Tooltip(message: label, child: tile)),
      ),
    );
  }
}

/// Scrolls a long menu so the open page's link is on screen.
class _InView extends StatefulWidget {
  const _InView({required this.open, required this.child});
  final bool open;
  final Widget child;
  @override
  State<_InView> createState() => _InViewState();
}

class _InViewState extends State<_InView> {
  @override
  void initState() {
    super.initState();
    if (widget.open) _show();
  }

  @override
  void didUpdateWidget(_InView old) {
    super.didUpdateWidget(old);
    if (widget.open && !old.open) _show();
  }

  void _show() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        // Each does nothing when the link is already past its own edge.
        for (final edge in const [ScrollPositionAlignmentPolicy.keepVisibleAtEnd, ScrollPositionAlignmentPolicy.keepVisibleAtStart]) {
          Scrollable.ensureVisible(context, alignmentPolicy: edge);
        }
      });

  @override
  Widget build(BuildContext context) => widget.child;
}
