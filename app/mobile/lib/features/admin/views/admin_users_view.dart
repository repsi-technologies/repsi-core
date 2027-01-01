import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../shared/widgets/repsi_badge.dart';
import '../data/admin_client.dart';
import '../widgets/admin_kit.dart';

/// Every account on the platform.
class AdminUsersView extends ConsumerStatefulWidget {
  const AdminUsersView({super.key, this.search = ''});
  final String search;
  @override
  ConsumerState<AdminUsersView> createState() => _AdminUsersViewState();
}

class _AdminUsersViewState extends ConsumerState<AdminUsersView> with AdminScreen {
  static const _limit = 25;
  String _tab = 'directory';
  late String _q = widget.search;
  final _filters = {'role': '', 'status': '', 'mode': '', 'activity': '', 'sort': 'newest'};
  int _offset = 0;
  Set<String> _selected = {};
  String _segment = '';

  late final _users = query(() => api.page('/superadmin/accounts', {'q': _q, ..._filters, 'limit': _limit, 'offset': _offset}));
  late final _segments = query(() => api.list('/superadmin/accounts/segments'));
  late final _inSegment = query(() async => _segment.isEmpty
      ? const <Json>[]
      : asList((await api.map('/superadmin/accounts/segments', {'kind': _segment, 'limit': 100}))['items']));

  void _filter(VoidCallback change) {
    change();
    _offset = 0;
    _users.reload();
  }

  Widget _select(String key, String label, Map<String, String> options) =>
      AdminSelect(label: label, value: _filters[key]!, options: options, onChanged: (v) => _filter(() => _filters[key] = v));

  void _export(String format) =>
      export('/superadmin/accounts/export', {'q': _q, ..._filters, 'ids': _selected.join(','), 'format': format}, 'repsi-users.$format');

  Future<void> _create() async {
    String? temporary;
    final ok = await ask(
      'Add user',
      fields: const [
        AdminField('full_name', 'Full name', required: true),
        AdminField('email', 'Email', type: AdminInput.email, required: true),
        AdminField('account_type', 'Account type',
            type: AdminInput.select, options: {'independent': 'Independent (personal fitness)', 'unassigned': 'No workspace yet'}),
        AdminField('password', 'Password', type: AdminInput.password, hint: 'Leave empty to make a temporary password.'),
      ],
      submit: 'Create user',
      done: 'User created',
      onSubmit: (v) async {
        final password = '${v['password']}';
        final made = asJson(await api.post('/superadmin/accounts', {...v, 'password': password.isEmpty ? null : password}));
        temporary = made['temporary_password'] as String?;
        return null;
      },
    );
    if (!ok || temporary == null || !mounted) return;
    await showAdminModal<void>(
      context,
      (context) => AdminModalFrame(
        title: 'Temporary password',
        footer: [
          AdminButton('Copy', icon: LucideIcons.copy, onPressed: () => Clipboard.setData(ClipboardData(text: temporary!))),
          AdminButton('Done', primary: true, onPressed: () => Navigator.pop(context)),
        ],
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const AdminText('Share this with the user in a safe way. It is shown once and is not stored.'),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: context.palette.surfaceSecondary, borderRadius: BorderRadius.circular(AppSpacing.radiusDefault)),
            child: SelectableText(temporary!, style: const TextStyle(fontSize: 18, fontFamily: 'monospace')),
          ),
        ]),
      ),
    );
  }

  Future<void> _bulk(bool suspend) async {
    Json result = {};
    final ids = _selected.toList();
    final ok = await ask(
      suspend ? 'Suspend ${ids.length} users?' : 'Reactivate ${ids.length} users?',
      text: 'Each account is changed on its own. Anything that can\'t be changed is reported afterwards.',
      fields: [AdminField.reason(required: suspend)],
      submit: suspend ? 'Suspend users' : 'Reactivate users',
      danger: suspend,
      onSubmit: (v) async {
        final reason = '${v['reason']}';
        result = asJson(await api.post('/superadmin/accounts/bulk',
            {'ids': ids, 'action': suspend ? 'suspend' : 'reactivate', 'reason': reason.isEmpty ? null : reason}));
        return null;
      },
    );
    if (!ok || !mounted) return;
    final failed = asList(result['failed']);
    failed.isEmpty
        ? toast('${result['done']} users updated')
        : toast('${result['done']} done, ${failed.length} failed: ${failed.first['error']}', error: true);
    setState(() => _selected = {});
  }

  List<AdminColumn> get _columns => [
        AdminColumn('User', (u) => AdminTwoLines(or(u['full_name'], 'No name'), '${u['email'] ?? u['phone'] ?? ''}'), flex: 3, kind: AdminCell.title),
        AdminColumn('Role', (u) => AdminBadge(words(u['role']), tone: RepsiBadgeVariant.info)),
        AdminColumn('Uses Repsi as', (u) => '${words(u['mode'])}${u['gym_name'] == null ? '' : ' · ${u['gym_name']}'}', from: 820),
        AdminColumn('Plan', (u) => u['subscription_status'] == null ? null : AdminBadge.status(u['subscription_status']), from: 1000),
        AdminColumn('Workouts', (u) => fmtNum(u['total_workouts']), width: 90, numeric: true, from: 1100),
        AdminColumn('Last active', (u) => timeAgo(u['last_active'])),
        AdminColumn('Joined', (u) => fmtDate(u['created_at']), from: 900),
        AdminColumn('Status', (u) => AdminBadge.status(u['status']), width: 110, kind: AdminCell.status),
      ];

  @override
  Widget build(BuildContext context) => AdminPage(
        title: 'Users',
        description: 'Every account on the platform. Open someone to see their profile, what happened and what you can do.',
        onRefresh: _users.reload,
        actions: [
          if (can('analytics.export')) ...[
            AdminTaskButton('CSV', icon: LucideIcons.download, onPressed: () async => _export('csv')),
            AdminTaskButton('Excel', icon: LucideIcons.download, onPressed: () async => _export('xlsx')),
          ],
          if (can('users.write')) AdminButton('Add user', icon: LucideIcons.plus, primary: true, onPressed: _create),
        ],
        children: [
          AdminTabs(
              tabs: const [('directory', 'Everyone', null), ('segments', 'Groups to watch', null)],
              value: _tab,
              onChanged: (v) => setState(() => _tab = v)),
          if (_tab == 'directory') ..._directory() else _groups(),
        ],
      );

  List<Widget> _directory() => [
        AdminFilters([
          AdminSearchBox(hint: 'Name, email, phone or ID', initial: _q, onChanged: (v) => _filter(() => _q = v)),
          _select('role', 'Role', {
            '': 'All roles',
            for (final r in const ['OWNER', 'ADMIN', 'MANAGER', 'TRAINER', 'STAFF', 'USER', 'INDIVIDUAL', 'SUPER_ADMIN']) r: words(r),
          }),
          _select('status', 'Status', const {'': 'Any status', 'active': 'Active', 'suspended': 'Suspended', 'blocked': 'Blocked', 'deleted': 'Deleted'}),
          _select('mode', 'Uses Repsi as', const {'': 'Gym or individual', 'gym': 'Gym', 'individual': 'Individual'}),
          _select('activity', 'Activity', const {
            '': 'Any',
            'active_7': 'Active last 7 days',
            'active_30': 'Active last 30 days',
            'inactive_7': 'Inactive 7+ days',
            'inactive_30': 'Inactive 30+ days',
            'inactive_90': 'Inactive 90+ days',
            'never_active': 'Never active',
          }),
          _select('sort', 'Sort', const {'newest': 'Newest', 'oldest': 'Oldest', 'name': 'Name', 'last_active': 'Last active'}),
        ]),
        if (_selected.isNotEmpty && can('users.write'))
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              AdminText('${_selected.length} selected', bold: true),
              AdminButton('Suspend', onPressed: () => _bulk(true)),
              AdminButton('Reactivate', onPressed: () => _bulk(false)),
              AdminLink('Clear', onTap: () => setState(() => _selected = {})),
            ]),
          ),
        AdminTable.paged(
          _users,
          limit: _limit,
          offset: _offset,
          onOffset: (o) {
            _offset = o;
            _users.reload();
          },
          empty: 'No users match',
          onTap: (u) => context.go('/admin/users/${u['id']}'),
          selected: _selected,
          onSelect: can('users.write') ? (s) => setState(() => _selected = s) : null,
          columns: _columns,
        ),
      ];

  Widget _groups() => AdminSplit(
        leftFlex: 2,
        rightFlex: 5,
        left: [
          AdminPanel(
            title: 'Groups',
            child: AdminResult(
              _segments,
              (rows) => Column(children: [
                for (final s in rows)
                  ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusDefault)),
                    selected: _segment == s['kind'],
                    selectedTileColor: context.palette.primarySoft,
                    title: AdminText('${s['label']}'),
                    trailing: AdminBadge(fmtNum(s['count'])),
                    onTap: () {
                      _segment = '${s['kind']}';
                      _inSegment.data = null;
                      _inSegment.reload();
                    },
                  ),
              ]),
            ),
          ),
        ],
        right: [
          if (_segment.isEmpty)
            const AdminPanel(child: AdminEmpty('Choose a group to see who is in it', icon: LucideIcons.users))
          else
            AdminTable.of(
              _inSegment,
              empty: 'Nobody in this group',
              onTap: (u) => context.go('/admin/users/${u['id']}'),
              columns: [
                for (final c in _columns)
                  if (const {'User', 'Role', 'Last active'}.contains(c.label)) c,
              ],
            ),
        ],
      );
}
