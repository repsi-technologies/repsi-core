import '../../updates/update_gate.dart';
import 'package:flutter/material.dart';
import '../../../shared/models/user_model.dart';
import '../../../shared/navigation/repsi_adaptive_scaffold.dart';
import '../../../shared/navigation/sidebar_account_card.dart';
import 'admin_analytics_view.dart';
import 'admin_dashboard_view.dart';
import 'admin_gyms_view.dart';
import 'admin_more_view.dart';
import 'admin_shop_view.dart';
import 'admin_users_view.dart';
import '../../../core/web/classic_web.dart';

class AdminShellView extends StatefulWidget {
  const AdminShellView({super.key});

  @override
  State<AdminShellView> createState() => _AdminShellViewState();
}

class _AdminShellViewState extends State<AdminShellView> {
  int _currentIndex = 0;

  final List<Widget> _pages = const [
    AdminDashboardView(),
    AdminGymsView(),
    AdminUsersView(),
    AdminAnalyticsView(),
    AdminMoreView(),
  ];

  @override
  Widget build(BuildContext context) {
    return UpdateGate(child: RepsiAdaptiveScaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _pages,
      ),
      currentIndex: _currentIndex,
      onTap: (index) => setState(() => _currentIndex = index),
      role: UserRole.admin,
      maxBodyWidth: 1280,
      sidebarFooter: const SidebarAccountCard(),
      sideLinks: [
        RepsiSideLink(icon: Icons.dashboard_customize_outlined, label: 'Control center', group: 'Manage', external: true,
            onTap: () => ClassicWeb.openAdmin('/overview', context)),
        RepsiSideLink(icon: Icons.how_to_reg_outlined, label: 'Gym approvals', group: 'Manage', external: true,
            onTap: () => ClassicWeb.openAdmin('/gyms/approvals', context)),
        RepsiSideLink(icon: Icons.shopping_bag_outlined, label: 'Shop products', group: 'Manage',
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminShopView()))),
        RepsiSideLink(icon: Icons.settings_outlined, label: 'Platform settings', group: 'Manage',
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminMoreView()))),
      ],
    ));
  }
}
