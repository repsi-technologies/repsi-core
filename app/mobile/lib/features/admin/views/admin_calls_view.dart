import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../shared/widgets/repsi_badge.dart';
import '../data/admin_client.dart';
import '../widgets/admin_kit.dart';

/// Gyms that look stuck or about to leave, most urgent first.
class AdminCallsView extends ConsumerStatefulWidget {
  const AdminCallsView({super.key});
  @override
  ConsumerState<AdminCallsView> createState() => _AdminCallsViewState();
}

class _AdminCallsViewState extends ConsumerState<AdminCallsView> with AdminScreen {
  static const _kinds = <(String, String, Set<String>?)>[
    ('all', 'All', null),
    ('plan', 'Plan ended', {'plan_ended'}),
    ('trial', 'Trial ending', {'trial_ending'}),
    ('quiet', 'Gone quiet', {'quiet'}),
    ('stuck', 'Not started', {'no_members', 'no_checkins'}),
  ];
  late final _gyms = query(() => api.map('/superadmin/control/gyms-to-call', {'limit': 500}));
  String _kind = 'all';

  List<Json> _of(Set<String>? keys) =>
      [for (final g in asList(_gyms.data?['items'])) if (keys == null || asList(g['reasons']).any((r) => keys.contains(r['key']))) g];

  @override
  Widget build(BuildContext context) => AdminPage(
        title: 'Gyms to call',
        description: 'Gyms that look stuck or about to leave, most urgent first. Worked out from their plan, members and check-ins.',
        onRefresh: _gyms.reload,
        children: [
          AdminTabs(
            tabs: [for (final (id, label, keys) in _kinds) (id, label, _gyms.data == null ? null : _of(keys).length)],
            value: _kind,
            onChanged: (v) => setState(() => _kind = v),
          ),
          AdminResult(_gyms, rows: 6, (d) {
            final rows = _of(_kinds.firstWhere((k) => k.$1 == _kind).$3);
            final shown = asList(d['items']).length;
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              AdminPanel(
                child: rows.isNotEmpty
                    ? GymsToCallList(rows)
                    : _kind == 'all'
                        ? const AdminEmpty('Every gym looks fine', detail: 'Gyms show here when a plan ends, a trial is about to end, or check-ins stop.')
                        : const AdminEmpty('No gyms here'),
              ),
              if (asNum(d['total']) > shown) AdminNote('Showing the $shown most urgent of ${d['total']}.'),
            ]);
          }),
        ],
      );
}

/// One gym per row: why to call, and the phone, WhatsApp and email buttons to do it.
class GymsToCallList extends StatelessWidget {
  const GymsToCallList(this.items, {super.key});
  final List<Json> items;

  static const _tones = {'plan_ended': RepsiBadgeVariant.error, 'trial_ending': RepsiBadgeVariant.warning, 'quiet': RepsiBadgeVariant.warning};

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget button(IconData icon, String label, String url) => SizedBox.square(
          dimension: 44,
          child: IconButton.outlined(
            tooltip: label,
            style: IconButton.styleFrom(
                side: BorderSide(color: p.border), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusDefault))),
            onPressed: () => adminOpen(url),
            icon: Icon(icon, size: 18, color: p.textSecondary),
          ),
        );
    return Column(children: [
      for (final (i, g) in items.indexed)
        Builder(builder: (context) {
          final digits = '${g['phone'] ?? ''}'.replaceAll(RegExp(r'\D'), '');
          final person = or(g['owner_name'], '${g['name']}');
          final members = asNum(g['members']);
          return Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(border: i == 0 ? null : Border(top: BorderSide(color: p.borderLight))),
            child: Row(children: [
              Expanded(
                child: InkWell(
                  onTap: () => context.go('/admin/gyms/${g['id']}'),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    AdminTwoLines('${g['name']}',
                        [g['owner_name'], g['city'], '$members member${members == 1 ? '' : 's'}'].where((v) => '${v ?? ''}'.isNotEmpty).join(' · ')),
                    const SizedBox(height: 6),
                    Wrap(spacing: 6, runSpacing: 6, children: [
                      for (final r in asList(g['reasons'])) AdminBadge('${r['text']}', tone: _tones[r['key']] ?? RepsiBadgeVariant.neutral),
                    ]),
                  ]),
                ),
              ),
              const SizedBox(width: 10),
              Wrap(spacing: 6, children: [
                if (digits.length >= 8) button(LucideIcons.phone, 'Call $person', 'tel:+$digits'),
                if (digits.length >= 11) button(LucideIcons.messageCircle, 'WhatsApp $person', 'https://wa.me/$digits'),
                if ('${g['email'] ?? ''}'.isNotEmpty) button(LucideIcons.mail, 'Email $person', 'mailto:${g['email']}'),
              ]),
            ]),
          );
        }),
    ]);
  }
}
