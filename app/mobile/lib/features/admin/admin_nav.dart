import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// One page of the platform team's side of the app. Its address is `/admin/<slug>`.
class AdminSection {
  const AdminSection(this.slug, this.name, this.icon, this.group, {this.permission, this.words = '', this.tasks = const []});
  final String slug;
  final String name;
  final IconData icon;

  /// Menu heading it sits under; empty for Home.
  final String group;

  /// Shown only to admins who hold it. The server checks again on every call.
  final String? permission;

  /// Other words people search for.
  final String words;

  /// Waiting work (keys from `/superadmin/control/tasks`) counted beside the menu item.
  final List<String> tasks;

  String get path => '/admin/$slug';
}

const adminHome = '/admin/dashboard';

const adminSections = <AdminSection>[
  AdminSection('dashboard', 'Home', LucideIcons.layoutDashboard, '', permission: 'overview.read', words: 'overview dashboard tasks'),
  AdminSection('gyms', 'Gyms', LucideIcons.building2, 'Customers',
      permission: 'gyms.read', tasks: ['gym_approvals'], words: 'businesses studios approvals workspaces'),
  AdminSection('gyms-to-call', 'Gyms to call', LucideIcons.phoneCall, 'Customers',
      permission: 'gyms.read', words: 'at risk churn inactive trial ending'),
  AdminSection('users', 'Users', LucideIcons.users, 'Customers', permission: 'users.read', words: 'accounts people owners'),
  AdminSection('members', 'Members', LucideIcons.userRound, 'Customers', permission: 'gyms.read'),
  AdminSection('trainers', 'Trainers', LucideIcons.dumbbell, 'Customers', permission: 'gyms.read', words: 'coaches'),
  AdminSection('support', 'Support', LucideIcons.lifeBuoy, 'Customers',
      permission: 'support.read', tasks: ['tickets'], words: 'tickets help ai answers reports'),
  AdminSection('subscriptions', 'Subscriptions', LucideIcons.creditCard, 'Money',
      permission: 'billing.read', tasks: ['expirations', 'trial_endings'], words: 'plans trials renewals'),
  AdminSection('payments', 'Payments', LucideIcons.banknote, 'Money',
      permission: 'billing.read', tasks: ['failed_payments'], words: 'refunds coupons revenue'),
  AdminSection('blog', 'Blog', LucideIcons.newspaper, 'Website and marketing',
      permission: 'content.read', words: 'posts articles content write publish'),
  AdminSection('inbox', 'Website inbox', LucideIcons.inbox, 'Website and marketing',
      permission: 'support.read', tasks: ['site_messages'], words: 'partners careers jobs applications forms'),
  AdminSection('shop', 'Shop', LucideIcons.store, 'Website and marketing',
      permission: 'shop.read', tasks: ['product_approvals'], words: 'products nutrabay amazon'),
  AdminSection('affiliates', 'Affiliates', LucideIcons.handshake, 'Website and marketing', permission: 'shop.read', words: 'commission partners'),
  AdminSection('email', 'Email', LucideIcons.mail, 'Website and marketing', permission: 'comms.read', words: 'campaigns templates'),
  AdminSection('notifications', 'Notifications', LucideIcons.bell, 'Website and marketing',
      permission: 'comms.read', words: 'push announcement broadcast'),
  AdminSection('analytics', 'Analytics', LucideIcons.chartColumn, 'Numbers', permission: 'analytics.read', words: 'reports export charts'),
  AdminSection('costs', 'Costs and traffic', LucideIcons.wallet, 'Numbers',
      permission: 'analytics.read',
      tasks: ['wallet_low', 'ai_budget', 'codes_failing'],
      words: 'gemini spend fast2sms whatsapp otp messages visits clicks visitors profit money'),
  AdminSection('ai', 'AI usage', LucideIcons.brainCircuit, 'Numbers', permission: 'analytics.read', words: 'gemini limits budget credits'),
  AdminSection('admins', 'Admins', LucideIcons.userCog, 'System', words: 'super admins team permissions my security 2fa two-step sessions'),
  AdminSection('features', 'Features', LucideIcons.toggleRight, 'System', permission: 'features.manage', words: 'flags rollout'),
  AdminSection('audit-logs', 'Audit log', LucideIcons.fileText, 'System', permission: 'audit.read', words: 'history security'),
  AdminSection('health', 'System health', LucideIcons.activity, 'System', permission: 'health.read', words: 'status jobs database'),
  AdminSection('settings', 'Settings', LucideIcons.settings, 'System', permission: 'settings.read', words: 'maintenance notice branding'),
];

/// Things to do straight from search.
const adminActions = <(String label, String path, IconData icon, String permission, String words)>[
  ('Write a blog post', '/admin/blog/new', LucideIcons.newspaper, 'content.write', 'new article publish'),
  ('Put a notice on repsi.app', '/admin/settings', LucideIcons.settings, 'settings.write', 'announcement banner'),
  ('Review gym registrations', '/admin/gyms/approvals', LucideIcons.building2, 'gyms.write', 'approve reject'),
  ('Add shop products', '/admin/shop', LucideIcons.store, 'shop.write', 'nutrabay amazon many'),
];

AdminSection? adminSection(String slug) {
  for (final s in adminSections) {
    if (s.slug == slug) return s;
  }
  return null;
}

/// Whether a link from the server opens a page here. Never true for another site.
bool isAdminLink(String href) => RegExp(r'^/(superadmin|admin)(/|\?|$)').hasMatch(href);

/// The server and older messages name these pages by their former web address (`/superadmin/gyms`).
String adminPath(String href) {
  final uri = Uri.tryParse(href);
  if (uri == null || !isAdminLink(href)) return adminHome;
  final parts = uri.pathSegments.skip(1).where((s) => s.isNotEmpty).toList();
  if (parts.isEmpty || adminSection(parts.first) == null) return adminHome;
  return Uri(path: '/admin/${parts.join('/')}', queryParameters: uri.queryParameters.isEmpty ? null : uri.queryParameters).toString();
}
