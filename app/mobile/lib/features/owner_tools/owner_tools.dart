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

  /// The sidebar section it sits in.
  final String group;
  final String label;
  final String subtitle;
  final Widget page;

  /// The server's name for it, when Repsi can turn it off for a gym.
  final String? tool;
  const OwnerTool(this.icon, this.group, this.label, this.subtitle, this.page, [this.tool]);
}

const ownerTools = [
  OwnerTool(LucideIcons.dumbbell, 'Team', 'Trainers', 'Team, clients and assignments', OwnerTrainersView(), 'team'),
  OwnerTool(LucideIcons.calendarDays, 'Training', 'Classes', 'Schedule, bookings and check-ins', OwnerClassesView(), 'classes'),
  OwnerTool(LucideIcons.calendarHeart, 'Training', 'Events', 'Open days, challenges, who is coming', EventsView(manage: true), 'events'),
  OwnerTool(LucideIcons.listChecks, 'Training', 'Workouts', 'Programs and member assignments', OwnerWorkoutsView(), 'workouts'),
  OwnerTool(LucideIcons.receipt, 'Money', 'Receipts & day close', 'Receipts, refunds, dues, cash count', OwnerFinanceToolsView(), 'payments'),
  OwnerTool(LucideIcons.ticketPercent, 'Money', 'Offers & coupons', 'Discount codes for joining', OwnerOffersView(), 'offers'),
  OwnerTool(LucideIcons.chartColumn, 'Money', 'Reports', 'Run, save and export reports', OwnerReportsView(), 'reports'),
  OwnerTool(LucideIcons.target, 'Grow', 'CRM & leads', 'Leads, follow-ups, members at risk', OwnerCrmView(), 'crm'),
  OwnerTool(LucideIcons.megaphone, 'Grow', 'Broadcasts', 'Message all or some members', OwnerBroadcastsView(), 'broadcasts'),
  OwnerTool(LucideIcons.globe, 'Grow', 'Website', 'Your public page', OwnerWebsiteView(), 'website'),
  OwnerTool(LucideIcons.building2, 'Business', 'Business settings & billing', 'Profile, address, subscription', OwnerGymSettingsView()),
  OwnerTool(LucideIcons.wrench, 'Business', 'More tools', 'Check-in rules, renewals, staff roles, machines, imports', MoreGymToolsView()),
];
