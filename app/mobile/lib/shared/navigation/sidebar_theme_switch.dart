import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';
import '../../app/theme/repsi_palette.dart';
import '../../core/providers/theme_provider.dart';
import '../../l10n/l10n.dart';

/// Light or dark, one tap away at the foot of the side menu. "Follow the phone" stays in the
/// account sheet.
class SidebarThemeSwitch extends ConsumerWidget {
  const SidebarThemeSwitch({super.key, required this.extended});
  final bool extended;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = context.isDarkMode;
    void set(AppThemeMode mode) => ref.read(themeNotifierProvider.notifier).setTheme(mode);

    if (!extended) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Center(
          child: IconButton(
            tooltip: dark ? context.l10n.themeLight : context.l10n.themeDark,
            onPressed: () => set(dark ? AppThemeMode.light : AppThemeMode.dark),
            icon: Icon(dark ? LucideIcons.sun : LucideIcons.moon, size: 20, color: Colors.white),
          ),
        ),
      );
    }

    Widget option(IconData icon, String label, bool on, AppThemeMode mode) => Expanded(
          child: Semantics(
            button: true,
            selected: on,
            label: label,
            excludeSemantics: true,
            child: Material(
              color: on ? AppColors.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              child: InkWell(
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                onTap: () => set(mode),
                child: SizedBox(
                  height: 40,
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(icon, size: 17, color: on ? AppColors.onPrimary : AppColors.inkTextSecondary),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.button.copyWith(color: on ? AppColors.onPrimary : AppColors.inkTextSecondary)),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        );

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(border: Border.all(color: AppColors.inkBorder), borderRadius: BorderRadius.circular(AppSpacing.radiusButton)),
      child: Row(children: [
        option(LucideIcons.sun, context.l10n.themeLight, !dark, AppThemeMode.light),
        const SizedBox(width: 3),
        option(LucideIcons.moon, context.l10n.themeDark, dark, AppThemeMode.dark),
      ]),
    );
  }
}
