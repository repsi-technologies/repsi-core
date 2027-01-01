import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../shared/widgets/repsi_badge.dart';
import '../data/admin_client.dart';
import '../widgets/admin_kit.dart';

const _statuses = ['open', 'in_progress', 'waiting_on_customer', 'resolved', 'closed'];
const _priorities = ['urgent', 'high', 'normal', 'low'];

/// Tickets from gyms, and AI answers people reported.
class AdminSupportView extends ConsumerStatefulWidget {
  const AdminSupportView({super.key});
  @override
  ConsumerState<AdminSupportView> createState() => _AdminSupportViewState();
}

class _AdminSupportViewState extends ConsumerState<AdminSupportView> with AdminScreen {
  static const _limit = 25;
  String _tab = 'tickets';
  String _status = '', _priority = '', _mine = '';
  int _offset = 0;
  String _reports = 'open';
  late final _stats = query(() => api.map('/superadmin/support/stats'));
  late final _tickets = query(() => api.page('/superadmin/support/tickets',
      {'status': _status, 'priority': _priority, 'mine': _mine, 'limit': _limit, 'offset': _offset}));
  late final _answers = query(() => api.map('/ai/admin/answer-reports', {'status': _reports}));

  void _filter(VoidCallback change) => setState(() {
        change();
        _offset = 0;
        _tickets.reload();
      });

  @override
  Widget build(BuildContext context) {
    final by = asJson(_stats.data?['by_status']);
    final urgent = asNum(_stats.data?['open_urgent']);
    return AdminPage(
      title: 'Support',
      description: 'Tickets from gym owners and staff, and AI answers people reported.',
      onRefresh: () => Future.wait([_stats.reload(), _tickets.reload(), _answers.reload()]),
      children: [
        if (urgent > 0) AdminBanner('$urgent urgent ${urgent == 1 ? 'ticket is' : 'tickets are'} still open', error: true),
        AdminTabs(
          tabs: [
            ('tickets', 'Tickets', (asNum(by['open']) + asNum(by['in_progress'])).toInt()),
            ('answers', 'Reported AI answers', asNum(_answers.data?['open']).toInt()),
          ],
          value: _tab,
          onChanged: (v) => setState(() => _tab = v),
        ),
        if (_tab == 'tickets') ..._list(by) else ..._reported(),
      ],
    );
  }

  List<Widget> _list(Json by) => [
        AdminChoices(
          value: _status,
          options: {
            '': 'All',
            for (final s in _statuses) s: _stats.data == null ? words(s) : '${words(s)} (${fmtNum(asNum(by[s]))})',
          },
          onChanged: (v) => _filter(() => _status = v),
        ),
        const SizedBox(height: 12),
        AdminFilters([
          AdminSelect(
              label: 'Priority',
              value: _priority,
              options: {'': 'Any priority', for (final p in _priorities) p: words(p)},
              onChanged: (v) => _filter(() => _priority = v)),
          AdminSelect(
              label: 'Assigned to',
              value: _mine,
              options: const {'': 'Everyone', 'true': 'Me'},
              onChanged: (v) => _filter(() => _mine = v)),
        ]),
        AdminTable.paged(
          _tickets,
          limit: _limit,
          offset: _offset,
          onOffset: (o) {
            _offset = o;
            _tickets.reload();
          },
          empty: 'No tickets here',
          emptyDetail: 'Tickets appear when a gym writes to support from the app.',
          onTap: (t) => context.go('/admin/support/${t['id']}'),
          columns: [
            AdminColumn('Ticket', (t) => AdminTwoLines(or(t['subject']), '${t['number']} · ${or(t['workspace_name'], 'No gym')}'), flex: 4, kind: AdminCell.title),
            AdminColumn('About', (t) => words(t['category']), from: 820),
            AdminColumn('Priority', (t) => AdminBadge.status(t['priority']), width: 110),
            AdminColumn('Assigned', (t) => t['assigned_to_user_id'] == null ? 'Nobody' : 'Yes', width: 100, from: 900),
            AdminColumn('Last activity', (t) => timeAgo(t['last_activity_at']), from: 720),
            AdminColumn('Status', (t) => AdminBadge.status(t['status']), width: 170, kind: AdminCell.status),
          ],
        ),
      ];

  static const _features = {
    'coach': 'AI coach',
    'workout': 'Workout plan',
    'diet': 'Meal plan',
    'meal_photo': 'Meal photo',
    'insights': 'Business insights',
    'report_summary': 'Report summary',
  };
  static const _reasons = {'wrong': 'Wrong', 'unsafe': 'Could hurt someone', 'offensive': 'Offensive', 'other': 'Something else'};

  List<Widget> _reported() => [
        AdminChoices(
          value: _reports,
          options: const {'open': 'To check', 'reviewed': 'Checked'},
          onChanged: (v) => setState(() {
            _reports = v;
            _answers.reload();
          }),
        ),
        const SizedBox(height: 14),
        AdminResult(
          _answers,
          (d) => asList(d['items']).isEmpty
              ? AdminPanel(child: AdminEmpty(_reports == 'open' ? 'Nothing to check' : 'Nothing checked yet'))
              : Column(children: [
                  for (final r in asList(d['items'])) Padding(padding: const EdgeInsets.only(bottom: 12), child: _answer(r)),
                ]),
        ),
      ];

  Widget _answer(Json r) => AdminPanel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
            AdminText(_features[r['feature']] ?? words(r['feature']), bold: true),
            AdminBadge(_reasons[r['reason']] ?? words(r['reason']), tone: r['reason'] == 'unsafe' ? RepsiBadgeVariant.error : RepsiBadgeVariant.warning),
            AdminText('${or(r['workspace_name'], 'No gym')} · ${fmtDateTime(r['created_at'])}', small: true, muted: true),
          ]),
          if (or(r['details'], '').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: AdminText('“${r['details']}”')),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: context.palette.surfaceSecondary, borderRadius: BorderRadius.circular(AppSpacing.radiusDefault)),
            child: SelectionArea(child: AdminText(or(r['answer'], 'The answer was not kept.'))),
          ),
          if (or(r['note'], '').isNotEmpty) AdminNote('Note: ${r['note']}', top: 8),
          if (can('support.write'))
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: r['status'] == 'open'
                  ? AdminButton('Mark as checked',
                      icon: LucideIcons.check,
                      primary: true,
                      onPressed: () => ask('Mark as checked',
                          fields: const [
                            AdminField('note', 'Note', type: AdminInput.multiline, lines: 3, hint: 'What you found or changed. Only admins see it.')
                          ],
                          submit: 'Mark as checked',
                          done: 'Marked as checked',
                          onSubmit: (v) => api.patch('/ai/admin/answer-reports/${r['id']}',
                              {'status': 'reviewed', if ('${v['note']}'.isNotEmpty) 'note': v['note']})))
                  : AdminTaskButton('Open again',
                      onPressed: () => attempt(() => api.patch('/ai/admin/answer-reports/${r['id']}', {'status': 'open'}), 'Back in the list')),
            ),
        ]),
      );
}

/// One ticket: the conversation on the left, what to do with it on the right.
class AdminTicketView extends ConsumerStatefulWidget {
  const AdminTicketView(this.id, {super.key});
  final String id;
  @override
  ConsumerState<AdminTicketView> createState() => _AdminTicketViewState();
}

class _AdminTicketViewState extends ConsumerState<AdminTicketView> with AdminScreen {
  String get _path => '/superadmin/support/tickets/${widget.id}';
  late final _ticket = query(() => api.map(_path));
  final _reply = TextEditingController();
  bool _internal = false;

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final ok = await attempt(() => api.post('$_path/messages', {'message': _reply.text.trim(), 'internal': _internal}),
        _internal ? 'Note added' : 'Reply sent');
    if (ok && mounted) setState(_reply.clear);
  }

  Future<void> _move(String status, Json t) async {
    if (status == t['status']) return;
    if (status == 'resolved') {
      await ask(
        'Resolve this ticket?',
        fields: [
          AdminField('resolution', 'Resolution note', type: AdminInput.multiline, required: true, lines: 3, initial: t['resolution'], hint: 'How it was solved.')
        ],
        submit: 'Resolve',
        done: 'Ticket resolved',
        onSubmit: (v) => api.patch(_path, {'status': status, 'resolution': v['resolution']}),
      );
      return;
    }
    await attempt(() => api.patch(_path, {'status': status}), 'Status updated');
  }

  @override
  Widget build(BuildContext context) {
    final t = _ticket.data;
    return AdminPage(
      title: t == null ? 'Ticket' : or(t['subject']),
      back: const ('Support', '/admin/support'),
      onRefresh: _ticket.reload,
      titleExtra: t == null
          ? null
          : Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              AdminBadge.status(t['status']),
              AdminBadge.status(t['priority']),
              AdminText('${t['number']} · ${words(t['category'])} · opened ${fmtDateTime(t['created_at'])}', small: true, muted: true),
            ]),
      children: [
        AdminResult(_ticket, rows: 6, (t) => AdminSplit(leftFlex: 3, rightFlex: 2, left: [_conversation(t)], right: [if (can('support.write')) _manage(t)])),
      ],
    );
  }

  Widget _conversation(Json t) {
    final p = context.palette;
    return AdminPanel(
      title: 'Conversation',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final m in asList(t['messages']))
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: m['internal'] == true
                  ? p.warningSoft
                  : m['from_support'] == true
                      ? p.primarySoft
                      : p.surfaceSecondary,
              borderRadius: BorderRadius.circular(AppSpacing.radiusDefault),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              AdminText(
                  '${or(m['author'], 'User')}${m['internal'] == true ? ' · internal note' : m['from_support'] == true ? ' · support' : ''} · ${fmtDateTime(m['created_at'])}',
                  small: true,
                  muted: true),
              const SizedBox(height: 4),
              SelectionArea(child: AdminText('${m['body']}')),
            ]),
          ),
        if (can('support.write')) ...[
          const SizedBox(height: 6),
          TextField(
            controller: _reply,
            minLines: 3,
            maxLines: 10,
            onChanged: (_) => setState(() {}),
            decoration: adminInput(context, hint: _internal ? 'Write a note for the team' : 'Write a reply'),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const AdminText('Internal note'),
            subtitle: const AdminText("Only admins see it. A reply is emailed and shows in the person's notifications.", small: true, muted: true),
            value: _internal,
            onChanged: (v) => setState(() => _internal = v),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: AdminTaskButton(_internal ? 'Add note' : 'Send reply',
                icon: _internal ? LucideIcons.stickyNote : LucideIcons.send, primary: true, onPressed: _reply.text.trim().isEmpty ? null : _send),
          ),
        ],
      ]),
    );
  }

  Widget _manage(Json t) {
    final mine = t['assigned_to_user_id'] != null;
    return AdminPanel(
      title: 'Manage',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const AdminText('Status', small: true, muted: true),
        const SizedBox(height: 6),
        AdminChoices(value: '${t['status']}', options: {for (final s in _statuses) s: words(s)}, onChanged: (v) => _move(v, t)),
        const SizedBox(height: 16),
        const AdminText('Priority', small: true, muted: true),
        const SizedBox(height: 6),
        AdminChoices(
            value: '${t['priority']}',
            options: {for (final p in _priorities) p: words(p)},
            onChanged: (v) => attempt(() => api.patch(_path, {'priority': v}), 'Priority updated')),
        const SizedBox(height: 16),
        AdminRows([
          ('Gym', or(t['workspace_name'])),
          ('Assigned', mine ? 'Yes' : 'Nobody'),
          if (or(t['resolution'], '').isNotEmpty) ('Resolution', or(t['resolution'])),
        ]),
        const SizedBox(height: 12),
        AdminTaskButton(mine ? 'Unassign' : 'Assign to me',
            icon: LucideIcons.userCheck,
            onPressed: () => attempt(() => api.patch(_path, {'assign_to_me': !mine}), mine ? 'Unassigned' : 'Assigned to you')),
      ]),
    );
  }
}
