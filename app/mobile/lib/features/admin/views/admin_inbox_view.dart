import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../data/admin_client.dart';
import '../widgets/admin_kit.dart';

const _names = {'new': 'New', 'contacted': 'Contacted', 'closed': 'Closed'};
String _about(Json m) => '${m['kind'] == 'partner' ? 'Partner' : 'Job'}${or(m['subject'], '').isEmpty ? '' : ' · ${m['subject']}'}';

/// Partner applications and job messages sent from repsi.app.
class AdminInboxView extends ConsumerStatefulWidget {
  const AdminInboxView({super.key});
  @override
  ConsumerState<AdminInboxView> createState() => _AdminInboxViewState();
}

class _AdminInboxViewState extends ConsumerState<AdminInboxView> with AdminScreen {
  late final _messages = query(() => api.list('/superadmin/inbox'));
  String _tab = 'new';

  Future<void> _delete(Json m) => ask(
        "Delete ${m['name']}'s message?",
        text: 'Their details are removed for good.',
        submit: 'Delete',
        danger: true,
        done: 'Message deleted',
        onSubmit: (_) => api.delete('/superadmin/inbox/${m['id']}'),
      );

  Future<void> _open(Json m) async {
    final act = await showAdminModal<String>(context, maxWidth: 560, (_) => _Message(m));
    if (act == null || !mounted) return;
    if (act == 'delete') return _delete(m);
    await attempt(() => api.patch('/superadmin/inbox/${m['id']}', {'status': act}), 'Moved to ${_names[act]}');
  }

  @override
  Widget build(BuildContext context) {
    final all = _messages.data ?? const <Json>[];
    return AdminPage(
      title: 'Website inbox',
      description: 'Partner applications and job messages sent from repsi.app.',
      onRefresh: _messages.reload,
      children: [
        AdminTabs(
          tabs: [for (final e in _names.entries) (e.key, e.value, all.where((m) => m['status'] == e.key).length)],
          value: _tab,
          onChanged: (v) => setState(() => _tab = v),
        ),
        AdminTable(
          rows: _messages.data == null ? null : [for (final m in all) if (m['status'] == _tab) m],
          loading: _messages.loading,
          error: _messages.error,
          onRetry: _messages.reload,
          empty: _tab == 'new' ? 'No new messages' : 'Nothing ${_names[_tab]!.toLowerCase()} yet',
          onTap: _open,
          columns: [
            AdminColumn('From', (m) => AdminTwoLines(or(m['name']), or(m['email'])), flex: 3, kind: AdminCell.title),
            AdminColumn('About', _about, flex: 3),
            AdminColumn('Note', (m) => m['note'], flex: 3, from: 860),
            AdminColumn('Sent', (m) => timeAgo(m['created_at'])),
          ],
        ),
      ],
    );
  }
}

/// One message. Closes with the status to move it to, or `delete`.
class _Message extends ConsumerStatefulWidget {
  const _Message(this.message);
  final Json message;
  @override
  ConsumerState<_Message> createState() => _MessageState();
}

class _MessageState extends ConsumerState<_Message> with AdminScreen {
  late String _kept = '${widget.message['note'] ?? ''}';
  late final _note = TextEditingController(text: _kept);

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _saveNote() async {
    final ok = await attempt(() => api.patch('/superadmin/inbox/${widget.message['id']}', {'note': _note.text}), 'Note saved');
    if (ok && mounted) setState(() => _kept = _note.text);
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.message;
    final write = can('support.write');
    return AdminModalFrame(
      title: or(m['name']),
      footer: [
        if (write) ...[
          AdminButton('Delete', danger: true, onPressed: () => Navigator.pop(context, 'delete')),
          for (final s in _names.keys)
            if (s != m['status'])
              AdminButton(s == 'new' ? 'Back to new' : 'Mark ${_names[s]!.toLowerCase()}',
                  primary: s == 'contacted', onPressed: () => Navigator.pop(context, s)),
        ],
      ],
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          AdminBadge.status(m['status']),
          AdminText('${_about(m)} · ${fmtDateTime(m['created_at'])}', muted: true),
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          AdminButton('${m['email']}', icon: LucideIcons.mail, onPressed: () => adminOpen('mailto:${m['email']}')),
          if (m['phone'] != null)
            AdminButton('${m['phone']}', icon: LucideIcons.phone, onPressed: () => adminOpen('tel:${'${m['phone']}'.replaceAll(RegExp(r'[^\d+]'), '')}')),
        ]),
        for (final e in asJson(m['details']).entries)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              AdminText(e.key, small: true, muted: true),
              SelectionArea(child: AdminText('${e.value}')),
            ]),
          ),
        if (write) ...[
          const SizedBox(height: 18),
          TextField(
            controller: _note,
            minLines: 2,
            maxLines: 6,
            maxLength: 2000,
            onChanged: (_) => setState(() {}),
            decoration: adminInput(context, label: 'Your note', helper: 'Only admins see this.'),
          ),
          if (_note.text != _kept) Padding(padding: const EdgeInsets.only(top: 8), child: AdminTaskButton('Save note', onPressed: _saveNote)),
        ],
      ]),
    );
  }
}
