import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../shared/widgets/repsi_badge.dart';
import '../data/admin_client.dart';
import '../widgets/admin_kit.dart';

const _root = '/superadmin/comms';

/// Messages to many people at once: email, or notifications in the app.
class AdminCommsView extends ConsumerStatefulWidget {
  const AdminCommsView({super.key, required this.email});
  final bool email;
  @override
  ConsumerState<AdminCommsView> createState() => _AdminCommsViewState();
}

class _AdminCommsViewState extends ConsumerState<AdminCommsView> with AdminScreen {
  late final _meta = query(() => api.map('$_root/meta'));
  String? _tab;

  @override
  Widget build(BuildContext context) {
    final email = widget.email, send = can('comms.send');
    final tab = _tab ?? (send ? 'compose' : 'campaigns');
    final meta = _meta.data;
    return AdminPage(
      title: email ? 'Email' : 'Notifications',
      description: email
          ? 'Send news and campaigns to users. Promotional email only reaches people who said yes to it, and every email has an unsubscribe link.'
          : "Send messages to the bell in people's app, and to their phone if you like.",
      children: [
        if (email && meta != null && meta['email_configured'] != true)
          const AdminBanner('Email is not set up on the server', detail: 'Emails will be recorded as failed until the SMTP settings are added.'),
        if (!email && meta != null && meta['push_configured'] != true)
          const AdminBanner('Push messages are not set up on the server', detail: 'Notifications inside the app still work.'),
        AdminTabs(
          tabs: [
            if (send) ('compose', 'Write', null),
            ('campaigns', 'Sent and planned', null),
            ('history', 'Who got it', null),
            if (email) ('templates', 'Templates', null),
          ],
          value: tab,
          onChanged: (v) => setState(() => _tab = v),
        ),
        switch (tab) {
          'compose' => AdminResult(
              _meta, rows: 8, (m) => _Composer(email: email, meta: m, onSent: () => mounted ? setState(() => _tab = 'campaigns') : null)),
          'history' => _History(email: email),
          'templates' => const _Templates(),
          _ => _Campaigns(email: email),
        },
      ],
    );
  }
}

class _Composer extends ConsumerStatefulWidget {
  const _Composer({required this.email, required this.meta, required this.onSent});
  final bool email;
  final Json meta;
  final VoidCallback onSent;
  @override
  ConsumerState<_Composer> createState() => _ComposerState();
}

class _ComposerState extends ConsumerState<_Composer> with AdminScreen {
  static const _groups = {
    'all_users': 'All users',
    'gym_owners': 'Gym owners',
    'individual_users': 'People without a gym',
    'active_users': 'Active users',
    'inactive_users': 'Inactive users',
    'trial_owners': 'Owners on trial',
    'expiring_subscriptions': 'Owners whose plan ends soon',
    'selected': 'People I choose',
    'workspace': "One gym's people",
    'segment': 'A group to watch',
  };
  static const _withDays = {'active_users', 'inactive_users', 'expiring_subscriptions'};

  final _title = TextEditingController(), _body = TextEditingController(), _link = TextEditingController(), _days = TextEditingController(text: '30');
  String _template = '', _category = 'announcement', _to = 'all_users', _segment = '', _send = 'now';
  Json? _gym;
  final _people = <Json>[];
  bool _push = false;
  DateTime? _when;

  late final _templates = query(() async => widget.email ? await api.list('$_root/templates') : const <Json>[]);
  Json? _preview;
  String? _previewError;
  Timer? _wait;
  int _run = 0;

  @override
  void initState() {
    super.initState();
    _count();
  }

  @override
  void dispose() {
    _wait?.cancel();
    for (final c in [_title, _body, _link, _days]) {
      c.dispose();
    }
    super.dispose();
  }

  Json get _audience => {
        'kind': _to,
        if (_withDays.contains(_to)) 'days': int.tryParse(_days.text) ?? 30,
        if (_to == 'segment') 'segment': _segment,
        if (_to == 'workspace') 'workspace_id': _gym?['workspace_id'] ?? '',
        if (_to == 'selected') 'user_ids': [for (final p in _people) p['id']],
      };

  /// What still has to be chosen before people can be counted.
  String? get _missing => switch (_to) {
        'segment' when _segment.isEmpty => 'Choose a group first.',
        'workspace' when _gym == null => 'Choose a gym first.',
        'selected' when _people.isEmpty => 'Choose at least one person first.',
        _ => null,
      };

  /// Counts who gets it, a moment after the last change.
  void _count() {
    _wait?.cancel();
    final run = ++_run;
    _preview = _previewError = null;
    if (_missing != null) return;
    _wait = Timer(const Duration(milliseconds: 400), () async {
      try {
        final out = asJson(await api.post('$_root/audience/preview', {'audience': _audience, 'category': _category, 'kind': widget.email ? 'email' : 'notification'}));
        if (mounted && run == _run) setState(() => _preview = out);
      } catch (e) {
        if (mounted && run == _run) setState(() => _previewError = adminError(e));
      }
    });
  }

  void _pick(VoidCallback change) => setState(() {
        change();
        _count();
      });

  num get _matched => asNum(_preview?['matched']);
  num get _skipped => asNum(_preview?['will_be_skipped_for_consent']);
  bool get _ready => _title.text.trim().length >= 2 && _body.text.trim().length >= 2 && _matched > 0 && (_send != 'schedule' || _when != null);

  Future<Object?> _submit() => api.post('$_root/campaigns', {
        'kind': widget.email ? 'email' : 'notification',
        'category': _category,
        'title': _title.text.trim(),
        'body': _body.text.trim(),
        'audience': _audience,
        if (_link.text.trim().isNotEmpty) 'action_url': _link.text.trim(),
        'send': _send,
        if (_send == 'schedule') 'scheduled_at': _when!.toUtc().toIso8601String(),
        if (!widget.email) 'channels': ['in_app', if (_push) 'push'],
      });

  Future<void> _go() async {
    final done = switch (_send) { 'draft' => 'Saved as draft', 'schedule' => 'Scheduled', _ => 'Sent' };
    final ok = _send == 'draft'
        ? await attempt(_submit, done)
        : await ask(
            _send == 'schedule' ? 'Schedule this message?' : 'Send this message now?',
            text: 'This ${widget.email ? 'email' : 'notification'} goes to ${fmtNum(_matched)} people'
                '${_skipped > 0 ? ' (${fmtNum(_skipped)} are skipped because they have not agreed to it)' : ''}. It cannot be called back once it is delivered.',
            submit: _send == 'schedule' ? 'Schedule' : 'Send',
            done: done,
            onSubmit: (_) => _submit(),
          );
    if (ok) widget.onSent();
  }

  Widget _gap(Widget child) => Padding(padding: const EdgeInsets.only(bottom: 16), child: child);

  @override
  Widget build(BuildContext context) {
    final segments = asJson(widget.meta['segments']);
    final style = AppTypography.bodySecondary.copyWith(color: context.palette.text);
    return AdminSplit(leftFlex: 5, rightFlex: 2, left: [
      AdminPanel(
        title: 'Message',
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if ((_templates.data ?? const []).isNotEmpty)
            _gap(AdminSelect(
              label: 'Start from a template',
              width: 320,
              value: _template,
              options: {'': 'Blank', for (final t in _templates.data!) '${t['id']}': '${t['name']}'},
              onChanged: (v) => _pick(() {
                _template = v;
                for (final t in _templates.data!) {
                  if (t['id'] == v) {
                    _title.text = or(t['subject'], '${t['name']}');
                    _body.text = '${t['body']}';
                    _category = '${t['category']}';
                  }
                }
              }),
            )),
          _gap(TextField(
              controller: _title,
              maxLength: 200,
              style: style,
              onChanged: (_) => setState(() {}),
              decoration: adminInput(context, label: widget.email ? 'Subject' : 'Title').copyWith(counterText: ''))),
          _gap(TextField(
              controller: _body,
              minLines: 6,
              maxLines: 16,
              style: style,
              onChanged: (_) => setState(() {}),
              decoration: adminInput(context, label: 'Message', helper: widget.email ? 'Plain text. Line breaks are kept.' : null).copyWith(alignLabelWithHint: true))),
          _gap(TextField(
              controller: _link, style: style, decoration: adminInput(context, label: 'Link (optional)', helper: 'https:// or a page in the app, like /dashboard'))),
          AdminFilters([
            AdminSelect(
                label: 'Kind',
                value: _category,
                options: {for (final c in widget.meta['categories'] as List? ?? const []) '$c': words(c)},
                onChanged: (v) => _pick(() => _category = v)),
            AdminSelect(
                label: 'Send to',
                width: 240,
                value: _to,
                options: {for (final k in widget.meta['audience_kinds'] as List? ?? const []) '$k': _groups[k] ?? words(k)},
                onChanged: (v) => _pick(() => _to = v)),
            if (_withDays.contains(_to))
              SizedBox(
                  width: 90,
                  child: TextField(
                      controller: _days,
                      keyboardType: TextInputType.number,
                      style: style,
                      onChanged: (_) => _pick(() {}),
                      decoration: adminInput(context, label: 'Days'))),
            if (_to == 'segment')
              AdminSelect(
                  label: 'Group',
                  width: 240,
                  value: _segment,
                  options: {'': 'Choose…', for (final e in segments.entries) e.key: '${e.value}'},
                  onChanged: (v) => _pick(() => _segment = v)),
          ]),
          if (_to == 'selected') ...[
            _Finder(
              hint: 'Find people by name or email',
              find: (q) async => [
                for (final u in (await api.page('/superadmin/accounts', {'q': q, 'limit': 8})).rows) {...u, '_line': '${or(u['full_name'], 'No name')} · ${or(u['email'])}'},
              ],
              onPick: (u) => _pick(() {
                if (!_people.any((p) => p['id'] == u['id'])) _people.add(u);
              }),
            ),
            if (_people.isNotEmpty)
              _gap(Wrap(spacing: 6, runSpacing: 6, children: [
                for (final u in _people) InputChip(label: Text(or(u['full_name'], '${u['email']}')), onDeleted: () => _pick(() => _people.remove(u))),
              ])),
          ],
          if (_to == 'workspace') ...[
            _Finder(
              hint: 'Find a gym',
              find: (q) async => [
                for (final g in (await api.page('/superadmin/commerce/subscriptions', {'q': q, 'limit': 6})).rows) {...g, '_line': '${g['gym_name']}'},
              ],
              onPick: (g) => _pick(() => _gym = g),
            ),
            if (_gym != null) _gap(InputChip(label: Text('${_gym!['gym_name']}'), onDeleted: () => _pick(() => _gym = null))),
          ],
          if (!widget.email)
            SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const AdminText('Also send to their phone'),
                subtitle: const AdminText('A push message, for people who allowed it.', small: true, muted: true),
                value: _push,
                onChanged: (v) => setState(() => _push = v)),
          const SizedBox(height: 4),
          Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
            AdminChoices(
                value: _send, options: const {'now': 'Send now', 'schedule': 'Send later', 'draft': 'Save as draft'}, onChanged: (v) => setState(() => _send = v)),
            if (_send == 'schedule')
              AdminButton(_when == null ? 'Choose day and time' : fmtDateTime(_when!.toUtc().toIso8601String()), icon: LucideIcons.calendarDays, onPressed: () async {
                final at = await pickAdminDate(context, _when, time: true);
                if (at != null && mounted) setState(() => _when = at);
              }),
          ]),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerRight,
            child: AdminTaskButton(switch (_send) { 'draft' => 'Save draft', 'schedule' => 'Schedule', _ => 'Send' },
                icon: _send == 'draft' ? LucideIcons.save : LucideIcons.send, primary: true, onPressed: _ready ? _go : null),
          ),
        ]),
      ),
    ], right: [
      AdminPanel(title: 'Who gets it', child: _who()),
    ]);
  }

  Widget _who() {
    if (_missing != null) return AdminText(_missing!, muted: true);
    if (_previewError != null) return AdminText(_previewError!);
    final d = _preview;
    if (d == null) return const AdminText('Counting…', muted: true);
    final limits = asJson(widget.meta['limits']);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(fmtNum(_matched), style: AppTypography.heading.copyWith(fontSize: 30, color: context.palette.text)),
      AdminText(_matched == 1 ? 'person' : 'people', muted: true),
      if (_skipped > 0) ...[
        const SizedBox(height: 12),
        AdminBanner('${fmtNum(_skipped)} will be skipped', detail: 'They have not agreed to this kind of message, or unsubscribed.'),
      ],
      for (final s in asList(d['sample'])) Padding(padding: const EdgeInsets.only(top: 8), child: AdminTwoLines(or(s['name'], 'No name'), '${s['email'] ?? ''}')),
      AdminNote('Limits: ${fmtNum(limits['recipients_per_hour'])} people and ${fmtNum(limits['campaigns_per_hour'])} messages an hour.'),
    ]);
  }
}

/// Type two letters, then choose from what is found.
class _Finder extends StatefulWidget {
  const _Finder({required this.hint, required this.find, required this.onPick});
  final String hint;

  /// Rows with the text to show under `_line`.
  final Future<List<Json>> Function(String q) find;
  final ValueChanged<Json> onPick;
  @override
  State<_Finder> createState() => _FinderState();
}

class _FinderState extends State<_Finder> {
  List<Json>? _rows;
  String? _error;
  int _run = 0;
  int _picked = 0;

  Future<void> _search(String q) async {
    final run = ++_run;
    if (q.length < 2) return setState(() => _rows = _error = null);
    try {
      final rows = await widget.find(q);
      if (mounted && run == _run) setState(() => _rows = rows);
    } catch (e) {
      if (mounted && run == _run) setState(() => _error = adminError(e));
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AdminSearchBox(key: ValueKey(_picked), hint: widget.hint, onChanged: _search),
          if (_error != null) AdminText(_error!, small: true),
          if (_rows != null)
            Container(
              margin: const EdgeInsets.only(top: 6),
              decoration: BoxDecoration(
                  border: Border.all(color: context.palette.border), borderRadius: BorderRadius.circular(AppSpacing.radiusDefault)),
              child: Column(children: [
                if (_rows!.isEmpty) const ListTile(dense: true, title: AdminText('Nothing found', muted: true)),
                for (final r in _rows!)
                  ListTile(
                    dense: true,
                    title: AdminText('${r['_line']}'),
                    onTap: () {
                      widget.onPick(r);
                      setState(() {
                        _rows = null;
                        _picked++;
                      });
                    },
                  ),
              ]),
            ),
        ]),
      );
}

class _Campaigns extends ConsumerStatefulWidget {
  const _Campaigns({required this.email});
  final bool email;
  @override
  ConsumerState<_Campaigns> createState() => _CampaignsState();
}

class _CampaignsState extends ConsumerState<_Campaigns> with AdminScreen {
  int _offset = 0;
  late final _list =
      query(() => api.page('$_root/campaigns', {'kind': widget.email ? 'email' : 'notification', 'limit': 25, 'offset': _offset}));

  Future<bool> _act(Json c, String what, String done) => attempt(() => api.post('$_root/campaigns/${c['id']}/$what'), done);

  @override
  Widget build(BuildContext context) => AdminTable.paged(
        _list,
        limit: 25,
        offset: _offset,
        onOffset: (o) {
          _offset = o;
          _list.reload();
        },
        empty: 'Nothing sent yet',
        onTap: (c) => showAdminModal<void>(context, maxWidth: 760, (_) => _CampaignDetail('${c['id']}')),
        columns: [
          AdminColumn('Message', (c) => AdminTwoLines('${c['title']}', '${words(c['category'])} · ${or(c['sender'], 'System')}'), flex: 3, kind: AdminCell.title),
          AdminColumn('Delivered', (c) => '${fmtNum(asNum(c['sent_count']))} of ${fmtNum(asNum(c['recipient_count']))}'),
          AdminColumn('Failed', (c) => fmtNum(asNum(c['failed_count'])), width: 80, from: 820),
          AdminColumn('Skipped', (c) => fmtNum(asNum(c['skipped_count'])), width: 80, from: 900),
          AdminColumn('Clicks', (c) => fmtNum(asNum(c['click_count'])), width: 80, from: 980),
          AdminColumn('When', (c) => fmtDateTime(c['scheduled_at'] ?? c['created_at']), from: 720),
          AdminColumn('Status', (c) => AdminBadge.status(c['status']), width: 120, kind: AdminCell.status),
          AdminColumn('', (c) {
            if (!can('comms.send')) return null;
            final waiting = c['status'] == 'draft' || c['status'] == 'scheduled';
            final buttons = [
              if (waiting)
                AdminButton('Send now',
                    onPressed: () => ask('Send “${c['title']}” now?',
                        text: 'It cannot be called back once it is delivered.',
                        submit: 'Send',
                        done: 'Sent',
                        onSubmit: (_) => api.post('$_root/campaigns/${c['id']}/send'))),
              if (waiting || c['status'] == 'sending') AdminTaskButton('Cancel', onPressed: () => _act(c, 'cancel', 'Cancelled')),
              if (asNum(c['failed_count']) > 0) AdminTaskButton('Try failed again', onPressed: () => _act(c, 'retry', 'Trying the failed ones again')),
            ];
            return buttons.isEmpty ? null : Wrap(spacing: 6, runSpacing: 6, alignment: WrapAlignment.end, children: buttons);
          }, width: 210, kind: AdminCell.actions),
        ],
      );
}

class _CampaignDetail extends ConsumerStatefulWidget {
  const _CampaignDetail(this.id);
  final String id;
  @override
  ConsumerState<_CampaignDetail> createState() => _CampaignDetailState();
}

class _CampaignDetailState extends ConsumerState<_CampaignDetail> with AdminScreen {
  late final _detail = query(() => api.map('$_root/campaigns/${widget.id}', {'limit': 100}));
  @override
  Widget build(BuildContext context) => AdminModalFrame(
        title: or(_detail.data?['title'], 'Message'),
        child: AdminResult(
          _detail,
          (d) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: context.palette.surfaceSecondary, borderRadius: BorderRadius.circular(AppSpacing.radiusDefault)),
              child: SelectionArea(child: AdminText('${d['body']}')),
            ),
            const SizedBox(height: 14),
            AdminStats([
              AdminStat('People', fmtNum(asNum(d['recipient_count']))),
              AdminStat('Delivered', fmtNum(asNum(d['sent_count']))),
              AdminStat('Failed', fmtNum(asNum(d['failed_count'])), warn: asNum(d['failed_count']) > 0),
              AdminStat('Clicks', fmtNum(asNum(d['click_count']))),
            ]),
            const SizedBox(height: 14),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final e in asJson(d['breakdown']).entries) AdminBadge('${words(e.key)}: ${fmtNum(asNum(e.value))}', tone: statusTone(e.key)),
            ]),
            const SizedBox(height: 14),
            AdminTable(
              rows: asList(d['recipients']),
              empty: 'Nobody yet',
              columns: [
                AdminColumn('Person', (r) => or(r['email']), flex: 3, kind: AdminCell.title),
                AdminColumn('Through', (r) => words(r['channel'])),
                AdminColumn('Problem', (r) => r['error'], flex: 3),
                AdminColumn('Status', (r) => AdminBadge.status(r['status']), width: 150, kind: AdminCell.status),
              ],
            ),
          ]),
        ),
      );
}

class _History extends ConsumerStatefulWidget {
  const _History({required this.email});
  final bool email;
  @override
  ConsumerState<_History> createState() => _HistoryState();
}

class _HistoryState extends ConsumerState<_History> with AdminScreen {
  static const _limit = 50;
  late String _channel = widget.email ? 'email' : 'in_app';
  String _status = '', _q = '';
  int _offset = 0;
  late final _sum = query(() => api.map('$_root/history/summary', {'days': 30}));
  late final _list =
      query(() => api.page('$_root/history', {'status': _status, 'q': _q, 'channel': _channel, 'limit': _limit, 'offset': _offset}));

  void _filter(VoidCallback change) => setState(() {
        change();
        _offset = 0;
        _list.reload();
      });

  @override
  Widget build(BuildContext context) {
    final s = asJson(asJson(_sum.data?['by_channel'])[_channel]);
    String? n(String k) => _sum.data == null ? null : fmtNum(asNum(s[k]));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      AdminStats([
        AdminStat('Delivered (30 days)', n('sent')),
        AdminStat('Waiting', n('queued')),
        AdminStat('Failed', n('failed'), hint: '${n('bounced') ?? none} came back', warn: asNum(s['failed']) > 0),
        AdminStat('Skipped', n('skipped'), hint: 'Not agreed, or unsubscribed'),
      ]),
      const SizedBox(height: 16),
      AdminFilters([
        AdminSearchBox(hint: 'Person or subject', onChanged: (v) => _filter(() => _q = v)),
        if (!widget.email)
          AdminSelect(
              label: 'Through', value: _channel, options: const {'in_app': 'In the app', 'push': 'Phone (push)'}, onChanged: (v) => _filter(() => _channel = v)),
        AdminSelect(
            label: 'Status',
            value: _status,
            options: const {
              '': 'Any status',
              'sent': 'Delivered',
              'queued': 'Waiting',
              'failed': 'Failed',
              'bounced': 'Came back',
              'skipped_no_consent': 'Skipped: not agreed',
              'skipped_unsubscribed': 'Skipped: unsubscribed',
            },
            onChanged: (v) => _filter(() => _status = v)),
      ]),
      AdminTable.paged(
        _list,
        limit: _limit,
        offset: _offset,
        onOffset: (o) {
          _offset = o;
          _list.reload();
        },
        empty: 'No deliveries found',
        columns: [
          AdminColumn('Person', (h) => AdminText(or(h['recipient'], '${h['id']}'.split('-').first), bold: true, lines: 1), flex: 3, kind: AdminCell.title),
          AdminColumn('Message', (h) => h['subject'], flex: 3),
          AdminColumn('Sent by', (h) => h['sender'], from: 960),
          AdminColumn('When', (h) => fmtDateTime(h['sent_at'] ?? h['queued_at']), from: 720),
          AdminColumn('Problem', (h) => h['error'], from: 860),
          AdminColumn('Status', (h) => AdminBadge.status(h['status']), width: 170, kind: AdminCell.status),
        ],
      ),
    ]);
  }
}

class _Templates extends ConsumerStatefulWidget {
  const _Templates();
  @override
  ConsumerState<_Templates> createState() => _TemplatesState();
}

class _TemplatesState extends ConsumerState<_Templates> with AdminScreen {
  late final _list = query(() => api.list('$_root/templates'));

  void _form([Json? t]) => ask(
        t == null ? 'New template' : 'Edit template',
        maxWidth: 560,
        fields: [
          AdminField('name', 'Name', initial: t?['name'], required: true),
          AdminField('subject', 'Subject', initial: t?['subject']),
          AdminField('category', 'Kind', type: AdminInput.select, initial: t?['category'], options: {
            for (final c in const ['announcement', 'promotional', 'warning', 'renewal_reminder', 'transactional']) c: words(c),
          }),
          AdminField('body', 'Message', type: AdminInput.multiline, initial: t?['body'], required: true, lines: 8),
        ],
        submit: 'Save template',
        done: 'Template saved',
        onSubmit: (v) {
          final body = {...v, 'channel': 'email', 'subject': '${v['subject']}'.isEmpty ? null : v['subject']};
          return t == null ? api.post('$_root/templates', body) : api.put('$_root/templates/${t['id']}', body);
        },
      );

  @override
  Widget build(BuildContext context) {
    final write = can('comms.send');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (write)
        Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Align(alignment: Alignment.centerRight, child: AdminButton('New template', icon: LucideIcons.plus, primary: true, onPressed: _form))),
      AdminTable.of(
        _list,
        empty: 'No templates yet',
        onTap: write ? _form : null,
        columns: [
          AdminColumn('Name', (t) => AdminText('${t['name']}', bold: true), kind: AdminCell.title),
          AdminColumn('Subject', (t) => t['subject'], flex: 3),
          AdminColumn('Kind', (t) => AdminBadge(words(t['category']), tone: RepsiBadgeVariant.info)),
          AdminColumn(
              '',
              (t) => write
                  ? Row(mainAxisSize: MainAxisSize.min, children: [
                      AdminButton('Edit', onPressed: () => _form(t)),
                      AdminMenu([
                        (
                          LucideIcons.trash2,
                          'Delete',
                          () => ask('Delete the template “${t['name']}”?',
                              submit: 'Delete', danger: true, done: 'Template deleted', onSubmit: (_) => api.delete('$_root/templates/${t['id']}')),
                          true
                        ),
                      ]),
                    ])
                  : null,
              width: 140,
              kind: AdminCell.actions),
        ],
      ),
    ]);
  }
}
