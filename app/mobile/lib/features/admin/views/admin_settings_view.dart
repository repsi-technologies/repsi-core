import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../shared/widgets/repsi_badge.dart';
import '../data/admin_client.dart';
import '../widgets/admin_kit.dart';

/// Settings for the whole platform.
class AdminSettingsView extends ConsumerStatefulWidget {
  const AdminSettingsView({super.key});
  @override
  ConsumerState<AdminSettingsView> createState() => _AdminSettingsViewState();
}

class _AdminSettingsViewState extends ConsumerState<AdminSettingsView> with AdminScreen {
  static const _path = '/superadmin/system/settings';
  late final _settings = query(() async {
    final d = await api.map(_path);
    for (final s in asList(d['settings'])) {
      final key = '${s['key']}', value = '${s['value'] ?? ''}';
      // Keeps what is being typed when the page reads its data again.
      if (!_draft.containsKey(key) || _draft[key] == _saved[key]) {
        _draft[key] = value;
        if (_text[key] != null && _text[key]!.text != value) _text[key]!.text = value;
      }
      _saved[key] = value;
      if (s['type'] != 'bool') _text[key] ??= TextEditingController(text: value);
    }
    return d;
  });
  final _saved = <String, String>{}, _draft = <String, String>{}, _text = <String, TextEditingController>{};

  List<String> get _changes => [for (final k in _draft.keys) if (k != 'maintenance_mode' && _draft[k] != _saved[k]) k];

  @override
  void dispose() {
    for (final c in _text.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() {
    final bools = {for (final s in asList(_settings.data?['settings'])) if (s['type'] == 'bool') s['key']};
    return attempt(
        () => api.put(_path, {
              'values': {for (final k in _changes) k: bools.contains(k) ? _draft[k] == 'true' : _draft[k]},
            }),
        'Settings saved');
  }

  void _maintenance(bool on) => ask(
        on ? 'Turn on maintenance mode?' : 'Turn off maintenance mode?',
        text: on ? 'Everyone except admins is locked out immediately, including gym owners and members.' : 'The platform opens to everyone again.',
        fields: [if (on) const AdminField('confirm', '', mustBe: 'maintenance')],
        submit: on ? 'Turn on' : 'Turn off',
        danger: on,
        done: on ? 'Maintenance mode is on' : 'Maintenance mode is off',
        onSubmit: (_) => api.put(_path, {
          'values': {'maintenance_mode': on}
        }),
      );

  @override
  Widget build(BuildContext context) {
    final n = _changes.length;
    return AdminPage(
      title: 'Settings',
      description: 'For the whole platform. Passwords and keys live on the server and are never shown here.',
      onRefresh: _settings.reload,
      actions: [
        if (can('settings.write'))
          AdminTaskButton(n == 0 ? 'Save changes' : 'Save $n ${n == 1 ? 'change' : 'changes'}', icon: LucideIcons.save, primary: true, onPressed: n == 0 ? null : _save),
      ],
      children: [AdminResult(_settings, rows: 6, _body)],
    );
  }

  Widget _body(Json d) {
    final all = asList(d['settings']);
    final closed = _saved['maintenance_mode'] == 'true', write = can('settings.write');
    final groups = {for (final s in all) if (s['key'] != 'maintenance_mode') '${s['group']}'};
    final panels = <Widget>[
      for (final g in groups)
        AdminPanel(
          title: g,
          child: Column(children: [for (final s in all) if (s['group'] == g && s['key'] != 'maintenance_mode') _field(s, write)]),
        ),
    ];
    return Column(children: [
      AdminPanel(
        title: 'Maintenance mode',
        trailing: AdminBadge(closed ? 'On: Repsi is closed' : 'Off', tone: closed ? RepsiBadgeVariant.error : RepsiBadgeVariant.success),
        child: SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const AdminText('When on, everyone except admins sees the maintenance message and cannot use the apps.'),
          value: closed,
          onChanged: write ? _maintenance : null,
        ),
      ),
      const SizedBox(height: 16),
      AdminSplit(left: [
        for (final (i, p) in panels.indexed) if (i.isEven) p
      ], right: [
        for (final (i, p) in panels.indexed) if (i.isOdd) p,
        AdminPanel(
          title: 'Connected services',
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            AdminRows([
              for (final i in asList(d['integrations']))
                (
                  '${i['name']}\n${i['detail'] ?? ''}',
                  AdminBadge(i['configured'] == true ? 'Connected' : 'Not set up', tone: i['configured'] == true ? RepsiBadgeVariant.success : RepsiBadgeVariant.neutral)
                ),
            ]),
            if (or(d['notes'], '').isNotEmpty) AdminNote('${d['notes']}'),
          ]),
        ),
      ]),
    ]);
  }

  Widget _field(Json s, bool write) {
    final key = '${s['key']}';
    if (s['type'] == 'bool') {
      return SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: AdminText('${s['label']}'),
        value: _draft[key] == 'true',
        onChanged: write ? (v) => setState(() => _draft[key] = '$v') : null,
      );
    }
    final hex = RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(_draft[key] ?? '') ? int.parse(_draft[key]!.substring(1), radix: 16) : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        controller: _text[key],
        readOnly: !write,
        minLines: 1,
        maxLines: s['type'] == 'text' ? 3 : 1,
        keyboardType: switch (s['type']) { 'url' => TextInputType.url, 'email' => TextInputType.emailAddress, _ => TextInputType.text },
        onChanged: (v) => setState(() => _draft[key] = v),
        decoration: adminInput(
          context,
          label: '${s['label']}',
          hint: s['type'] == 'color' ? '#FF5A1F' : null,
          suffix: s['type'] != 'color'
              ? null
              : Padding(
                  padding: const EdgeInsets.all(10),
                  child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                          color: hex == null ? null : Color(0xFF000000 | hex),
                          border: Border.all(color: context.palette.border),
                          borderRadius: BorderRadius.circular(AppSpacing.radiusDefault / 2)))),
        ),
      ),
    );
  }
}
