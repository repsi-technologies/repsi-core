import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_typography.dart';
import '../../app/theme/repsi_palette.dart';
import '../../core/responsive/responsive.dart';
import '../../features/auth/providers/auth_provider.dart';
import '../widgets/repsi_avatar.dart';
import '../widgets/repsi_profile_bottom_sheet.dart';
import '../../app/theme/app_spacing.dart';

/// Who is signed in, at the foot of the desktop sidebar: name, role and gym, opening the profile
/// sheet (theme, language, switch gym, sign out). Phones reach the same sheet from their tabs.
class SidebarAccountCard extends ConsumerWidget {
  const SidebarAccountCard({super.key, this.sheetContext, this.extended});

  /// Context to open the account sheet from (the sidebar frame sits above the app's Navigator).
  final BuildContext? sheetContext;

  /// Labelled or avatar-only; defaults to the screen width.
  final bool? extended;

  static String roleLabel(String role, {required bool independent}) {
    if (independent) return 'Personal';
    return switch (role.replaceAll('_', '').toUpperCase()) {
      'OWNER' => 'Owner',
      'MANAGER' => 'Manager',
      'ADMIN' => 'Admin',
      'SUPERADMIN' => 'Platform admin',
      'TRAINER' => 'Trainer',
      'STAFF' => 'Staff',
      _ => 'Member',
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider.select((s) => s.user));
    if (user == null) return const SizedBox.shrink();
    final p = context.palette;
    // Same breakpoint at which the rail becomes the labelled sidebar.
    final extended = this.extended ?? MediaQuery.sizeOf(context).width >= Breakpoints.desktop;
    final role = roleLabel(user.role, independent: user.isIndependent);
    final gym = user.gymName;
    final subtitle = gym != null && gym.isNotEmpty && !user.isIndependent ? '$role · $gym' : role;

    final avatar = RepsiAvatar(name: user.fullName, imageUrl: user.avatarUrl, size: 34);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: Semantics(
        button: true,
        label: 'Account: ${user.fullName}, $subtitle',
        excludeSemantics: true,
        child: Material(
          color: p.surfaceSecondary.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            onTap: () => RepsiProfileBottomSheet.show(sheetContext != null && sheetContext!.mounted ? sheetContext! : context),
            child: Padding(
              padding: EdgeInsets.all(extended ? 10 : 8),
              child: extended
                  ? Row(
                      children: [
                        avatar,
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user.fullName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.body.copyWith(fontSize: 13.5, fontWeight: FontWeight.w600, color: p.text),
                              ),
                              Text(
                                subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.caption.copyWith(fontSize: 12, color: p.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.unfold_more_rounded, size: 18, color: p.textMuted),
                      ],
                    )
                  : Tooltip(message: user.fullName, child: Center(child: avatar)),
            ),
          ),
        ),
      ),
    );
  }
}
