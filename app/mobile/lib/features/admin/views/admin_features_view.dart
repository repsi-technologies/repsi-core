import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../shared/widgets/repsi_badge.dart';
import '../data/admin_client.dart';
import '../widgets/admin_kit.dart';

const _root = '/superadmin/features';
const _audiences = {'all': 'Everyone', 'gyms': 'Gym users', 'individuals': 'People without a gym'};

/// Turns features on for everyone, a part of them, or one gym.
class AdminFeaturesView extends ConsumerStatefulWidget {
  const AdminFeaturesView({super.key});
  @override
  ConsumerState<AdminFeaturesView> createState() => _AdminFeaturesViewState();
}

class _AdminFeaturesViewState extends ConsumerState<AdminFeaturesView> with AdminScreen {
  late final _flags = query(() => api.list(_root));

  /// Sliders while they move, before they are saved.
  final _share = <String, double>{};

  Future<bool> _set(Json f, Json change, String done) => attempt(() => api.patch('$_root/${f['id']}', change), done);

  void _create() => ask(
        'New feature',
        fields: const [
          AdminField('key', 'Key', required: true, minLength: 2, hint: 'Lowercase letters, numbers, dot, dash or underscore. The apps use it.'),
          AdminField('name', 'Name', required: true, minLength: 2),
          AdminField('description', 'What it does', type: AdminInput.multiline, lines: 2),
          AdminField('audience', 'For', type: AdminInput.select, options: _audiences, half: true),
          AdminField('rollout_percent', 'Share of them (%)', type: AdminInput.number, initial: 100, required: true, min: 0, max: 100, half: true),
          AdminField('enabled', 'Turn it on now', type: AdminInput.toggle),
        ],
        submit: 'Create',
        done: 'Feature created',
        onSubmit: (v) => api.post(_root, {
          ...v,
          'key': '${v['key']}'.toLowerCase(),
          'description': '${v['description']}'.isEmpty ? null : v['description'],
          'rollout_percent': num.parse('${v['rollout_percent']}').round(),
        }),
      );

  Widget _card(Json f) {
    final id = '${f['id']}', saved = asNum(f['rollout_percent']).toDouble(), share = _share[id] ?? saved;
    final overrides = (f['overrides'] as List? ?? const []).length;
    return AdminPanel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: AdminTwoLines('${f['name']}', '${f['key']}')),
          Semantics(
              label: 'Turn ${f['name']} on or off',
              child: Switch(value: f['enabled'] == true, onChanged: (v) => _set(f, {'enabled': v}, v ? 'Feature is on' : 'Feature is off'))),
        ]),
        if (or(f['description'], '').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: AdminText('${f['description']}', muted: true)),
        const SizedBox(height: 12),
        AdminChoices(value: '${f['audience']}', options: _audiences, onChanged: (v) => _set(f, {'audience': v}, 'Saved')),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: Slider(
              value: share.clamp(0, 100),
              max: 100,
              divisions: 20,
              label: '${share.round()}%',
              semanticFormatterCallback: (v) => '${v.round()} percent of people',
              onChanged: (v) => setState(() => _share[id] = v),
              onChangeEnd: (v) async {
                if (v.round() != saved.round()) await _set(f, {'rollout_percent': v.round()}, 'Now for ${v.round()}% of them');
                if (mounted) setState(() => _share.remove(id));
              },
            ),
          ),
          SizedBox(width: 52, child: AdminText('${share.round()}%', bold: true)),
        ]),
        Row(children: [
          Expanded(
              child: AdminText('Version ${f['version']} · ${fmtDate(f['updated_at'])}${overrides > 0 ? ' · $overrides ${overrides == 1 ? 'exception' : 'exceptions'}' : ''}',
                  small: true, muted: true)),
          AdminButton('History and exceptions', onPressed: () => showAdminModal<void>(context, maxWidth: 680, (_) => _FlagDetail(f))),
        ]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => AdminPage(
        title: 'Features',
        description: 'Turn features on for everyone or a part of them, step by step. Every change is kept and can be taken back.',
        onRefresh: _flags.reload,
        actions: [AdminButton('New feature', icon: LucideIcons.plus, primary: true, onPressed: _create)],
        children: [
          AdminResult(
            _flags,
            (rows) => rows.isEmpty
                ? const AdminPanel(
                    child: AdminEmpty('No features yet', detail: 'Add one to control part of the app without a new release.', icon: LucideIcons.toggleRight))
                : AdminGrid(columns: (w) => w >= 820 ? 2 : 1, children: [for (final f in rows) _card(f)]),
          ),
        ],
      );
}

class _FlagDetail extends ConsumerStatefulWidget {
  const _FlagDetail(this.flag);
  final Json flag;
  @override
  ConsumerState<_FlagDetail> createState() => _FlagDetailState();
}

class _FlagDetailState extends ConsumerState<_FlagDetail> with AdminScreen {
  String get _path => '$_root/${widget.flag['id']}';
  late final _history = query(() => api.list('$_path/history'));
  late final _flag = query(() async => (await api.list(_root)).firstWhere((f) => f['id'] == widget.flag['id'], orElse: () => widget.flag));

  void _add() => ask(
        'Add an exception',
        text: 'It counts more than the share above. Use it to try a feature with one person or gym, or to leave them out.',
        fields: const [
          AdminField('subject_type', 'For', type: AdminInput.select, options: {'user': 'A person', 'workspace': 'A gym'}, half: true),
          AdminField('enabled', 'The feature is', type: AdminInput.select, options: {'on': 'On', 'off': 'Off'}, half: true),
          AdminField('subject_id', 'Their ID', required: true, hint: "It's the last part of the address on their page under Users or Gyms."),
        ],
        submit: 'Add',
        done: 'Exception saved',
        onSubmit: (v) => api.post('$_path/overrides', {...v, 'enabled': v['enabled'] == 'on'}),
      );

  void _back(Json h) => ask(
        'Go back to version ${h['version']}?',
        text: 'The feature gets the settings of that version. This is saved as a new version, so nothing is lost.',
        submit: 'Go back',
        done: 'Done',
        onSubmit: (_) => api.post('$_path/rollback', {'to_version': h['version']}),
      );

  static String _what(Json h) {
    final before = asJson(h['before']), after = asJson(h['after']);
    final changes = [for (final e in after.entries) if (before[e.key] != e.value) '${words(e.key)}: ${before[e.key] ?? none} → ${e.value}'];
    return changes.isEmpty ? 'Created' : changes.join(' · ');
  }

  @override
  Widget build(BuildContext context) => AdminModalFrame(
        title: '${widget.flag['name']}',
        child: AdminResult(_flag, (f) {
          final overrides = asList(f['overrides']);
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Expanded(child: AdminText('Exceptions', bold: true)),
              AdminButton('Add', icon: LucideIcons.plus, onPressed: _add),
            ]),
            if (overrides.isEmpty) const AdminText('None. Everyone follows the settings of this feature.', muted: true),
            for (final o in overrides)
              Row(children: [
                Expanded(child: AdminText('${o['subject_type'] == 'workspace' ? 'Gym' : 'Person'} ${o['subject_id']}', lines: 1)),
                AdminBadge(o['enabled'] == true ? 'On' : 'Off', tone: o['enabled'] == true ? RepsiBadgeVariant.success : RepsiBadgeVariant.error),
                IconButton(
                    tooltip: 'Remove exception',
                    icon: const Icon(LucideIcons.x, size: 16),
                    onPressed: () => attempt(() => api.delete('$_path/overrides/${o['id']}'), 'Exception removed')),
              ]),
            const SizedBox(height: 20),
            const AdminText('History', bold: true),
            const SizedBox(height: 8),
            AdminResult(
              _history,
              rows: 3,
              (rows) => Column(children: [
                for (final h in rows)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(
                          child: AdminTwoLines(
                              'Version ${h['version']}: ${_what(h)}', '${fmtDateTime(h['changed_at'])} · ${or(h['changed_by'], 'System')}')),
                      if (h['version'] != f['version']) AdminButton('Go back to this', onPressed: () => _back(h)),
                    ]),
                  ),
              ]),
            ),
          ]);
        }),
      );
}
