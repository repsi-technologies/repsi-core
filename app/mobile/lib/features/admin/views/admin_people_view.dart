import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/web/classic_web.dart';
import '../data/admin_client.dart';
import '../widgets/admin_kit.dart';

/// Members, or trainers, of every gym in one list.
class AdminPeopleView extends ConsumerStatefulWidget {
  const AdminPeopleView({super.key, required this.trainers, this.search = ''});
  final bool trainers;
  final String search;
  @override
  ConsumerState<AdminPeopleView> createState() => _AdminPeopleViewState();
}

class _AdminPeopleViewState extends ConsumerState<AdminPeopleView> with AdminScreen {
  static const _limit = 50;
  late String _q = widget.search;
  String _status = 'all';
  int _offset = 0;
  bool get _trainers => widget.trainers;
  String get _path => _trainers ? '/superadmin/trainers' : '/superadmin/members';
  late final _people = query(() => api.page(_path, {
        'q': _q,
        'status_filter': _status,
        'limit': _limit,
        // Members are asked for by page, trainers by how many to skip.
        if (_trainers) 'offset': _offset else 'page': _offset ~/ _limit + 1,
      }));

  void _filter(VoidCallback change) {
    change();
    _offset = 0;
    _people.reload();
  }

  static bool _active(Json r) => '${r['status']}'.toUpperCase() == 'ACTIVE';

  void _toggle(Json r) {
    final on = _active(r);
    ask(
      '${on ? 'Suspend' : 'Reactivate'} ${r['name']}?',
      text: 'At ${r['gym_name']}.',
      fields: [AdminField.reason(required: false)],
      submit: on ? 'Suspend' : 'Reactivate',
      danger: on,
      done: '${r['name']} is ${on ? 'suspended' : 'active'}',
      onSubmit: (v) => api.patch('$_path/${r['id']}/status',
          _trainers ? {'is_active': !on, 'reason': v['reason']} : {'status': on ? 'SUSPENDED' : 'ACTIVE', 'reason': v['reason']}),
    );
  }

  void _delete(Json r) => ask(
        'Delete ${r['name']} for good?',
        text: "This removes ${r['name']} from ${r['gym_name']} with their records there. Other gyms they belong to aren't touched. This can't be undone.",
        fields: [AdminField('typed', '', mustBe: '${r['name']}'), AdminField.password, AdminField.reason()],
        submit: 'Delete member',
        danger: true,
        done: 'Member deleted',
        onSubmit: (v) => api.post('$_path/${r['id']}/delete-permanently',
            {'confirmation_name': v['typed'], 'admin_password': v['password'], 'reason': v['reason']}),
      );

  @override
  Widget build(BuildContext context) => AdminPage(
        title: _trainers ? 'Trainers' : 'Members',
        description: _trainers ? 'Trainers and coaches in every gym.' : 'Members of every gym, in one list.',
        onRefresh: _people.reload,
        children: [
          AdminFilters([
            AdminSearchBox(hint: 'Name, email, phone or gym', initial: _q, onChanged: (v) => _filter(() => _q = v)),
            AdminChoices(
              value: _status,
              options: {'all': 'All', 'ACTIVE': 'Active', 'SUSPENDED': 'Suspended', if (!_trainers) 'EXPIRED': 'Expired'},
              onChanged: (v) => _filter(() => _status = v),
            ),
          ]),
          AdminTable.paged(
            _people,
            limit: _limit,
            offset: _offset,
            onOffset: (o) {
              _offset = o;
              _people.reload();
            },
            empty: _trainers ? 'No trainers match' : 'No members match',
            columns: [
              AdminColumn('Name', (r) => AdminTwoLines(or(r['name']), or(r['phone'] ?? r['email'], 'No contact details')), kind: AdminCell.title),
              AdminColumn('Gym', (r) => AdminLink('${r['gym_name']}', onTap: () => context.go('/admin/gyms/${r['workspace_id']}'))),
              if (_trainers) ...[
                AdminColumn('Specialisation', (r) => r['specialization'], from: 760),
                AdminColumn('Clients', (r) => fmtNum(r['active_clients_count']), width: 90, numeric: true, from: 700),
              ] else ...[
                AdminColumn('Plan', (r) => r['membership_plan'], from: 760),
                AdminColumn('Trainer', (r) => r['trainer_name'], from: 1000),
                AdminColumn('Last check-in', (r) => r['last_attendance'] == null ? 'No check-ins' : fmtDate(r['last_attendance']), from: 860),
              ],
              AdminColumn('Status', (r) => AdminBadge.status(r['status']), width: 120, kind: AdminCell.status),
              AdminColumn(
                  '',
                  (r) => AdminMenu(tooltip: 'Actions for ${r['name']}', [
                        (LucideIcons.externalLink, "Open the gym's public page", () => adminOpen('${ClassicWeb.origin}/${r['gym_slug']}'), false),
                        if (can('gyms.write'))
                          (_active(r) ? LucideIcons.ban : LucideIcons.circleCheck, _active(r) ? 'Suspend' : 'Reactivate', () => _toggle(r), false),
                        if (!_trainers && can('gyms.write')) (LucideIcons.trash2, 'Delete for good', () => _delete(r), true),
                      ]),
                  width: 64,
                  kind: AdminCell.actions),
            ],
          ),
        ],
      );
}
