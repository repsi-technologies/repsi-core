import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../shared/widgets/photo_banner.dart';
import '../admin_nav.dart';
import '../data/admin_client.dart';
import '../widgets/admin_kit.dart';
import '../widgets/admin_search.dart';
import 'admin_calls_view.dart';

/// Home for the platform team: what needs someone today, then how Repsi is doing.
class AdminDashboardView extends ConsumerStatefulWidget {
  const AdminDashboardView({super.key});
  @override
  ConsumerState<AdminDashboardView> createState() => _AdminDashboardViewState();
}

class _AdminDashboardViewState extends ConsumerState<AdminDashboardView> with AdminScreen {
  String _start = isoDaysAgo(29), _end = isoDaysAgo(0);
  Map<String, dynamic> get _range => {'start': _start, 'end': _end};
  late final _overview = query(() => api.map('/superadmin/control/overview', _range));
  late final _calls = query(() => api.map('/superadmin/control/gyms-to-call', {'limit': 5}));
  late final _costs = query(() => api.map('/superadmin/control/costs/summary', _range));

  Future<void> _refresh() async {
    ref.invalidate(adminTasksProvider);
    await Future.wait([_overview.reload(), if (can('gyms.read')) _calls.reload(), if (can('analytics.read')) _costs.reload()]);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: p.background,
      child: SafeArea(
        bottom: false,
        child: LayoutBuilder(builder: (context, box) {
          final gutter = box.maxWidth >= 760 ? 28.0 : 16.0;
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(padding: EdgeInsets.fromLTRB(gutter, 16, gutter, 40), children: [
              PhotoBanner(
                photo: 'assets/images/banner_admin.webp',
                wideAlignment: const Alignment(0, 0.4),
                minHeight: 120,
                child: Row(children: [
                  Expanded(
                    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Semantics(
                          container: true,
                          header: true,
                          child: Text('Home', style: AppTypography.heading.copyWith(fontSize: 30, fontWeight: FontWeight.w700, color: Colors.white))),
                      const SizedBox(height: 2),
                      Text('What needs you today, then how Repsi is doing.',
                          style: AppTypography.bodySmall.copyWith(color: const Color(0xDEFFFFFF))),
                    ]),
                  ),
                  if (box.maxWidth < 600)
                    IconButton(
                        tooltip: 'Search', onPressed: () => showAdminSearch(context), icon: const Icon(LucideIcons.search, size: 20, color: Colors.white)),
                  IconButton(tooltip: 'Refresh', onPressed: _refresh, icon: const Icon(LucideIcons.refreshCw, size: 18, color: Colors.white)),
                ]),
              ),
              const SizedBox(height: 14),
              Wrap(spacing: 8, runSpacing: 8, children: [
                if (can('content.write'))
                  AdminButton('Write a blog post', icon: LucideIcons.newspaper, onPressed: () => context.go('/admin/blog/new')),
                if (can('comms.send')) AdminButton('Send a notification', icon: LucideIcons.bell, onPressed: () => context.go('/admin/notifications')),
                if (can('shop.write')) AdminButton('Add shop products', icon: LucideIcons.plus, onPressed: () => context.go('/admin/shop')),
              ]),
              const SizedBox(height: 18),
              AdminSplit(left: [_needsYou()], right: [if (can('gyms.read')) _gymsToCall()]),
              const SizedBox(height: 32),
              Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 16, runSpacing: 10, children: [
                Semantics(container: true, header: true, child: Text('How Repsi is doing', style: AppTypography.sectionHeading.copyWith(color: p.text))),
                AdminDateRange(
                    start: _start,
                    end: _end,
                    onChanged: (s, e) {
                      _start = s;
                      _end = e;
                      _overview.reload();
                      if (can('analytics.read')) _costs.reload();
                    }),
              ]),
              const SizedBox(height: 14),
              if (can('analytics.read')) Padding(padding: const EdgeInsets.only(bottom: 12), child: _costCards()),
              _numbers(),
            ]),
          );
        }),
      ),
    );
  }

  Widget _needsYou() {
    final p = context.palette;
    final tasks = ref.watch(adminTasksProvider);
    final waiting = asList(tasks.valueOrNull?['tasks']).where((t) => asNum(t['count']) > 0).toList()
      ..sort((a, b) {
        final high = (b['severity'] == 'high' ? 1 : 0) - (a['severity'] == 'high' ? 1 : 0);
        return high != 0 ? high : asNum(b['count']).compareTo(asNum(a['count']));
      });
    return AdminPanel(
      title: 'Needs you',
      trailing: waiting.isEmpty ? null : AdminBadge('${fmtNum(tasks.valueOrNull?['total'])} waiting', tone: statusTone('pending')),
      child: tasks.hasError && !tasks.hasValue
          ? AdminFailed(adminError(tasks.error!), onRetry: () => ref.invalidate(adminTasksProvider))
          : !tasks.hasValue
              ? const AdminSkeleton(rows: 4)
              : waiting.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Row(children: [
                        Icon(LucideIcons.circleCheck, size: 20, color: p.success),
                        const SizedBox(width: 10),
                        const Expanded(child: AdminText('Nothing is waiting for you.')),
                      ]),
                    )
                  : Column(children: [
                      for (final t in waiting)
                        InkWell(
                          onTap: () => context.go(adminPath('${t['href']}')),
                          borderRadius: BorderRadius.circular(AppSpacing.radiusDefault),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Row(children: [
                              Container(
                                constraints: const BoxConstraints(minWidth: 38),
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                    color: t['severity'] == 'high' ? p.errorSoft : p.primarySoft, borderRadius: BorderRadius.circular(AppSpacing.radiusBadge)),
                                child: Text('${t['count']}',
                                    style: AppTypography.bodySecondary
                                        .copyWith(fontWeight: FontWeight.w700, color: t['severity'] == 'high' ? p.error : p.primaryDark)),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                  child: AdminTwoLines('${t['label']}', asList(t['items']).map((i) => '${i['title']}').join(' · '))),
                              Icon(LucideIcons.chevronRight, size: 18, color: p.textMuted),
                            ]),
                          ),
                        ),
                    ]),
    );
  }

  Widget _gymsToCall() {
    final total = asNum(_calls.data?['total']).toInt();
    return AdminPanel(
      title: 'Gyms to call',
      trailing: total > 0 ? AdminLink('See all $total', onTap: () => context.go('/admin/gyms-to-call')) : null,
      child: AdminResult(
          _calls, rows: 4, (d) => asList(d['items']).isEmpty ? const AdminEmpty('Every gym looks fine') : GymsToCallList(asList(d['items']))),
    );
  }

  Widget _costCards() {
    if (_costs.error != null) return AdminFailed(_costs.error!, onRetry: _costs.reload);
    final c = _costs.data;
    final gemini = asJson(c?['gemini']), wallet = asJson(c?['wallet']), messages = asJson(c?['messages']), site = asJson(c?['site']);
    String? v(String Function() f) => c == null ? null : f();
    void open() => context.go('/admin/costs');
    return AdminStats([
      AdminStat('Gemini this month', v(() => fmtPaise(gemini['month_inr'])),
          hint: 'of your ${fmtPaise(gemini['month_budget_inr'])} limit', icon: LucideIcons.brainCircuit, onTap: open),
      AdminStat('Fast2SMS wallet', v(() => fmtPaise(wallet['balance_inr'])),
          hint: wallet['configured'] != true
              ? 'Not connected'
              : wallet['checked_at'] == null
                  ? 'Not checked yet'
                  : wallet['low'] == true
                      ? 'Low, top it up'
                      : 'Checked ${timeAgo(wallet['checked_at']).toLowerCase()}',
          icon: LucideIcons.wallet,
          warn: wallet['low'] == true,
          onTap: open),
      AdminStat('Messages sent', v(() => fmtNum(messages['sent'])), hint: '${fmtNum(messages['failed'])} failed', icon: LucideIcons.send, onTap: open),
      AdminStat('Visitors on repsi.app', v(() => fmtNum(site['visitors'])),
          hint: '${fmtNum(site['visits'])} pages opened', icon: LucideIcons.mousePointerClick, onTap: open),
    ]);
  }

  Widget _numbers() {
    if (_overview.error != null) return AdminFailed(_overview.error!, onRetry: _overview.reload);
    final d = _overview.data;
    final users = asJson(d?['users']), gyms = asJson(d?['gyms']), subs = asJson(d?['subscriptions']), money = asJson(d?['revenue']);
    final clicks = asJson(d?['affiliate']), shop = asJson(d?['shop']), support = asJson(d?['support']), charts = asJson(d?['charts']);
    AdminStat stat(String label, Object? value, String hint, {IconData? icon, bool inr = false, String? to}) => AdminStat(
        label, d == null ? null : (inr ? fmtMoney(value) : fmtNum(value)),
        hint: hint, icon: icon, onTap: to == null ? null : () => context.go('/admin/$to'));
    Widget chart(String title, String key, String name, Color? color) => AdminPanel(
        title: title, child: d == null ? const AdminSkeleton(rows: 4) : AdminTrend(asList(charts[key]), name: name, color: color));
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 150),
      opacity: _overview.loading && d != null ? 0.6 : 1,
      child: Column(children: [
        AdminStats([
          stat('Total users', users['total'], '${fmtNum(users['new_in_range'])} new in these dates', icon: LucideIcons.users, to: 'users'),
          stat('Active (30 days)', users['active_30d'], '${fmtNum(users['inactive_30d'])} inactive', icon: LucideIcons.userCheck),
          stat('Gyms', gyms['total'], '${fmtNum(gyms['active'])} active · ${fmtNum(gyms['suspended'])} suspended', icon: LucideIcons.building2, to: 'gyms'),
          stat('Gym owners', users['gym_owners'], '${fmtNum(users['individual'])} independent users', icon: LucideIcons.users),
          stat('Active subscriptions', subs['active'], '${fmtNum(subs['trialing'])} on trial · ${fmtNum(subs['expired'])} expired',
              icon: LucideIcons.wallet, to: 'subscriptions'),
          stat('Revenue in these dates', money['in_range'], '${fmtMoney(money['total'])} all time', icon: LucideIcons.circleDollarSign, inr: true, to: 'payments'),
          stat('Monthly recurring revenue', money['mrr'], '${fmtNum(subs['cancelled'])} cancelled', icon: LucideIcons.circleDollarSign, inr: true),
          stat('Open tickets', support['open'], '${fmtNum(support['total'])} in total', icon: LucideIcons.lifeBuoy, to: 'support'),
          stat('New today', users['new_today'], '${fmtNum(users['new_this_week'])} this week'),
          stat('New this month', users['new_this_month'], '${fmtNum(users['deleted'])} deleted accounts'),
          stat('Shop products live', shop['products_listed'], '${fmtNum(shop['products_total'])} in total', icon: LucideIcons.shoppingBag, to: 'shop'),
          stat('Affiliate clicks', clicks['clicks_in_range'], '${fmtNum(clicks['conversions'])} sales · ${fmtMoney(clicks['commission_total'])}',
              icon: LucideIcons.handshake, to: 'affiliates'),
        ]),
        const SizedBox(height: 16),
        AdminSplit(
          left: [chart('New registrations', 'registrations', 'New users', null), chart('New gyms', 'new_gyms', 'New gyms', context.palette.info)],
          right: [chart('Active users per day', 'active_users', 'Active users', context.palette.success)],
        ),
      ]),
    );
  }
}
