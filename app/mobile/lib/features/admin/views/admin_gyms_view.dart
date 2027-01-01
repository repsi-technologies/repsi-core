import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/files/file_export.dart';
import '../../../core/web/classic_web.dart';
import '../data/admin_client.dart';
import '../widgets/admin_kit.dart';

/// Every gym and trainer workspace.
class AdminGymsView extends ConsumerStatefulWidget {
  const AdminGymsView({super.key, this.search = ''});
  final String search;
  @override
  ConsumerState<AdminGymsView> createState() => _AdminGymsViewState();
}

class _AdminGymsViewState extends ConsumerState<AdminGymsView> with AdminScreen {
  static const _limit = 50;
  late String _q = widget.search;
  String _status = 'all';
  int _offset = 0;
  late final _gyms =
      query(() => api.page('/superadmin/workspaces', {'q': _q, 'status_filter': _status, 'limit': _limit, 'offset': _offset}));

  void _filter(VoidCallback change) {
    change();
    _offset = 0;
    _gyms.reload();
  }

  Future<void> _create() => ask(
        'Add a gym',
        submit: 'Add gym',
        done: 'Gym added',
        fields: const [
          AdminField('name', 'Gym name', required: true, example: 'Titan Strength Arena'),
          AdminField('slug', 'Web address', required: true, example: 'titan-strength', hint: 'Shown as repsi.app/titan-strength. Small letters, numbers and dashes.'),
          AdminField('owner_name', "Owner's full name", required: true),
          AdminField('owner_email', "Owner's email", type: AdminInput.email, required: true),
          AdminField('owner_password', 'Password for the owner',
              type: AdminInput.password, required: true, minLength: 8, hint: 'Used only when this email has no account yet.'),
          AdminField('phone', 'Phone', half: true),
          AdminField('city', 'City', half: true),
        ],
        check: (v) => RegExp(r'^[a-z0-9-]+$').hasMatch('${v['slug']}'.toLowerCase()) ? null : 'The web address can only have small letters, numbers and dashes.',
        onSubmit: (v) => api.post('/superadmin/workspaces', {
          ...v,
          'slug': '${v['slug']}'.toLowerCase(),
          'phone': '${v['phone']}'.isEmpty ? null : v['phone'],
          'city': '${v['city']}'.isEmpty ? null : v['city'],
        }),
      );

  Future<void> _export(Json g) => attempt(() async {
        final data = await api.get('/superadmin/workspaces/${g['id']}/export');
        final where = await saveFile(Uint8List.fromList(utf8.encode(const JsonEncoder.withIndent('  ').convert(data))),
            fileName: 'repsi-${g['slug']}-export.json', mimeType: 'application/json');
        toast(where == null ? 'Export downloaded' : 'Saved to $where');
      }, null, false);

  Future<void> _toggle(Json g) {
    final on = g['is_active'] == true;
    return ask(
      on ? 'Suspend ${g['name']}?' : 'Reactivate ${g['name']}?',
      text: on ? "Nobody in this gym can use it until you reactivate it. Its data is kept." : 'Everyone in this gym can use it again.',
      fields: [AdminField.reason(required: false)],
      submit: on ? 'Suspend gym' : 'Reactivate gym',
      danger: on,
      done: on ? 'Gym suspended' : 'Gym reactivated',
      onSubmit: (v) => api.patch('/superadmin/workspaces/${g['id']}/status', {'is_active': !on, 'reason': v['reason']}),
    );
  }

  Future<void> _delete(Json g) => ask(
        'Delete ${g['name']} for good?',
        text: 'Its members, workouts, attendance, subscriptions and leads are deleted. This can\'t be undone. Export it first if you may need the data.',
        fields: [
          AdminField('slug', '', mustBe: '${g['slug']}'),
          const AdminField('typed', '', mustBe: 'DELETE GYM'),
          AdminField.password,
          AdminField.reason(),
        ],
        check: (v) => v['typed'] == 'DELETE GYM' ? null : 'Type DELETE GYM in capitals.',
        submit: 'Delete for good',
        danger: true,
        done: 'Gym deleted',
        onSubmit: (v) => api.post('/superadmin/workspaces/${g['id']}/delete-permanently',
            {'confirmation_slug': v['slug'], 'admin_password': v['password'], 'reason': v['reason']}),
      );

  @override
  Widget build(BuildContext context) => AdminPage(
        title: 'Gyms',
        description: 'Every gym and trainer workspace on Repsi. Open one to see its tools, website, payments and people.',
        onRefresh: _gyms.reload,
        actions: [
          AdminButton('Approvals', icon: LucideIcons.shieldCheck, onPressed: () => context.go('/admin/gyms/approvals')),
          if (can('gyms.write')) AdminButton('Add a gym', icon: LucideIcons.plus, primary: true, onPressed: _create),
        ],
        children: [
          AdminFilters([
            AdminSearchBox(hint: 'Gym, owner, email or city', initial: _q, onChanged: (v) => _filter(() => _q = v)),
            AdminChoices(
              value: _status,
              options: const {'all': 'All', 'active': 'Active', 'trial': 'On trial', 'suspended': 'Suspended'},
              onChanged: (v) => _filter(() => _status = v),
            ),
          ]),
          AdminTable.paged(
            _gyms,
            limit: _limit,
            offset: _offset,
            onOffset: (o) {
              _offset = o;
              _gyms.reload();
            },
            empty: 'No gyms match',
            onTap: (g) => context.go('/admin/gyms/${g['id']}'),
            columns: [
              AdminColumn('Gym', (g) => AdminTwoLines('${g['name']}', 'repsi.app/${g['slug']}'), kind: AdminCell.title),
              AdminColumn('Owner', (g) => AdminTwoLines(or(g['owner_name'], 'No owner yet'), or(g['email'] ?? g['owner_email'], 'No email')), flex: 3),
              AdminColumn('City', (g) => g['city'], from: 860),
              AdminColumn('Plan', (g) => AdminBadge(or(g['plan'])), from: 700),
              AdminColumn('Members', (g) => fmtNum(g['members_count']), width: 90, numeric: true, from: 760),
              AdminColumn('Trainers', (g) => fmtNum(g['trainers_count']), width: 90, numeric: true, from: 1000),
              AdminColumn('Status', (g) => AdminBadge.status(g['is_active'] == true ? 'active' : 'suspended'), width: 120, kind: AdminCell.status),
              AdminColumn(
                  '',
                  (g) => AdminMenu(tooltip: 'Actions for ${g['name']}', [
                        (LucideIcons.externalLink, 'Open public page', () => adminOpen('${ClassicWeb.origin}/${g['slug']}'), false),
                        (LucideIcons.download, 'Export everything (JSON)', () => _export(g), false),
                        if (can('gyms.write'))
                          (
                            g['is_active'] == true ? LucideIcons.ban : LucideIcons.circleCheck,
                            g['is_active'] == true ? 'Suspend' : 'Reactivate',
                            () => _toggle(g),
                            false
                          ),
                        if (can('gyms.write')) (LucideIcons.trash2, 'Delete for good', () => _delete(g), true),
                      ]),
                  width: 64,
                  kind: AdminCell.actions),
            ],
          ),
        ],
      );
}

/// Registrations someone put on hold or decided.
class AdminGymApprovalsView extends ConsumerStatefulWidget {
  const AdminGymApprovalsView({super.key});
  @override
  ConsumerState<AdminGymApprovalsView> createState() => _AdminGymApprovalsViewState();
}

class _AdminGymApprovalsViewState extends ConsumerState<AdminGymApprovalsView> with AdminScreen {
  String _status = 'pending';
  late final _gyms = query(() => api.list('/superadmin/gym-ops/approvals', {'status': _status}));

  @override
  Widget build(BuildContext context) => AdminPage(
        title: 'Gym approvals',
        description: 'Registrations that were put on hold or decided. Rejecting a gym suspends it; approving reactivates it.',
        back: ('All gyms', '/admin/gyms'),
        onRefresh: _gyms.reload,
        children: [
          AdminTabs(
            tabs: const [('pending', 'Pending', null), ('approved', 'Approved', null), ('rejected', 'Rejected', null)],
            value: _status,
            onChanged: (v) {
              _status = v;
              _gyms.data = null;
              _gyms.reload();
            },
          ),
          AdminTable.of(
            _gyms,
            empty: 'No $_status gyms',
            onTap: (g) => context.go('/admin/gyms/${g['id']}'),
            columns: [
              AdminColumn('Gym', (g) => AdminText('${g['name']}', bold: true), kind: AdminCell.title),
              AdminColumn('Owner', (g) => AdminTwoLines(or(g['owner_name']), '${g['owner_email'] ?? ''}'), flex: 3),
              AdminColumn('City', (g) => g['city'], from: 760),
              AdminColumn('Registered', (g) => fmtDate(g['created_at']), from: 860),
              AdminColumn('Reason', (g) => g['reason'], from: 1000),
              AdminColumn('Status', (g) => AdminBadge.status(g['approval_status']), width: 110, kind: AdminCell.status),
              AdminColumn(
                  '',
                  (g) => !can('gyms.write')
                      ? null
                      : Wrap(spacing: 6, runSpacing: 6, children: [
                          if (g['approval_status'] != 'approved')
                            AdminTaskButton('Approve',
                                primary: true,
                                onPressed: () => attempt(
                                    () => api.post('/superadmin/gym-ops/${g['id']}/approval', {'decision': 'approve'}), '${g['name']}: approved')),
                          if (g['approval_status'] != 'rejected')
                            AdminButton('Reject',
                                danger: true,
                                onPressed: () => ask('Reject ${g['name']}?',
                                    text: 'The gym is suspended immediately. You can approve it again later.',
                                    fields: [AdminField.reason()],
                                    submit: 'Reject gym',
                                    danger: true,
                                    done: '${g['name']}: rejected',
                                    onSubmit: (v) =>
                                        api.post('/superadmin/gym-ops/${g['id']}/approval', {'decision': 'reject', 'reason': v['reason']}))),
                        ]),
                  width: 200,
                  kind: AdminCell.actions),
            ],
          ),
        ],
      );
}
