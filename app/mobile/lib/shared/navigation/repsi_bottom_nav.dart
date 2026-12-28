import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_typography.dart';
import '../../shared/models/user_model.dart';
import '../animations/repsi_motion.dart';

import '../../l10n/l10n.dart';
import '../../app/theme/repsi_palette.dart';
class RepsiNavItem {
  final IconData icon;
  final IconData? activeIcon;
  final String label;

  /// False for the phone-only "More" tab: wide screens list its pages in the sidebar instead.
  final bool inSidebar;

  const RepsiNavItem({
    required this.icon,
    this.activeIcon,
    required this.label,
    this.inSidebar = true,
  });
}

class RepsiBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final UserRole role;
  final List<RepsiNavItem>? customItems;

  const RepsiBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
    this.role = UserRole.user,
    this.customItems,
  });

  static List<RepsiNavItem> getItemsForRole(BuildContext context, UserRole role) {
    switch (role) {
      case UserRole.trainer:
        return [
          RepsiNavItem(icon: LucideIcons.house, label: context.l10n.commonHome),
          RepsiNavItem(icon: LucideIcons.users, label: context.l10n.navClients),
          RepsiNavItem(icon: LucideIcons.calendarDays, label: context.l10n.navSchedule),
          RepsiNavItem(icon: LucideIcons.messageSquare, label: context.l10n.messages),
          RepsiNavItem(icon: LucideIcons.ellipsis, label: context.l10n.commonMore, inSidebar: false),
        ];
      case UserRole.owner:
      case UserRole.manager:
        return [
          RepsiNavItem(icon: LucideIcons.house, label: context.l10n.commonHome),
          RepsiNavItem(icon: LucideIcons.users, label: context.l10n.commonMembers),
          RepsiNavItem(icon: LucideIcons.scanLine, label: context.l10n.commonFrontDesk),
          RepsiNavItem(icon: LucideIcons.wallet, label: context.l10n.commonFinance),
          RepsiNavItem(icon: LucideIcons.ellipsis, label: context.l10n.commonMore, inSidebar: false),
        ];
      case UserRole.admin:
      case UserRole.superAdmin:
        return [
          RepsiNavItem(icon: LucideIcons.layoutDashboard, label: context.l10n.commonHome),
          RepsiNavItem(icon: LucideIcons.dumbbell, label: context.l10n.navGyms),
          RepsiNavItem(icon: LucideIcons.users, label: context.l10n.navUsers),
          RepsiNavItem(icon: LucideIcons.chartNoAxesColumn, label: context.l10n.navAnalytics),
          RepsiNavItem(icon: LucideIcons.settings, label: context.l10n.commonMore, inSidebar: false),
        ];
      case UserRole.user:
      case UserRole.staff:
        return [
          RepsiNavItem(icon: LucideIcons.house, label: context.l10n.commonHome),
          RepsiNavItem(icon: LucideIcons.dumbbell, label: context.l10n.navWorkout),
          RepsiNavItem(icon: LucideIcons.activity, label: context.l10n.navProgress),
          RepsiNavItem(icon: LucideIcons.calendarDays, label: context.l10n.navClasses),
          RepsiNavItem(icon: LucideIcons.ellipsis, label: context.l10n.commonMore, inSidebar: false),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = customItems ?? getItemsForRole(context, role);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.ink,
        border: Border(top: BorderSide(color: context.isDarkMode ? AppColors.inkBorder : AppColors.ink)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 68,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final slot = constraints.maxWidth / items.length;
              const lineWidth = 28.0;
              return Stack(
                children: [
                  // Orange line that slides to the selected tab.
                  AnimatedPositioned(
                    duration: RepsiMotion.nav,
                    curve: RepsiMotion.easeOut,
                    top: 0,
                    left: slot * currentIndex + (slot - lineWidth) / 2,
                    width: lineWidth,
                    height: 3,
                    child: const DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.vertical(bottom: Radius.circular(3)),
                      ),
                    ),
                  ),
                  Row(
                    children: List.generate(items.length, (index) {
                      return Expanded(
                        child: _RepsiNavItemWidget(
                          item: items[index],
                          isSelected: currentIndex == index,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            onTap(index);
                          },
                        ),
                      );
                    }),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _RepsiNavItemWidget extends StatelessWidget {
  final RepsiNavItem item;
  final bool isSelected;
  final VoidCallback onTap;

  const _RepsiNavItemWidget({
    required this.item,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = isSelected ? Colors.white : AppColors.inkTextSecondary;

    return Semantics(
      selected: isSelected,
      button: true,
      label: item.label,
      excludeSemantics: true,
      child: InkResponse(
        onTap: onTap,
        radius: 36,
        highlightShape: BoxShape.rectangle,
        containedInkWell: false,
        child: Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedScale(
                scale: isSelected ? 1.06 : 1.0,
                duration: RepsiMotion.nav,
                curve: RepsiMotion.easeBack,
                child: AnimatedSwitcher(
                  duration: RepsiMotion.icon,
                  child: Icon(
                    isSelected ? (item.activeIcon ?? item.icon) : item.icon,
                    key: ValueKey(isSelected),
                    size: 22,
                    color: isSelected ? AppColors.primary : color,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: AnimatedDefaultTextStyle(
                  duration: RepsiMotion.nav,
                  curve: RepsiMotion.easeOut,
                  style: AppTypography.caption.copyWith(
                    fontSize: 12.5,
                    height: 1.2,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    color: color,
                  ),
                  // Tamil/Malayalam labels are long: one line, shrink before clipping.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(item.label, maxLines: 1, softWrap: false),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
