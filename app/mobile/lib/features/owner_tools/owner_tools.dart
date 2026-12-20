import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../events/events_view.dart';
import 'broadcasts/owner_broadcasts_view.dart';
import 'classes/owner_classes_view.dart';
import 'crm/owner_crm_view.dart';
import 'finance_tools/owner_finance_tools_view.dart';
import 'offers/owner_offers_view.dart';
import 'records/gym_records_views.dart';
import 'reports/owner_reports_view.dart';
import 'settings/owner_gym_settings_view.dart';
import 'trainers/owner_trainers_view.dart';
import 'website/owner_website_view.dart';
import 'workouts/owner_workouts_view.dart';

/// Owner screens that used to open the web dashboard, now in the app. Shared by the sidebar
/// (tablet/desktop) and the More tab (phones).
class OwnerTool {
  final IconData icon;
  final String label;
  final String subtitle;
  final Widget page;
  const OwnerTool(this.icon, this.label, this.subtitle, this.page);
}

const ownerTools = [
  OwnerTool(LucideIcons.dumbbell, 'Trainers', 'Team, clients and assignments', OwnerTrainersView()),
  OwnerTool(LucideIcons.calendarDays, 'Classes', 'Schedule, bookings and check-ins', OwnerClassesView()),
  OwnerTool(LucideIcons.calendarHeart, 'Events', 'Open days, challenges, who is coming', EventsView(manage: true)),
  OwnerTool(LucideIcons.listChecks, 'Workouts', 'Programs and member assignments', OwnerWorkoutsView()),
  OwnerTool(LucideIcons.receipt, 'Receipts & day close', 'Receipts, refunds, dues, cash count', OwnerFinanceToolsView()),
  OwnerTool(LucideIcons.ticketPercent, 'Offers & coupons', 'Discount codes for joining', OwnerOffersView()),
  OwnerTool(LucideIcons.chartColumn, 'Reports', 'Run, save and export reports', OwnerReportsView()),
  OwnerTool(LucideIcons.target, 'CRM & leads', 'Enquiries, follow-ups, at-risk members', OwnerCrmView()),
  OwnerTool(LucideIcons.megaphone, 'Broadcasts', 'Message all or some members', OwnerBroadcastsView()),
  OwnerTool(LucideIcons.globe, 'Website', 'Your public gym page', OwnerWebsiteView()),
  OwnerTool(LucideIcons.building2, 'Gym settings & billing', 'Profile, address, subscription', OwnerGymSettingsView()),
  OwnerTool(LucideIcons.wrench, 'More gym tools', 'Check-in rules, renewals, staff roles, machines, imports', MoreGymToolsView()),
];
