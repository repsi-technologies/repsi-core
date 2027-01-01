import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/routes/route_names.dart';
import '../../../shared/widgets/dash_widgets.dart';
import '../../../shared/widgets/repsi_badge.dart';
import '../../auth/providers/auth_provider.dart';
import '../data/admin_client.dart';
import '../widgets/admin_kit.dart';

/// One person: who they are, what happened, and everything support can do for them.
class AdminUserView extends ConsumerStatefulWidget {
  const AdminUserView(this.id, {super.key});
  final String id;
  @override
  ConsumerState<AdminUserView> createState() => _AdminUserViewState();
}

class _AdminUserViewState extends ConsumerState<AdminUserView> with AdminScreen {
  String get _path => '/superadmin/accounts/${widget.id}';
  late final _user = query(() => api.map(_path));
  String _tab = 'timeline';

  Future<void> _stop(Json p, String action) => ask(
        '${words(action)} ${p['full_name']}?',
        text: 'They are signed out everywhere immediately. You can reverse this later.',
        fields: [AdminField.reason()],
        submit: '${words(action)} user',
        danger: true,
        done: action == 'block' ? 'User blocked' : 'User suspended',
        onSubmit: (v) => api.post('$_path/status', {'action': action, 'reason': v['reason']}),
      );

  Future<void> _edit(Json p) => ask(
        'Edit user',
        fields: [
          AdminField('full_name', 'Full name', initial: p['full_name'], required: true),
          AdminField('email', 'Email', type: AdminInput.email, initial: p['email'], required: true, hint: 'Changing the email marks it unverified and signs the user out.'),
        ],
        submit: 'Save',
        done: 'User updated',
        onSubmit: (v) => api.patch(_path, {
          for (final e in v.entries)
            if (e.value != p[e.key]) e.key: e.value,
        }),
      );

  Future<void> _supportMode(Json p) async {
    String? token;
    final ok = await showAdminForm(
      context,
      title: 'Support mode: ${p['full_name']}',
      description: 'You will see the app as this person. It is read-only, lasts 30 minutes and is recorded in the audit log. No password is shown. '
          'This device leaves your admin account; sign in again when you are done.',
      fields: [AdminField.reason(minLength: 10, hint: 'At least 10 characters. Kept in the audit log.')],
      submit: 'Open read-only view',
      onSubmit: (v) async => token = asJson(await api.post('$_path/support-mode', {'reason': v['reason']}))['access_token'] as String?,
    );
    if (!ok || token == null || !mounted) return;
    final router = GoRouter.of(context);
    try {
      await ref.read(authProvider.notifier).startSupportSession(token!);
      router.go(RouteNames.splash);
    } catch (e) {
      if (mounted) toast(adminError(e), error: true);
    }
  }

  Future<void> _delete(Json p) => ask(
        'Delete this account?',
        text: 'The account is hidden and disabled and all sessions end. Data is kept, so it can be restored later.',
        fields: [AdminField('typed', '', mustBe: '${p['email']}'), AdminField.password, AdminField.reason()],
        submit: 'Delete account',
        danger: true,
        done: 'Account deleted',
        onSubmit: (v) => api.post('$_path/delete', {'confirm_email': v['typed'], 'password': v['password'], 'reason': v['reason']}),
      );

  Future<void> _erase(Json p) async {
    final ok = await ask(
      'Delete this person for good?',
      text: "Their account and personal records are erased. This can't be undone. Someone who owns a gym can't be deleted until the gym is.",
      fields: [AdminField('typed', '', mustBe: or(p['full_name'], '${p['email']}')), AdminField.password, AdminField.reason()],
      submit: 'Delete for good',
      danger: true,
      done: 'Person deleted for good',
      onSubmit: (v) => api.delete(
          '/superadmin/users/${widget.id}', {'confirmation_name': v['typed'], 'admin_password': v['password'], 'reason': v['reason']}),
    );
    if (ok && mounted) context.go('/admin/users');
  }

  @override
  Widget build(BuildContext context) {
    const back = ('All users', '/admin/users');
    final p = _user.data;
    if (p == null) return AdminPage(title: 'User', back: back, children: [AdminResult(_user, rows: 6, (_) => const SizedBox())]);
    final status = '${p['status']}';
    final verified = p['email_verified'] == true;
    final write = can('users.write');
    final reason = asJson(p['restrictions'])['reason'];
    return AdminPage(
      title: or(p['full_name'], 'No name'),
      description: [p['email'], p['phone']].where((v) => '${v ?? ''}'.isNotEmpty).join(' · '),
      back: back,
      onRefresh: _user.reload,
      titleExtra: Wrap(spacing: 6, runSpacing: 6, children: [
        AdminBadge.status(status),
        AdminBadge(words(p['role']), tone: RepsiBadgeVariant.info),
        AdminBadge(words(p['mode'])),
        AdminBadge(verified ? 'Verified' : 'Not verified', tone: verified ? RepsiBadgeVariant.success : RepsiBadgeVariant.warning),
        if (p['rep_id'] != null) AdminBadge('Repsi ID ${p['rep_id']}'),
      ]),
      actions: [
        if (can('users.impersonate') && status == 'active') AdminButton('Support mode', icon: LucideIcons.eye, onPressed: () => _supportMode(p)),
        if (write) AdminButton('Edit', onPressed: () => _edit(p)),
        if (write && status == 'blocked')
          AdminTaskButton('Unblock', primary: true, onPressed: () => attempt(() => api.post('$_path/status', {'action': 'unblock'}), 'User unblocked')),
        if (write && status == 'suspended')
          AdminTaskButton('Reactivate',
              primary: true, onPressed: () => attempt(() => api.post('$_path/status', {'action': 'reactivate'}), 'User reactivated')),
        if (can('users.delete') && status == 'deleted')
          AdminTaskButton('Restore', primary: true, onPressed: () => attempt(() => api.post('$_path/restore'), 'Account restored')),
        if (write || can('users.delete'))
          AdminMenu([
            if (write) ...[
              (
                LucideIcons.keyRound,
                'Reset password',
                () => ask('Send password reset?',
                    text: 'They get a single-use reset link by email and are signed out everywhere. You never see or set their password.',
                    submit: 'Send reset link',
                    done: 'Reset link sent',
                    onSubmit: (_) => api.post('$_path/reset-password')),
                false
              ),
              (
                LucideIcons.userCheck,
                verified ? 'Mark as not verified' : 'Mark as verified',
                () => attempt(() => api.post('$_path/verify', {'verified': !verified}), 'Verification updated'),
                false
              ),
              if (status == 'active') (LucideIcons.pause, 'Suspend', () => _stop(p, 'suspend'), false),
              if (status == 'active') (LucideIcons.shieldAlert, 'Block', () => _stop(p, 'block'), true),
            ],
            if (can('users.delete'))
              status == 'deleted'
                  ? (LucideIcons.trash2, 'Delete for good', () => _erase(p), true)
                  : (LucideIcons.trash2, 'Delete account', () => _delete(p), true),
          ]),
      ],
      children: [
        if ('${reason ?? ''}'.isNotEmpty) AdminBanner('Why this account is restricted', detail: '$reason'),
        AdminGrid(columns: (w) => w >= 860 ? 4 : 2, children: [
          for (final (label, value) in [
            ('Joined', fmtDateTime(p['created_at'])),
            ('Last sign-in', fmtDateTime(p['last_login'])),
            ('Last active', fmtDateTime(p['last_active'])),
            ('Workouts', fmtNum(p['total_workouts'])),
          ])
            DashCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [AdminText(label, small: true, muted: true), AdminText(value, bold: true)])),
        ]),
        const SizedBox(height: 16),
        AdminTabs(
          value: _tab,
          onChanged: (v) => setState(() => _tab = v),
          tabs: [
            ('timeline', 'What happened', null),
            ('fitness', 'Fitness', null),
            ('gyms', 'Gyms', asList(p['memberships']).length),
            ('billing', 'Billing', asList(p['payments']).length),
            ('security', 'Sign-ins and devices', null),
            ('support', 'Support', asList(p['support_requests']).length),
            ('admin', 'Admin activity', asList(p['activity_logs']).length),
          ],
        ),
        switch (_tab) {
          'fitness' => _fitness(p),
          'gyms' => _lines(asList(p['memberships']), p['mode'] == 'individual' ? 'Not part of any gym. This is a personal account.' : 'Not part of any gym',
              (m) => (
                    AdminText('${m['gym_name']}', bold: true),
                    Wrap(spacing: 6, children: [
                      AdminBadge(words(m['role']), tone: RepsiBadgeVariant.info),
                      if (m['active'] != true) const AdminBadge('Not active', tone: RepsiBadgeVariant.error),
                      if (m['plan'] != null) AdminBadge('${m['plan']}'),
                      if (m['plan_status'] != null) AdminBadge.status(m['plan_status']),
                    ])
                  ),
              onTap: (m) => context.go('/admin/gyms/${m['workspace_id']}')),
          'billing' => _lines(
              asList(p['payments']),
              'No subscription payments. Payments show here for gym owners.',
              (x) => (
                    AdminTwoLines('${asNum(x['amount']).toStringAsFixed(2)} ${x['currency']}${x['method'] == null ? '' : ' · ${x['method']}'}',
                        '${fmtDateTime(x['created_at'])}${x['failure_reason'] == null ? '' : ' · ${x['failure_reason']}'}'),
                    AdminBadge.status(x['status'])
                  )),
          'security' => _security(p),
          'support' => _lines(
              asList(p['support_requests']),
              'No support requests',
              (t) => (
                    AdminTwoLines('${t['subject']}', '${t['number']} · ${fmtDate(t['created_at'])}'),
                    Wrap(spacing: 6, children: [AdminBadge.status(t['priority']), AdminBadge.status(t['status'])])
                  ),
              onTap: (t) => context.go('/admin/support/${t['id']}')),
          'admin' => _lines(asList(p['activity_logs']), 'No admin actions on this account',
              (a) => (AdminTwoLines(words(a['action']), 'by ${a['admin'] ?? 'the system'}'), AdminText(fmtDateTime(a['at']), small: true, muted: true))),
          _ => _lines(asList(p['timeline']), 'No activity yet',
              (e) => (AdminTwoLines(_plain('${e['text']}'), words(e['type'])), AdminText(fmtDateTime(e['at']), small: true, muted: true))),
        },
      ],
    );
  }

  /// Statuses come as the server keeps them: "[in_progress]".
  static String _plain(String text) => text.replaceAllMapped(RegExp(r'[(\[](\w+)[)\]]'), (m) => '(${words(m[1]).toLowerCase()})');

  Widget _lines(List<Json> rows, String empty, (Widget, Widget) Function(Json) line, {void Function(Json)? onTap}) => AdminPanel(
        child: rows.isEmpty
            ? AdminEmpty(empty)
            : Column(children: [
                for (final r in rows)
                  InkWell(
                    onTap: onTap == null ? null : () => onTap(r),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      child: Row(children: [
                        Expanded(flex: 3, child: line(r).$1),
                        const SizedBox(width: 12),
                        Expanded(flex: 2, child: Align(alignment: Alignment.centerRight, child: line(r).$2)),
                      ]),
                    ),
                  ),
              ]),
      );

  Widget _fitness(Json p) {
    final profile = asJson(p['fitness_profile']);
    final facts = [
      for (final e in profile.entries)
        if (e.value != null && e.value != '' && e.value is! Map && e.value is! List) (words(e.key), '${e.value}'),
    ];
    final measured = asList(asJson(p['goals_progress'])['latest_measurements']);
    final workouts = asJson(p['workouts']);
    final rows = [
      for (final w in asList(workouts['personal']))
        ('${words(w['type'])}: ${w['title']}', '${w['calories_kcal'] == null ? '' : '${asNum(w['calories_kcal']).round()} kcal · '}${fmtDateTime(w['started_at'])}'),
      for (final w in asList(workouts['gym'])) ('Gym: ${w['day']} (${words(w['status']).toLowerCase()})', fmtDateTime(w['started_at'])),
    ];
    return Column(children: [
      AdminSplit(
        left: [AdminPanel(title: 'Profile and goal', child: facts.isEmpty ? const AdminEmpty('No personal fitness profile') : AdminRows(facts))],
        right: [
          AdminPanel(
            title: 'Latest measurements',
            child: measured.isEmpty
                ? const AdminEmpty('No measurements')
                : AdminRows([for (final m in measured) (words(m['metric']), '${m['value']} ${m['unit']} · ${fmtDate(m['measured_on'])}')]),
          ),
        ],
      ),
      const SizedBox(height: 16),
      AdminPanel(title: 'Recent workouts', child: rows.isEmpty ? const AdminEmpty('No workouts logged') : AdminRows(rows)),
    ]);
  }

  Widget _security(Json p) {
    final logins = asList(p['login_history']), devices = asList(p['devices']);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      AdminSplit(
        left: [
          AdminPanel(
            title: 'Sign-ins',
            child: logins.isEmpty
                ? const AdminEmpty('No sessions')
                : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    for (final s in logins)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        child: AdminTwoLines('${or(s['ip'], 'Unknown address')} · ${fmtDateTime(s['at'])}',
                            '${s['device'] ?? ''}${s['revoked'] == true ? ' · ended (${s['revoked_reason']})' : ''}'),
                      ),
                  ]),
          ),
        ],
        right: [
          AdminPanel(
            title: 'Devices',
            child: devices.isEmpty
                ? const AdminEmpty('No registered devices')
                : AdminRows([
                    for (final d in devices) (words(d['platform']), '${fmtDateTime(d['last_seen_at'])}${d['revoked'] == true ? ' · removed' : ''}'),
                  ]),
          ),
        ],
      ),
      AdminNote('${asJson(p['affiliate_activity'])['note'] ?? ''}'),
    ]);
  }
}
