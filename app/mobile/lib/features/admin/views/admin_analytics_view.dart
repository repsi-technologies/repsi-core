import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/repsi_palette.dart';
import '../data/admin_client.dart';
import '../widgets/admin_kit.dart';

/// How the platform grows: people, gyms, trials and money.
class AdminAnalyticsView extends ConsumerStatefulWidget {
  const AdminAnalyticsView({super.key});
  @override
  ConsumerState<AdminAnalyticsView> createState() => _AdminAnalyticsViewState();
}

class _AdminAnalyticsViewState extends ConsumerState<AdminAnalyticsView> with AdminScreen {
  static const _path = '/superadmin/control/analytics';
  String _start = isoDaysAgo(29), _end = isoDaysAgo(0);
  late final _numbers = query(() => api.map(_path, {'start': _start, 'end': _end}));

  Future<void> _export(String format) => export('$_path/export', {'start': _start, 'end': _end, 'format': format}, 'repsi-analytics.$format');

  @override
  Widget build(BuildContext context) => AdminPage(
        title: 'Analytics',
        description: 'Activity, growth and money, worked out from sign-ins, workouts and payments.',
        onRefresh: _numbers.reload,
        actions: [
          AdminDateRange(
              start: _start,
              end: _end,
              onChanged: (s, e) => setState(() {
                    _start = s;
                    _end = e;
                    _numbers.reload();
                  })),
          if (can('analytics.export')) ...[
            AdminTaskButton('CSV', icon: LucideIcons.download, onPressed: () => _export('csv')),
            AdminTaskButton('Excel', icon: LucideIcons.download, onPressed: () => _export('xlsx')),
          ],
        ],
        children: [AdminResult(_numbers, rows: 10, _body)],
      );

  Widget _body(Json d) {
    final active = asJson(d['active_users']), used = asJson(d['engagement']), trials = asJson(d['subscription_conversion']), churn = asJson(d['churn']);
    final signups = asJson(d['registrations']), gyms = asJson(d['gym_growth']), shop = asJson(d['affiliate']), quiet = asJson(d['inactive']);
    String n(Object? v) => fmtNum(asNum(v));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      AdminStats([
        AdminStat('Active today, this week, this month', '${n(active['dau'])} / ${n(active['wau'])} / ${n(active['mau'])}',
            hint: '${asNum(active['stickiness_pct'])}% of the month came today'),
        AdminStat('People who used Repsi', '${asNum(used['engagement_rate_pct'])}%', hint: '${n(used['active_in_range'])} of ${n(used['total_users'])}'),
        AdminStat('Trials that became paid', '${asNum(trials['conversion_pct'])}%', hint: '${n(trials['converted'])} of ${n(trials['trials_started'])}'),
        AdminStat('Gyms that left', '${asNum(churn['churn_rate_pct'])}%', hint: '${n(churn['ended_in_range'])} ended · ${n(churn['paid_now'])} paying'),
      ]),
      const SizedBox(height: 16),
      AdminSplit(left: [
        AdminPanel(title: 'Active users per day', child: AdminTrend(asList(active['series']), name: 'Active')),
        AdminPanel(title: 'Workouts logged (${n(used['workouts_in_range'])})', child: AdminTrend(asList(used['workouts_series']), name: 'Workouts')),
        AdminPanel(title: 'Money by month', child: AdminBars(asList(d['revenue_trend']), x: 'month', y: 'collected', format: fmtMoney)),
      ], right: [
        AdminPanel(title: 'New accounts (${n(signups['total'])})', child: AdminTrend(asList(signups['series']), name: 'New accounts')),
        AdminPanel(title: 'New gyms (${n(gyms['new_in_range'])}, ${n(gyms['total'])} in all)', child: AdminTrend(asList(gyms['series']), name: 'New gyms')),
        AdminPanel(title: 'Most used tools', child: AdminBars(asList(d['features']), x: 'feature', y: 'events')),
      ]),
      const SizedBox(height: 16),
      AdminSplit(left: [
        AdminPanel(title: 'Who comes back, by sign-up week', child: _retention(asList(d['retention']))),
      ], right: [
        AdminPanel(
          title: 'Partner shops',
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            AdminText('${n(shop['clicks'])} clicks · ${n(shop['conversions'])} orders · ${fmtMoney(asNum(shop['commission_total']))} commission', bold: true),
            const SizedBox(height: 8),
            if (asList(shop['series']).isNotEmpty) ...[AdminTrend(asList(shop['series']), name: 'Clicks'), const SizedBox(height: 8)],
            asList(shop['top_products']).isEmpty
                ? const AdminText('No clicks in these dates.', muted: true)
                : AdminRows([for (final t in asList(shop['top_products'])) ('${t['title']} · ${words(t['merchant'])}', n(t['clicks']))]),
          ]),
        ),
        AdminPanel(
          title: 'People who stopped coming',
          child: AdminRows([
            ('7 days or more', n(quiet['inactive_7'])),
            ('30 days or more', n(quiet['inactive_30'])),
            ('90 days or more', n(quiet['inactive_90'])),
          ]),
        ),
      ]),
      if (asList(d['revenue_trend']).any((r) => asNum(r['failed_payments']) > 0))
        AdminNote(
            'Failed payments: ${[for (final r in asList(d['revenue_trend'])) if (asNum(r['failed_payments']) > 0) '${r['month']}: ${n(r['failed_payments'])}'].join(', ')}',
            top: 16),
    ]);
  }

  /// Small table that fits a phone: week, people, and the share back after 1, 7 and 30 days.
  Widget _retention(List<Json> rows) {
    if (rows.isEmpty) return const AdminText('Nobody signed up in these dates.', muted: true);
    TableRow row(List<String> cells, {bool head = false}) => TableRow(
          decoration: head ? null : BoxDecoration(border: Border(top: BorderSide(color: context.palette.borderLight))),
          children: [
            for (final (i, c) in cells.indexed)
              Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Align(alignment: i == 0 ? Alignment.centerLeft : Alignment.centerRight, child: AdminText(c, small: head, muted: head, lines: 1))),
          ],
        );
    return Table(columnWidths: const {0: FlexColumnWidth(2)}, children: [
      row(const ['Week', 'People', 'Day 1', 'Day 7', 'Day 30'], head: true),
      for (final c in rows) row(['${c['cohort']}', fmtNum(asNum(c['users'])), '${c['d1']}%', '${c['d7']}%', '${c['d30']}%']),
    ]);
  }
}
