import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/api/api_error.dart';
import '../../../shared/widgets/repsi_avatar.dart';
import '../../../shared/widgets/repsi_data_table.dart';
import '../../../shared/widgets/repsi_error_state.dart';
import '../../../shared/widgets/repsi_badge.dart';
import '../../../core/web/classic_web.dart';
import '../data/admin_api.dart';
import 'admin_list_scaffold.dart';

/// Every account on the platform (`/superadmin/users`): a table on desktop, cards on phones.
class AdminUsersView extends StatelessWidget {
  const AdminUsersView({super.key});

  @override
  Widget build(BuildContext context) {
    return AdminListScaffold(
      title: 'Users',
      subtitle: 'Owners, staff, trainers, members and independent users.',
      searchHint: 'Search name, email or phone',
      builder: (context, q) => _UsersTable(query: q),
    );
  }
}

class _UsersTable extends ConsumerWidget {
  final String query;
  const _UsersTable({required this.query});

  static String _role(Map<String, dynamic> u) {
    if (u['is_superadmin'] == true) return 'Platform admin';
    final r = '${u['role'] ?? ''}'.replaceAll('_', ' ').toLowerCase();
    return r.isEmpty ? '—' : r[0].toUpperCase() + r.substring(1);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final users = ref.watch(adminUsersProvider(query));
    final date = DateFormat.yMMMd();
    Widget status(Map<String, dynamic> u) => RepsiBadge(
          label: u['is_active'] == false ? 'Inactive' : 'Active',
          variant: u['is_active'] == false ? RepsiBadgeVariant.neutral : RepsiBadgeVariant.success,
        );

    return users.when(
      loading: () => const RepsiDataTable<Map<String, dynamic>>(columns: [], rows: [], rowId: _id, loading: true),
      error: (e, _) => RepsiErrorState(
        title: 'Couldn\'t load users',
        message: e is ApiError ? e.message : 'Check your connection and try again.',
        onRetry: () => ref.invalidate(adminUsersProvider(query)),
      ),
      data: (rows) => RepsiDataTable<Map<String, dynamic>>(
        rows: rows,
        rowId: _id,
        // Details and actions (plan, lifetime free, suspend…) live in the web control center.
        onRowTap: (row) => ClassicWeb.openAdmin('/users/${row['id']}', context),
        empty: Text(query.isEmpty ? 'No users yet.' : 'No users match "$query".',
            style: AppTypography.body.copyWith(color: p.textMuted)),
        columns: [
          RepsiColumn(
            label: 'Name',
            flex: 3,
            cell: (c, u) => Row(children: [
              RepsiAvatar(name: '${u['full_name']}', size: 30),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('${u['full_name']}', overflow: TextOverflow.ellipsis, style: AppTypography.body.copyWith(fontWeight: FontWeight.w600, color: p.text)),
                    Text('${u['email']}', overflow: TextOverflow.ellipsis, style: AppTypography.caption.copyWith(color: p.textMuted)),
                  ],
                ),
              ),
            ]),
          ),
          RepsiColumn(label: 'Role', flex: 2, cell: (c, u) => Text(_role(u))),
          RepsiColumn(label: 'Gym', flex: 2, cell: (c, u) => Text('${u['workspace_name'] ?? '—'}')),
          RepsiColumn(label: 'Phone', flex: 2, cell: (c, u) => Text('${u['phone'] ?? '—'}')),
          RepsiColumn(label: 'Status', cell: (c, u) => Align(alignment: Alignment.centerLeft, child: status(u))),
          RepsiColumn(
            label: 'Joined',
            flex: 2,
            cell: (c, u) => Text(DateTime.tryParse('${u['created_at']}') == null ? '—' : date.format(DateTime.parse('${u['created_at']}'))),
          ),
        ],
        mobileRowBuilder: (c, u) => Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.border))),
          child: Row(
            children: [
              RepsiAvatar(name: '${u['full_name']}', size: 36),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${u['full_name']}', style: AppTypography.body.copyWith(fontWeight: FontWeight.w600, color: p.text)),
                    Text(
                      [_role(u), u['workspace_name']].where((e) => e != null).join(' · '),
                      style: AppTypography.caption.copyWith(color: p.textSecondary),
                    ),
                  ],
                ),
              ),
              status(u),
            ],
          ),
        ),
      ),
    );
  }

  static String _id(Map<String, dynamic> u) => '${u['id']}';
}
