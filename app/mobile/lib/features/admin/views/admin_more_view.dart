import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../settings/settings_view.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../l10n/l10n.dart';
import '../../auth/providers/auth_provider.dart';
import '../../auth/views/sign_out_dialog.dart';
import '../admin_nav.dart';
import '../data/admin_client.dart';
import '../widgets/admin_kit.dart';
import 'admin_shell_view.dart';

/// Phones: every platform page, in the same groups as the menu on a computer.
class AdminMoreView extends ConsumerWidget {
  const AdminMoreView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final me = ref.watch(adminMeProvider);
    final counts = ref.watch(adminTaskCountsProvider);
    final groups = {for (final s in adminSections) if (s.group.isNotEmpty) s.group};

    Widget row(IconData icon, String label, VoidCallback onTap, {int count = 0, bool danger = false}) => ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          leading: Icon(icon, size: 20, color: danger ? p.error : p.textSecondary),
          title: Text(label, style: AppTypography.body.copyWith(color: danger ? p.error : p.text, fontWeight: FontWeight.w500)),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            if (count > 0) AdminBadge('$count', tone: statusTone('pending')),
            const SizedBox(width: 6),
            Icon(LucideIcons.chevronRight, size: 18, color: p.textMuted),
          ]),
          onTap: onTap,
        );

    Widget panel(String title, List<Widget> rows) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: AdminPanel(title: title, child: Column(children: rows)),
        );

    return AdminPage(
      title: context.l10n.commonMore,
      description: ref.watch(authProvider.select((s) => s.user?.email)),
      children: [
        me.when(
          loading: () => const AdminSkeleton(rows: 8),
          error: (e, _) => AdminFailed(adminError(e), onRetry: () => ref.invalidate(adminMeProvider)),
          data: (me) => Column(children: [
            for (final g in groups)
              if (adminSections.any((s) => s.group == g && me.can(s.permission)))
                panel(g, [
                  for (final s in adminSections)
                    if (s.group == g && me.can(s.permission)) row(s.icon, s.name, () => context.go(s.path), count: counts(s)),
                ]),
          ]),
        ),
        panel('This app', [
          row(LucideIcons.slidersHorizontal, 'Appearance and language', () => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(builder: (_) => const SettingsView()))),
          row(LucideIcons.logOut, context.l10n.commonSignOut, () => SignOutDialog.show(context), danger: true),
        ]),
      ],
    );
  }
}
