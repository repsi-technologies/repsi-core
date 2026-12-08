import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/api/api_error.dart';
import '../../../shared/widgets/repsi_data_table.dart';
import '../../../shared/widgets/repsi_error_state.dart';
import '../../../shared/widgets/repsi_badge.dart';
import '../../../core/web/classic_web.dart';
import '../data/admin_api.dart';
import 'admin_list_scaffold.dart';

/// Every gym on the platform (`/superadmin/workspaces`): a table on desktop, cards on phones.
class AdminGymsView extends StatelessWidget {
  const AdminGymsView({super.key});

  @override
  Widget build(BuildContext context) {
    return AdminListScaffold(
      title: 'Gyms',
      subtitle: 'Every gym on REPSI, with plan, members and owner.',
      searchHint: 'Search gyms, cities or owners',
      builder: (context, q) => _GymsTable(query: q),
    );
  }
}

class _GymsTable extends ConsumerWidget {
  final String query;
  const _GymsTable({required this.query});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final gyms = ref.watch(adminGymsProvider(query));
    final money = NumberFormat.compactCurrency(locale: 'en_IN', symbol: '₹');
    final date = DateFormat.yMMMd();

    String status(Map<String, dynamic> g) =>
        g['is_active'] == false ? 'Suspended' : (g['onboarding_completed'] == false ? 'Setting up' : 'Active');
    Widget badge(Map<String, dynamic> g) => RepsiBadge(
          label: status(g),
          variant: g['is_active'] == false
              ? RepsiBadgeVariant.error
              : (g['onboarding_completed'] == false ? RepsiBadgeVariant.warning : RepsiBadgeVariant.success),
        );

    return gyms.when(
      loading: () => const RepsiDataTable<Map<String, dynamic>>(columns: [], rows: [], rowId: _id, loading: true),
      error: (e, _) => RepsiErrorState(
        title: 'Couldn\'t load gyms',
        message: e is ApiError ? e.message : 'Check your connection and try again.',
        onRetry: () => ref.invalidate(adminGymsProvider(query)),
      ),
      data: (rows) => RepsiDataTable<Map<String, dynamic>>(
        rows: rows,
        rowId: _id,
        // Details and actions (plan, lifetime free, suspend…) live in the web control center.
        onRowTap: (row) => ClassicWeb.openAdmin('/gyms/${row['id']}', context),
        empty: Text(query.isEmpty ? 'No gyms yet.' : 'No gyms match "$query".',
            style: AppTypography.body.copyWith(color: p.textMuted)),
        columns: [
          RepsiColumn(
            label: 'Gym',
            flex: 3,
            cell: (c, g) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('${g['name']}', style: AppTypography.body.copyWith(fontWeight: FontWeight.w600, color: p.text)),
                Text('${g['slug']}', style: AppTypography.caption.copyWith(color: p.textMuted)),
              ],
            ),
          ),
          RepsiColumn(label: 'City', flex: 2, cell: (c, g) => Text('${g['city'] ?? '—'}')),
          RepsiColumn(label: 'Owner', flex: 2, cell: (c, g) => Text('${g['owner_name'] ?? '—'}')),
          RepsiColumn(label: 'Plan', flex: 2, cell: (c, g) => Text('${g['plan'] ?? '—'}')),
          RepsiColumn(label: 'Members', numeric: true, fixedWidth: 96, cell: (c, g) => Text('${g['members_count'] ?? 0}')),
          RepsiColumn(label: 'MRR', numeric: true, fixedWidth: 110, cell: (c, g) => Text(money.format((g['mrr'] as num?) ?? 0))),
          RepsiColumn(label: 'Status', flex: 2, cell: (c, g) => Align(alignment: Alignment.centerLeft, child: badge(g))),
          RepsiColumn(
            label: 'Joined',
            flex: 2,
            cell: (c, g) => Text(DateTime.tryParse('${g['created_at']}') == null ? '—' : date.format(DateTime.parse('${g['created_at']}'))),
          ),
        ],
        mobileRowBuilder: (c, g) => Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.border))),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${g['name']}', style: AppTypography.body.copyWith(fontWeight: FontWeight.w600, color: p.text)),
                    const SizedBox(height: 2),
                    Text(
                      [g['city'], '${g['members_count'] ?? 0} members', g['plan']].where((e) => e != null).join(' · '),
                      style: AppTypography.caption.copyWith(color: p.textSecondary),
                    ),
                  ],
                ),
              ),
              badge(g),
            ],
          ),
        ),
      ),
    );
  }

  static String _id(Map<String, dynamic> g) => '${g['id']}';
}
