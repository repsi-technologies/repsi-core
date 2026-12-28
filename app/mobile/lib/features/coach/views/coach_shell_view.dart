import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../l10n/l10n.dart';
import '../../../shared/models/user_model.dart';
import '../../../shared/navigation/repsi_adaptive_scaffold.dart';
import '../../../shared/navigation/repsi_bottom_nav.dart';
import '../../../shared/navigation/sidebar_account_card.dart';
import '../../auth/widgets/verify_email_banner.dart';
import '../../updates/update_gate.dart';
import 'coach_calendar_view.dart';
import 'coach_clients_view.dart';
import 'coach_menu_view.dart';
import 'coach_money_view.dart';
import 'coach_plans_view.dart';
import 'coach_today_view.dart';

/// A solo trainer's space: Today, Clients, Plans, Calendar and Money. Everything else is behind the
/// profile picture on Today (and in the sidebar on wide screens).
class CoachShellView extends StatefulWidget {
  const CoachShellView({super.key});

  @override
  State<CoachShellView> createState() => _CoachShellViewState();
}

class _CoachShellViewState extends State<CoachShellView> {
  int _index = 0;

  void _select(int i) => setState(() => _index = i);

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _select(0);
      },
      child: UpdateGate(
        child: RepsiAdaptiveScaffold(
          body: VerifyEmailGate(
            child: IndexedStack(index: _index, children: [
              CoachTodayView(onSelectTab: _select),
              const CoachClientsView(),
              const CoachPlansView(),
              const CoachCalendarView(),
              const CoachMoneyView(),
            ]),
          ),
          currentIndex: _index,
          onTap: _select,
          role: UserRole.trainer,
          customItems: [
            RepsiNavItem(icon: LucideIcons.house, label: l.commonToday),
            RepsiNavItem(icon: LucideIcons.users, label: l.navClients),
            RepsiNavItem(icon: LucideIcons.clipboardList, label: l.coachNavPlans),
            RepsiNavItem(icon: LucideIcons.calendarDays, label: l.coachNavCalendar),
            RepsiNavItem(icon: LucideIcons.indianRupee, label: l.coachNavMoney),
          ],
          maxBodyWidth: 1080,
          sidebarFooter: const SidebarAccountCard(),
          sideLinks: coachLinks(context, group: l.commonMore),
        ),
      ),
    );
  }
}
