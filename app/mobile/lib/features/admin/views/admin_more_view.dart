import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/routes/route_names.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../shared/animations/repsi_stagger.dart';
import '../../../shared/widgets/repsi_card.dart';
import '../../auth/providers/auth_provider.dart';
import 'admin_shop_view.dart';
import '../../../core/web/classic_web.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/widgets/language_selector_sheet.dart';
import '../../../app/theme/repsi_palette.dart';

class AdminMoreView extends ConsumerWidget {
  const AdminMoreView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final menuItems = [
      {'icon': Icons.shopping_bag_outlined, 'title': 'Shop products & affiliate stats', 'id': 'shop'},
      {'icon': Icons.translate_rounded, 'title': context.l10n.commonLanguage, 'id': 'language'},
      // The rest is the web control center (opens in the browser).
      {'icon': Icons.dashboard_customize_outlined, 'title': 'Control center', 'web': '/overview'},
      {'icon': Icons.article_outlined, 'title': 'Blog', 'web': '/blog'},
      {'icon': Icons.phone_in_talk_outlined, 'title': 'Gyms to call', 'web': '/gyms-to-call'},
      {'icon': Icons.inbox_outlined, 'title': 'Website inbox', 'web': '/inbox'},
      {'icon': Icons.how_to_reg_outlined, 'title': 'Gym approvals', 'web': '/gyms/approvals'},
      {'icon': Icons.tune_rounded, 'title': context.l10n.systemSettings, 'web': '/settings'},
      {'icon': Icons.security_rounded, 'title': 'Admins & audit log', 'web': '/audit-logs'},
      {'icon': Icons.notifications_none_rounded, 'title': context.l10n.systemAlerts, 'web': '/health'},
      {'icon': Icons.campaign_outlined, 'title': 'Notifications & email', 'web': '/notifications'},
      {'icon': Icons.help_outline_rounded, 'title': context.l10n.platformSupport, 'web': '/support'},
    ];

    return Scaffold(
      backgroundColor: context.palette.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          context.l10n.systemAdminSettings,
          style: AppTypography.heading.copyWith(fontSize: 18, fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.pageHorizontalPadding,
            vertical: 12,
          ),
          child: Column(
            children: [
              RepsiStaggerItem(
                index: 0,
                child: RepsiCard(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: context.palette.primarySoft,
                          border: Border.all(color: context.palette.primarySoft, width: 1.5),
                        ),
                        child: Center(
                          child: Icon(Icons.admin_panel_settings_rounded, color: context.palette.primaryDark, size: 24),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.l10n.superAdministrator,
                              style: AppTypography.headingSmall.copyWith(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: context.palette.text,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              context.l10n.adminFullAccess(ref.watch(authProvider).user?.email ?? ''),
                              style: AppTypography.caption.copyWith(
                                color: context.palette.textSecondary,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              ...List.generate(menuItems.length, (index) {
                final item = menuItems[index];
                return RepsiStaggerItem(
                  index: index + 1,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: RepsiCard(
                      onTap: () {
                        if (item['id'] == 'shop') {
                          Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminShopView()));
                          return;
                        }
                        if (item['id'] == 'language') {
                          LanguageSelectorSheet.show(context);
                          return;
                        }
                        if (item['web'] != null) ClassicWeb.openAdmin(item['web'] as String, context);
                      },
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                      child: Row(
                        children: [
                          Icon(item['icon'] as IconData, size: 20, color: context.palette.textSecondary),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              item['title'] as String,
                              style: AppTypography.headingSmall.copyWith(
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                                color: context.palette.text,
                              ),
                            ),
                          ),
                          Icon(item['web'] != null ? Icons.north_east_rounded : Icons.chevron_right_rounded, size: 20, color: context.palette.textMuted),
                        ],
                      ),
                    ),
                  ),
                );
              }),
              const SizedBox(height: 12),

              RepsiStaggerItem(
                index: menuItems.length + 1,
                child: RepsiCard(
                  onTap: () async {
                    await ref.read(authProvider.notifier).logout();
                    if (context.mounted) {
                      context.go(RouteNames.login);
                    }
                  },
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                  child: Row(
                    children: [
                      Icon(Icons.logout_rounded, size: 20, color: context.palette.error),
                      const SizedBox(width: 14),
                      Text(
                        context.l10n.commonSignOut,
                        style: AppTypography.headingSmall.copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: context.palette.error,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
