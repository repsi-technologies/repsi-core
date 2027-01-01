import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../shared/widgets/repsi_badge.dart';
import '../data/admin_client.dart';
import '../widgets/admin_kit.dart';

/// Whether everything works right now.
class AdminHealthView extends ConsumerStatefulWidget {
  const AdminHealthView({super.key});
  @override
  ConsumerState<AdminHealthView> createState() => _AdminHealthViewState();
}

class _AdminHealthViewState extends ConsumerState<AdminHealthView> with AdminScreen {
  late final _payments = query(() => api.map('/superadmin/system/payments'));
  late final _live = query(() => api.map('/superadmin/system/health'));
  late final _parts = query(() => api.map('/superadmin/system-health'));

  Future<void> _all() => Future.wait([_payments.reload(), _live.reload(), _parts.reload()]);

  /// Opens a one-rupee payment page to see if the gateway lets gyms pay.
  Future<void> _tryPaying() async {
    Json? out;
    await attempt(() async => out = asJson(await api.post('/superadmin/system/payments/check')), null, false);
    if (out != null && mounted) setState(() => _payments.data = out);
  }

  static String _length(num s) => s < 3600
      ? '${s ~/ 60} min'
      : s < 86400
          ? '${(s / 3600).toStringAsFixed(1)} hours'
          : '${(s / 86400).toStringAsFixed(1)} days';

  @override
  Widget build(BuildContext context) => AdminPage(
        title: 'System health',
        description: 'Live checks of the server, database, jobs, email and payments.',
        onRefresh: _all,
        titleExtra: _live.data == null ? null : AdminText('Checked ${fmtDateTime(_live.data!['checked_at'])}', small: true, muted: true),
        actions: [AdminTaskButton('Check again', icon: LucideIcons.refreshCw, onPressed: _all)],
        children: [
          AdminResult(_live, rows: 3, _numbers),
          const SizedBox(height: 16),
          AdminResult(_payments, rows: 2, _paying),
          const SizedBox(height: 16),
          AdminResult(
            _parts,
            (d) => AdminPanel(
              title: 'Parts of the system',
              trailing: AdminBadge.status(d['overall_status']),
              child: AdminGrid(columns: (w) => w >= 900 ? 3 : w >= 560 ? 2 : 1, gap: 16, children: [
                for (final m in asList(d['metrics']))
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [Expanded(child: AdminText('${m['component']}', bold: true)), AdminBadge.status(m['status'])]),
                    const SizedBox(height: 4),
                    AdminText('${m['details']}${m['latency_ms'] == null ? '' : ' (${m['latency_ms']} ms)'}', small: true, muted: true),
                  ]),
              ]),
            ),
          ),
          const AdminNote('This page can only answer while the server runs. To hear about a full stop, use an outside monitor on /health.'),
        ],
      );

  Widget _numbers(Json h) {
    final server = asJson(h['api']), db = asJson(h['database']), email = asJson(h['email']), host = asJson(h['host']);
    final free = asNum(host['disk_free_gb']), disk = asNum(host['disk_total_gb']);
    return Column(children: [
      AdminStats([
        AdminStat('Running for', _length(asNum(server['uptime_seconds'])), hint: '${fmtNum(asNum(server['requests_since_start']))} requests'),
        AdminStat('Errors', '${asNum(server['error_rate_pct'])}%',
            hint: '${server['avg_latency_ms'] ?? none} ms on average · ${fmtNum(asNum(server['slow_requests']))} slow', warn: asNum(server['error_rate_pct']) >= 5),
        AdminStat('Database', words(db['status']),
            hint: db['latency_ms'] == null ? or(db['error'], '') : '${db['latency_ms']} ms', warn: statusTone(db['status']) == RepsiBadgeVariant.error),
        AdminStat('Email delivered', email['delivery_rate_pct'] == null ? none : '${email['delivery_rate_pct']}%',
            hint: email['configured'] == true ? 'Last 24 hours' : 'Email is not set up', warn: email['configured'] != true),
      ]),
      const SizedBox(height: 16),
      AdminSplit(left: [
        AdminPanel(
          title: 'Background jobs (24 hours)',
          child: asList(h['jobs']).isEmpty
              ? const AdminText('No job ran in the last 24 hours.', muted: true)
              : AdminRows([
                  for (final j in asList(h['jobs']))
                    (
                      '${j['name']}\n${timeAgo(j['last_run'])}',
                      asNum(j['failed_24h']) > 0
                          ? AdminBadge('${fmtNum(j['failed_24h'])} of ${fmtNum(j['runs_24h'])} failed', tone: RepsiBadgeVariant.error)
                          : '${fmtNum(asNum(j['runs_24h']))} runs'
                    ),
                ]),
        ),
      ], right: [
        AdminPanel(
          title: 'Server',
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            AdminRows([
              ('Free disk space', '$free of $disk GB'),
              ('Load', (host['load_average'] as List?)?.join(' / ') ?? none),
              ('Processors', '${host['cpus'] ?? none}'),
              ('Python', '${host['python']}'),
              ('Push messages', asJson(h['push'])['configured'] == true ? 'Set up' : 'Not set up'),
              for (final e in asJson(email['last_24h']).entries) ('Emails: ${words(e.key).toLowerCase()}', fmtNum(asNum(e.value))),
            ]),
            if (or(server['note'], '').isNotEmpty) AdminNote('${server['note']}'),
          ]),
        ),
      ]),
    ]);
  }

  Widget _paying(Json p) {
    final works = p['working'] as bool?;
    final (label, tone) = p['configured'] != true
        ? ('No keys', RepsiBadgeVariant.error)
        : switch (works) {
            true => ('Working', RepsiBadgeVariant.success),
            null => ('Not tried yet', RepsiBadgeVariant.neutral),
            false => ('Not working', RepsiBadgeVariant.error),
          };
    return AdminPanel(
      title: 'Online payments (Cashfree)',
      trailing: AdminTaskButton('Check now', onPressed: _tryPaying),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          AdminBadge(label, tone: tone),
          if (p['last_tried_at'] != null) AdminText('Last tried ${fmtDateTime(p['last_tried_at'])}', small: true, muted: true),
        ]),
        if ('${p['reason']}'.contains('transactions are not enabled'))
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: AdminText('Cashfree has payments switched off for this account. Finish what is pending there, such as the video KYC, or raise a ticket in the '
                'Cashfree dashboard. Payments start here by themselves once it is on.'),
          ),
        if (or(p['reason'], '').isNotEmpty) AdminNote('${p['reason']}', top: 8),
        if (works == true && p['message'] != null) AdminNote('${p['message']}', top: 8),
        const AdminNote('The check opens a one-rupee payment page and leaves it unpaid. Nobody is charged.', top: 8),
      ]),
    );
  }
}
