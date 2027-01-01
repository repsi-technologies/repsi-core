import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../shared/widgets/repsi_badge.dart';
import '../data/admin_client.dart';
import '../widgets/admin_kit.dart';

const _root = '/superadmin/admins';

/// The platform team: who may do what, where they are signed in, and your own two-step sign-in.
class AdminAdminsView extends ConsumerStatefulWidget {
  const AdminAdminsView({super.key});
  @override
  ConsumerState<AdminAdminsView> createState() => _AdminAdminsViewState();
}

class _AdminAdminsViewState extends ConsumerState<AdminAdminsView> with AdminScreen {
  String? _tab;
  Future<AdminMe> get _me => ref.read(adminMeProvider.future);
  late final _admins = query(() async => (await _me).isRoot ? await api.list(_root) : const <Json>[]);
  late final _catalog = query(() async => (await _me).isRoot ? await api.map('$_root/permissions') : const <String, dynamic>{});
  late final _sessions = query(() async => (await _me).can('security.manage') ? await api.list('$_root/sessions') : const <Json>[]);

  Future<void> _form([Json? a]) async {
    final done = await showAdminModal<String>(context, maxWidth: 680, (_) => _AdminEditor(admin: a, catalog: _catalog.data ?? const {}));
    if (done == null || !mounted) return;
    toast(done);
    changed();
  }

  void _deactivate(Json a) => ask(
        'Deactivate ${a['full_name']}?',
        text: 'They are signed out immediately and cannot sign in until reactivated.',
        submit: 'Deactivate',
        danger: true,
        done: 'Admin deactivated',
        onSubmit: (_) => api.post('$_root/${a['id']}/deactivate'),
      );

  void _remove(Json a) => ask(
        'Remove ${a['full_name']} as admin?',
        text: 'They lose all administrator access and are signed out. The account stays as an ordinary user.',
        fields: [AdminField.reason(), AdminField.password],
        submit: 'Remove admin',
        danger: true,
        done: 'Admin removed',
        onSubmit: (v) => api.post('$_root/${a['id']}/remove', {'password': v['password'], 'reason': v['reason']}),
      );

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(adminMeProvider).valueOrNull;
    final root = me?.isRoot ?? false;
    final tab = _tab ?? (root ? 'admins' : 'security');
    return AdminPage(
      title: 'Admins',
      description: 'Only the root administrator can add, change or remove admins. Nobody can give a permission they do not have.',
      onRefresh: () => Future.wait([_admins.reload(), _sessions.reload()]),
      actions: [if (root) AdminButton('Add admin', icon: LucideIcons.plus, primary: true, onPressed: _catalog.data == null ? null : _form)],
      children: [
        AdminTabs(
          tabs: const [('admins', 'Team', null), ('sessions', 'Signed in now', null), ('security', 'My security', null)],
          value: tab,
          onChanged: (v) => setState(() => _tab = v),
        ),
        switch (tab) {
          'sessions' => _sessionList(),
          'security' => const _MySecurity(),
          _ => _team(root, me?.id),
        },
      ],
    );
  }

  Widget _team(bool root, String? mine) => root
      ? AdminTable.of(
          _admins,
          empty: 'No administrators',
          columns: [
            AdminColumn(
                'Admin',
                (a) => Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      AdminTwoLines(or(a['full_name']), '${a['email']}'),
                      if (a['is_root'] == true) const AdminBadge('Root', tone: RepsiBadgeVariant.info),
                    ]),
                flex: 3,
                kind: AdminCell.title),
            AdminColumn('Role', (a) => words(a['role_label'])),
            AdminColumn('Permissions', (a) => a['is_root'] == true ? 'All' : fmtNum((a['permissions'] as List? ?? const []).length), from: 900),
            AdminColumn('Two-step sign-in',
                (a) => AdminBadge(a['two_factor_enabled'] == true ? 'On' : 'Off', tone: a['two_factor_enabled'] == true ? RepsiBadgeVariant.success : RepsiBadgeVariant.warning),
                width: 130),
            AdminColumn('Last active', (a) => timeAgo(a['last_active']), from: 760),
            AdminColumn('Status', (a) => AdminBadge.status(a['is_active'] == true ? 'active' : 'suspended'), width: 110, kind: AdminCell.status),
            AdminColumn(
                '',
                (a) => a['is_root'] == true || a['id'] == mine
                    ? null
                    : Row(mainAxisSize: MainAxisSize.min, children: [
                        AdminButton('Edit', onPressed: () => _form(a)),
                        AdminMenu([
                          a['is_active'] == true
                              ? (LucideIcons.userX, 'Deactivate', () => _deactivate(a), false)
                              : (LucideIcons.userCheck, 'Reactivate', () => attempt(() => api.post('$_root/${a['id']}/reactivate'), 'Admin reactivated'), false),
                          (LucideIcons.trash2, 'Remove as admin', () => _remove(a), true),
                        ]),
                      ]),
                width: 140,
                kind: AdminCell.actions),
          ],
        )
      : const AdminPanel(
          child: AdminEmpty('Only the root administrator sees the team', detail: 'Your own permissions are under My security.', icon: LucideIcons.lock));

  Widget _sessionList() => !can('security.manage')
      ? const AdminPanel(child: AdminEmpty("You don't have access to this list", icon: LucideIcons.lock))
      : AdminTable.of(
          _sessions,
          empty: 'Nobody is signed in',
          columns: [
            AdminColumn(
                'Admin',
                (s) => Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      AdminTwoLines(or(s['admin_name']), '${s['email']}'),
                      if (s['current'] == true) const AdminBadge('This device', tone: RepsiBadgeVariant.success),
                    ]),
                flex: 3,
                kind: AdminCell.title),
            AdminColumn('Device', (s) => AdminText(or(s['device']), lines: 2), flex: 3),
            AdminColumn('IP address', (s) => s['ip'], from: 860),
            AdminColumn('Last used', (s) => timeAgo(s['last_used_at'])),
            AdminColumn(
                '',
                (s) => s['current'] == true
                    ? null
                    : AdminTaskButton('Sign out', onPressed: () => attempt(() => api.post('$_root/sessions/${s['id']}/revoke'), 'Signed out there')),
                width: 120,
                kind: AdminCell.actions),
          ],
        );
}

/// Adds or changes an admin. Closes with what to say when it is saved.
class _AdminEditor extends ConsumerStatefulWidget {
  const _AdminEditor({this.admin, required this.catalog});
  final Json? admin;
  final Json catalog;
  @override
  ConsumerState<_AdminEditor> createState() => _AdminEditorState();
}

class _AdminEditorState extends ConsumerState<_AdminEditor> with AdminScreen {
  late final _name = TextEditingController(text: '${widget.admin?['full_name'] ?? ''}');
  final _email = TextEditingController(), _password = TextEditingController();
  late final _presets = asJson(widget.catalog['presets']);
  late String _preset = _presets.containsKey(widget.admin?['role_label']) ? '${widget.admin!['role_label']}' : 'read_only';

  /// Someone whose permissions match no preset keeps their own list unless a preset is chosen.
  late bool _custom = widget.admin != null && !_presets.containsKey(widget.admin!['role_label']);
  late Set<String> _permissions = widget.admin == null ? _of(_preset) : {for (final p in widget.admin!['permissions'] as List? ?? const []) '$p'};
  bool _busy = false;
  String? _error;

  Set<String> _of(String preset) => {for (final p in _presets[preset] as List? ?? const []) '$p'};

  @override
  void dispose() {
    for (final c in [_name, _email, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final access = _custom ? {'permissions': _permissions.toList()} : {'preset': _preset};
    try {
      if (widget.admin == null) {
        await api.post(_root, {
          'full_name': _name.text.trim(),
          'email': _email.text.trim(),
          if (_password.text.isNotEmpty) 'password': _password.text,
          ...access,
        });
      } else {
        await api.patch('$_root/${widget.admin!['id']}', {'full_name': _name.text.trim(), ...access});
      }
      if (mounted) Navigator.pop(context, widget.admin == null ? 'Admin added' : 'Admin updated');
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = adminError(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.admin == null;
    final ready = _name.text.trim().isNotEmpty && (!isNew || _email.text.contains('@')) && (!_custom || _permissions.isNotEmpty);
    Widget input(TextEditingController c, String label, {bool secret = false, String? helper, TextInputType? type}) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: TextField(
              controller: c, obscureText: secret, keyboardType: type, onChanged: (_) => setState(() {}), decoration: adminInput(context, label: label, helper: helper)),
        );
    return AdminModalFrame(
      title: isNew ? 'Add admin' : 'Edit ${widget.admin!['full_name']}',
      footer: [
        AdminButton('Cancel', onPressed: _busy ? null : () => Navigator.pop(context)),
        AdminButton(isNew ? 'Add admin' : 'Save changes', primary: true, busy: _busy, onPressed: ready && !_busy ? _save : null),
      ],
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        input(_name, 'Full name'),
        if (isNew) ...[
          input(_email, 'Email', type: TextInputType.emailAddress),
          input(_password, 'Password', secret: true, helper: 'At least 10 characters, for a new account. Leave empty if this person already uses Repsi.'),
        ],
        const AdminText('Role', bold: true),
        const SizedBox(height: 8),
        AdminChoices(
          value: _custom ? 'custom' : _preset,
          options: {for (final p in _presets.keys) p: words(p), 'custom': 'Choose one by one'},
          onChanged: (v) => setState(() {
            _custom = v == 'custom';
            if (!_custom) {
              _preset = v;
              _permissions = _of(v);
            }
          }),
        ),
        const SizedBox(height: 14),
        AdminText(_custom ? 'What they may do' : 'This role may', bold: true),
        for (final p in asList(widget.catalog['permissions']))
          if (_custom || _permissions.contains(p['key']))
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: AdminText('${p['description']}'),
              subtitle: AdminText('${p['key']}${p['root_only'] == true ? ' · root administrator only' : ''}', small: true, muted: true),
              value: _permissions.contains(p['key']),
              onChanged: !_custom || p['root_only'] == true
                  ? null
                  : (on) => setState(() => _permissions = on == true ? {..._permissions, '${p['key']}'} : ({..._permissions}..remove(p['key']))),
            ),
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 10), child: AdminBanner(_error!, error: true)),
      ]),
    );
  }
}

class _MySecurity extends ConsumerStatefulWidget {
  const _MySecurity();
  @override
  ConsumerState<_MySecurity> createState() => _MySecurityState();
}

class _MySecurityState extends ConsumerState<_MySecurity> with AdminScreen {
  Json? _setup;
  late final _mine = query(() => api.map('$_root/me'));

  Future<void> _start() async {
    try {
      final s = asJson(await api.post('$_root/me/2fa/setup'));
      if (mounted) setState(() => _setup = s);
    } catch (e) {
      if (mounted) toast(adminError(e), error: true);
    }
  }

  Future<void> _turnOn() async {
    final ok = await ask(
      'Turn on two-step sign-in',
      fields: const [AdminField('code', 'The 6 digits in your authenticator app', required: true, minLength: 6)],
      submit: 'Turn on',
      done: 'Two-step sign-in is on',
      onSubmit: (v) => api.post('$_root/me/2fa/enable', {'code': v['code']}),
    );
    if (!ok || !mounted) return;
    setState(() => _setup = null);
    ref.invalidate(adminMeProvider);
  }

  Future<void> _turnOff() async {
    final ok = await ask(
      'Turn off two-step sign-in?',
      text: 'After this, your password alone is enough to open the whole platform.',
      fields: const [AdminField.password, AdminField('code', 'A code from your authenticator app', required: true, minLength: 6)],
      submit: 'Turn off',
      danger: true,
      done: 'Two-step sign-in is off',
      onSubmit: (v) => api.post('$_root/me/2fa/disable', {'password': v['password'], 'code': v['code']}),
    );
    if (ok && mounted) ref.invalidate(adminMeProvider);
  }

  @override
  Widget build(BuildContext context) => AdminResult(_mine, rows: 4, (m) {
        final on = m['two_factor_enabled'] == true;
        final permissions = m['permissions'] as List? ?? const [];
        return AdminSplit(left: [
          AdminPanel(
            title: 'Two-step sign-in',
            trailing: AdminBadge(on ? 'On' : 'Off', tone: on ? RepsiBadgeVariant.success : RepsiBadgeVariant.warning),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (on) ...[
                const AdminText('Signing in asks for a code from your authenticator app.', muted: true),
                const SizedBox(height: 12),
                AdminButton('Turn off', onPressed: _turnOff),
              ] else if (_setup == null) ...[
                const AdminText('Protect your account with a code from your phone, so a stolen password is not enough.', muted: true),
                const SizedBox(height: 12),
                AdminTaskButton('Set up', icon: LucideIcons.shieldCheck, primary: true, onPressed: _start),
              ] else ...[
                const AdminText('1. Scan this with an authenticator app, such as Google Authenticator, or type the key into it.'),
                const SizedBox(height: 12),
                Container(
                  color: Colors.white,
                  padding: const EdgeInsets.all(10),
                  child: QrImageView(data: '${_setup!['otpauth_uri']}', size: 168, padding: EdgeInsets.zero, semanticsLabel: 'Code for your authenticator app'),
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: context.palette.surfaceSecondary, borderRadius: BorderRadius.circular(AppSpacing.radiusDefault)),
                  child: SelectableText('${_setup!['secret']}', style: const TextStyle(fontFamily: 'monospace')),
                ),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  AdminButton('Copy key', icon: LucideIcons.copy, onPressed: () {
                    Clipboard.setData(ClipboardData(text: '${_setup!['secret']}'));
                    toast('Key copied');
                  }),
                  AdminButton('Open authenticator app', onPressed: () => adminOpen('${_setup!['otpauth_uri']}')),
                ]),
                const SizedBox(height: 16),
                const AdminText('2. Then type the 6 digits it shows.'),
                const SizedBox(height: 8),
                AdminButton('Enter the code', primary: true, onPressed: _turnOn),
              ],
            ]),
          ),
        ], right: [
          AdminPanel(
            title: 'Your access',
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              AdminText(m['is_root'] == true ? 'Root administrator: you may do everything.' : 'You have ${permissions.length} permissions.'),
              const SizedBox(height: 10),
              Wrap(spacing: 6, runSpacing: 6, children: [for (final p in permissions) AdminBadge('$p')]),
              AdminNote('Signed in as ${m['email']}.'),
            ]),
          ),
        ]);
      });
}
