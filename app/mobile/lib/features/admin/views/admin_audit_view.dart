import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../shared/widgets/repsi_badge.dart';
import '../data/admin_client.dart';
import '../widgets/admin_kit.dart';

/// Everything admins did, and sign-ins that look wrong.
class AdminAuditView extends ConsumerStatefulWidget {
  const AdminAuditView({super.key});
  @override
  ConsumerState<AdminAuditView> createState() => _AdminAuditViewState();
}

class _AdminAuditViewState extends ConsumerState<AdminAuditView> with AdminScreen {
  static const _root = '/superadmin/audit';
  static const _limit = 50;
  String _tab = 'events';
  final _filters = {'q': '', 'action': '', 'outcome': '', 'resource_type': '', 'start': '', 'end': ''};
  int _offset = 0;
  late final _events = query(() => api.page('$_root/events', {..._filters, 'limit': _limit, 'offset': _offset}));
  late final _actions = query(() async => [for (final a in await api.get('$_root/actions') as List? ?? const []) '$a']);
  late final _alerts = query(() => api.map('$_root/security/alerts', {'hours': 72}));

  void _filter(Map<String, String> change) => setState(() {
        _filters.addAll(change);
        _offset = 0;
        _events.reload();
      });

  Widget _day(String key, String label) => InputChip(
        avatar: const Icon(LucideIcons.calendarDays, size: 16),
        label: Text(_filters[key]!.isEmpty ? label : '$label ${fmtDate(_filters[key])}'),
        onDeleted: _filters[key]!.isEmpty ? null : () => _filter({key: ''}),
        onPressed: () async {
          final d = await pickAdminDate(context, DateTime.tryParse(_filters[key]!));
          if (d != null && mounted) _filter({key: isoDay(d)});
        },
      );

  @override
  Widget build(BuildContext context) => AdminPage(
        title: 'Audit log',
        description: 'Every admin action: who, what, when and from where. Nobody can change these entries.',
        onRefresh: () => Future.wait([_events.reload(), _alerts.reload()]),
        actions: [
          if (can('analytics.export'))
            AdminTaskButton('Export CSV', icon: LucideIcons.download, onPressed: () => export('$_root/events/export', _filters, 'repsi-audit-log.csv')),
        ],
        children: [
          AdminTabs(
            tabs: [('events', 'Activity', null), ('alerts', 'Security alerts', asNum(_alerts.data?['count']).toInt())],
            value: _tab,
            onChanged: (v) => setState(() => _tab = v),
          ),
          if (_tab == 'events') ..._activity() else AdminResult(_alerts, _warnings),
        ],
      );

  List<Widget> _activity() => [
        AdminFilters([
          AdminSearchBox(hint: 'Action, target or note', onChanged: (v) => _filter({'q': v})),
          AdminSelect(
              label: 'Action',
              width: 220,
              value: _filters['action']!,
              options: {'': 'All actions', for (final a in _actions.data ?? const <String>[]) a: words(a)},
              onChanged: (v) => _filter({'action': v})),
          AdminSelect(
              label: 'Result',
              width: 130,
              value: _filters['outcome']!,
              options: const {'': 'Any', 'success': 'Worked', 'failure': 'Failed', 'denied': 'Not allowed'},
              onChanged: (v) => _filter({'outcome': v})),
          AdminSelect(
              label: 'About',
              width: 150,
              value: _filters['resource_type']!,
              options: {
                '': 'Anything',
                for (final t in const ['user', 'gym', 'admin', 'campaign', 'feature', 'setting', 'subscription', 'coupon', 'shop_offer', 'blog_post', 'audit']) t: words(t),
              },
              onChanged: (v) => _filter({'resource_type': v})),
          _day('start', 'From'),
          _day('end', 'To'),
        ]),
        AdminTable.paged(
          _events,
          limit: _limit,
          offset: _offset,
          onOffset: (o) {
            _offset = o;
            _events.reload();
          },
          empty: 'No matching activity',
          onTap: _open,
          columns: [
            AdminColumn('Action', (e) => AdminText(words(e['action']), bold: true, lines: 2), flex: 3, kind: AdminCell.title),
            AdminColumn('Admin', (e) => or(e['actor_name'], or(e['actor_email'], 'System'))),
            AdminColumn('About', (e) => e['resource_type'] == null ? null : '${words(e['resource_type'])} ${'${e['resource_id'] ?? ''}'.split('-').first}', from: 800),
            AdminColumn('IP address', (e) => e['ip_address'], from: 1000),
            AdminColumn('When', (e) => fmtDateTime(e['created_at'])),
            AdminColumn('Result', (e) => AdminBadge.status(e['outcome'] == 'failure' ? 'failed' : e['outcome']), width: 110, kind: AdminCell.status),
          ],
        ),
      ];

  void _open(Json e) {
    Widget block(String title, Object? v) => Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            AdminText(title, bold: true, small: true),
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: context.palette.surfaceSecondary, borderRadius: BorderRadius.circular(AppSpacing.radiusDefault)),
              child: SelectableText(const JsonEncoder.withIndent('  ').convert(v), style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
            ),
          ]),
        );
    showAdminModal<void>(
      context,
      maxWidth: 560,
      (_) => AdminModalFrame(
        title: words(e['action']),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AdminRows([
            ('Admin', '${or(e['actor_name'], 'System')}${e['actor_email'] == null ? '' : '\n${e['actor_email']}'}'),
            ('When', fmtDateTime(e['created_at'])),
            ('IP address', or(e['ip_address'])),
            if (e['resource_type'] != null) ('About', '${words(e['resource_type'])}\n${e['resource_id'] ?? ''}'),
            if (or(e['note'], '').isNotEmpty) ('Note', '${e['note']}'),
          ]),
          if (e['before'] != null) block('Before', e['before']),
          if (e['after'] != null) block('After', e['after']),
        ]),
      ),
    );
  }

  Widget _warnings(Json d) {
    final rows = asList(d['alerts']);
    if (rows.isEmpty) {
      return const AdminPanel(
        child: AdminEmpty('Nothing suspicious in the last 3 days',
            detail: 'Many failed sign-ins, new devices, repeated refused access and fast deletions appear here.', icon: LucideIcons.shieldCheck),
      );
    }
    return Column(children: [
      for (final a in rows)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: AdminPanel(
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              AdminBadge(words(a['severity']), tone: a['severity'] == 'high' ? RepsiBadgeVariant.error : RepsiBadgeVariant.warning),
              const SizedBox(width: 12),
              Expanded(
                child: AdminTwoLines('${a['message']}',
                    '${fmtDateTime(a['at'])}${(a['ips'] as List? ?? const []).isEmpty ? '' : ' · from ${(a['ips'] as List).join(', ')}'}'),
              ),
            ]),
          ),
        ),
    ]);
  }
}
