import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'admin_nav.dart';
import 'data/admin_client.dart';
import 'views/admin_admins_view.dart';
import 'views/admin_affiliates_view.dart';
import 'views/admin_ai_view.dart';
import 'views/admin_analytics_view.dart';
import 'views/admin_audit_view.dart';
import 'views/admin_blog_view.dart';
import 'views/admin_calls_view.dart';
import 'views/admin_comms_view.dart';
import 'views/admin_costs_view.dart';
import 'views/admin_dashboard_view.dart';
import 'views/admin_features_view.dart';
import 'views/admin_gym_view.dart';
import 'views/admin_gyms_view.dart';
import 'views/admin_health_view.dart';
import 'views/admin_inbox_view.dart';
import 'views/admin_more_view.dart';
import 'views/admin_payments_view.dart';
import 'views/admin_people_view.dart';
import 'views/admin_post_view.dart';
import 'views/admin_settings_view.dart';
import 'views/admin_shop_view.dart';
import 'views/admin_subscriptions_view.dart';
import 'views/admin_support_view.dart';
import 'views/admin_user_view.dart';
import 'views/admin_users_view.dart';
import 'widgets/admin_kit.dart';

/// The page at `/admin/<page>` or `/admin/<page>/<item>`.
Page<void> adminPageOf(GoRouterState state, String page, {String? item}) => CustomTransitionPage<void>(
      key: ValueKey(state.matchedLocation),
      transitionDuration: const Duration(milliseconds: 120),
      reverseTransitionDuration: const Duration(milliseconds: 80),
      transitionsBuilder: (_, animation, __, child) => FadeTransition(opacity: animation, child: child),
      child: AdminGate(page, child: adminViewOf(page, item: item, search: state.uri.queryParameters['q'] ?? '')),
    );

/// Nothing here matches an address we don't know, so old links land on Home.
Widget adminViewOf(String page, {String? item, String search = ''}) {
  final key = ValueKey('$page/$item/$search');
  return switch ((page, item)) {
    ('more', _) => const AdminMoreView(),
    ('gyms', null) => AdminGymsView(key: key, search: search),
    ('gyms', 'approvals') => const AdminGymApprovalsView(),
    ('gyms', final id?) => AdminGymView(id, key: key),
    ('gyms-to-call', _) => const AdminCallsView(),
    ('users', null) => AdminUsersView(key: key, search: search),
    ('users', final id?) => AdminUserView(id, key: key),
    ('members', _) => AdminPeopleView(key: key, trainers: false, search: search),
    ('trainers', _) => AdminPeopleView(key: key, trainers: true, search: search),
    ('support', null) => const AdminSupportView(),
    ('support', final id?) => AdminTicketView(id, key: key),
    ('subscriptions', _) => const AdminSubscriptionsView(),
    ('payments', _) => const AdminPaymentsView(),
    ('blog', null) => const AdminBlogView(),
    ('blog', final id?) => AdminPostView(id, key: key),
    ('inbox', _) => const AdminInboxView(),
    ('shop', _) => const AdminShopView(),
    ('affiliates', _) => const AdminAffiliatesView(),
    ('email', _) => const AdminCommsView(key: ValueKey('email'), email: true),
    ('notifications', _) => const AdminCommsView(key: ValueKey('notifications'), email: false),
    ('analytics', _) => const AdminAnalyticsView(),
    ('costs', _) => const AdminCostsView(),
    ('ai', _) => const AdminAiView(),
    ('admins', _) => const AdminAdminsView(),
    ('features', _) => const AdminFeaturesView(),
    ('audit-logs', _) => const AdminAuditView(),
    ('health', _) => const AdminHealthView(),
    ('settings', _) => const AdminSettingsView(),
    _ => const AdminDashboardView(),
  };
}

/// Waits until we know what this admin may see, so a page never flashes before it is refused.
class AdminGate extends ConsumerWidget {
  const AdminGate(this.page, {super.key, required this.child});
  final String page;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final section = adminSection(page);
    final me = ref.watch(adminMeProvider);
    final title = section?.name ?? 'Home';
    if (me.valueOrNull case final admin?) {
      if (admin.can(section?.permission)) return child;
      return AdminPage(title: title, children: const [
        AdminPanel(
            child: AdminEmpty("You don't have access to this page", detail: 'Ask the root administrator if you need it.', icon: LucideIcons.lock)),
      ]);
    }
    return AdminPage(title: title, children: [
      me.hasError ? AdminFailed(adminError(me.error!), onRetry: () => ref.invalidate(adminMeProvider)) : const AdminSkeleton(rows: 8),
    ]);
  }
}
