import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/api/api_client.dart';
import '../../../core/providers/api_provider.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../finance_tools/owner_tools_common.dart';
import 'gym_access_views.dart';
import 'records_kit.dart';
import '../../../shared/money.dart';

void _push(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

Future<Json> _get(ApiClient api, String path) async => Json.from((await api.get<dynamic>(path)).data as Map);

Future<bool> _sure(BuildContext context, String title, String text, String action) => confirmOwnerAction(context,
    title: title, content: Text(text), confirmLabel: action, destructive: true);

// ─── Machines ─────────────────────────────────────────────────────────

class MachinesAdminView extends StatelessWidget {
  const MachinesAdminView({super.key});

  static const _fields = [
    FieldSpec('name', 'Name', required: true, hint: 'Lat pulldown'),
    FieldSpec('category', 'Type', hint: 'Strength, cardio'),
    FieldSpec('brand', 'Brand'),
    FieldSpec('model', 'Model'),
    FieldSpec('muscle_group', 'Muscle group'),
    FieldSpec('status', 'Condition', kind: FieldKind.choice, options: {'operational': 'Working', 'maintenance': 'Under repair', 'out_of_order': 'Out of order'}),
    FieldSpec('last_serviced', 'Last serviced'),
    FieldSpec('instructions', 'How to use it', kind: FieldKind.lines),
  ];

  Future<void> _edit(BuildContext context, RecordActions run, [Json? m]) async {
    final known = _fields.firstWhere((f) => f.key == 'status').options;
    // A condition typed on an older screen stays selectable instead of being lost.
    final fields = [
      for (final f in _fields)
        if (f.key == 'status' && m != null && m['status'] != null && !known.containsKey(m['status']))
          FieldSpec('status', f.label, kind: FieldKind.choice, options: {m['status'] as String: words(m['status']), ...known})
        else
          f,
    ];
    final saved = await RecordForm.open(
      context,
      RecordForm(
        title: m == null ? 'Add a machine' : 'Edit machine',
        fields: fields,
        initial: m ?? const {'status': 'operational'},
        onSave: (v) async {
          final body = {...v}..removeWhere((_, x) => x == null);
          m == null ? await run.api.post<dynamic>('/machines/', data: body) : await run.api.put<dynamic>('/machines/${m['id']}', data: body);
        },
      ),
    );
    if (saved) await run.reload();
  }

  @override
  Widget build(BuildContext context) => RecordPage(
        title: 'Machines',
        empty: 'No machines yet. Add them so members can see how to use each one.',
        addLabel: 'Add machine',
        load: (api) async => jsonList((await api.get<dynamic>('/machines/')).data),
        onAdd: (c, run) => _edit(c, run),
        row: (c, m, run) => RecordRow(
          title: '${m['name']}',
          details: [m['brand'], m['model'], m['muscle_group']].where((x) => '${x ?? ''}'.isNotEmpty).join(', '),
          status: words(m['status']),
          tone: '${m['status']}'.toLowerCase() == 'operational' ? PillTone.success : PillTone.warning,
          onTap: () => _edit(c, run, m),
          menu: {
            'Edit': () => _edit(c, run, m),
            'Remove': () async {
              if (await _sure(c, 'Remove ${m['name']}?', 'Members no longer see this machine.', 'Remove')) {
                await run(() => run.api.delete<dynamic>('/machines/${m['id']}'), '${m['name']} removed');
              }
            },
          },
        ),
      );
}

// ─── Activity log ─────────────────────────────────────────────────────

class ActivityLogView extends StatefulWidget {
  const ActivityLogView({super.key});

  @override
  State<ActivityLogView> createState() => _ActivityLogViewState();
}

class _ActivityLogViewState extends State<ActivityLogView> {
  int _size = 50;

  @override
  Widget build(BuildContext context) => RecordPage(
        key: ValueKey(_size),
        title: 'Activity log',
        empty: 'Nothing recorded yet.',
        load: (api) async => jsonList(((await api.get<dynamic>('/audit-logs', queryParameters: {'page_size': _size})).data as Map)['items']),
        actions: (_, __) => [if (_size < 200) TextButton(onPressed: () => setState(() => _size = 200), child: const Text('Show more'))],
        row: (c, a, _) => RecordRow(
          title: words(a['action']),
          details: '${a['actor_name'] ?? 'Deleted account'}, ${when(a['created_at'])}',
          status: a['outcome'] == 'success' ? null : words(a['outcome']),
          tone: PillTone.error,
        ),
      );
}

// ─── Repsi support ────────────────────────────────────────────────────

class SupportTicketsView extends StatelessWidget {
  const SupportTicketsView({super.key});

  @override
  Widget build(BuildContext context) => RecordPage(
        title: 'Repsi support',
        empty: 'No requests yet. Ask us anything about Repsi.',
        addLabel: 'Ask for help',
        load: (api) async {
          final d = (await api.get<dynamic>('/support/tickets')).data;
          return jsonList(d is Map ? d['items'] : d);
        },
        onAdd: (c, run) async {
          final sent = await RecordForm.open(
            c,
            RecordForm(
              title: 'Ask for help',
              saveLabel: 'Send',
              initial: const {'category': 'technical', 'priority': 'normal'},
              fields: const [
                FieldSpec('subject', 'Subject', required: true),
                FieldSpec('category', 'About', kind: FieldKind.choice, options: {
                  'billing': 'Billing', 'technical': 'Something not working', 'account': 'My account',
                  'feature_request': 'A feature I need', 'data': 'My data', 'other': 'Something else',
                }),
                FieldSpec('priority', 'How urgent', kind: FieldKind.choice,
                    options: {'low': 'Not urgent', 'normal': 'Normal', 'high': 'Important', 'urgent': 'Urgent, we can\'t work'}),
                FieldSpec('message', 'What happened', kind: FieldKind.lines, required: true),
              ],
              onSave: (v) => run.api.post<dynamic>('/support/tickets', data: v),
            ),
          );
          if (sent) await run.reload();
        },
        row: (c, t, run) => RecordRow(
          title: '${t['subject']}',
          details: 'No. ${t['number']}, ${when(t['last_activity_at'] ?? t['created_at'])}',
          status: words(t['status']),
          tone: t['status'] == 'resolved' || t['status'] == 'closed' ? PillTone.success : PillTone.info,
          onTap: () async {
            await Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => _TicketView(id: '${t['id']}')));
            await run.reload();
          },
        ),
      );
}

class _TicketView extends StatelessWidget {
  const _TicketView({required this.id});
  final String id;

  @override
  Widget build(BuildContext context) {
    Json ticket = const {};
    return RecordPage(
      title: 'Support request',
      empty: 'No messages.',
      addLabel: 'Reply',
      load: (api) async => jsonList((ticket = await _get(api, '/support/tickets/$id'))['messages']),
      header: (c, _, run) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        child: OwnerSectionHeader('${ticket['subject']}',
            subtitle: words(ticket['status']),
            trailing: ticket['status'] == 'closed'
                ? null
                : TextButton(
                    onPressed: () => run(() => run.api.post<dynamic>('/support/tickets/$id/close'), 'Request closed'),
                    child: const Text('Close request'))),
      ),
      onAdd: (c, run) async {
        if (await RecordForm.open(
            c,
            RecordForm(
                title: 'Reply',
                saveLabel: 'Send',
                fields: const [FieldSpec('message', 'Message', kind: FieldKind.lines, required: true)],
                onSave: (v) => run.api.post<dynamic>('/support/tickets/$id/messages', data: v)))) {
          await run.reload();
        }
      },
      row: (_, m, __) => RecordRow(title: '${m['author'] ?? 'You'}', details: '${m['body']}\n${when(m['created_at'])}'),
    );
  }
}

// ─── Reported chats ───────────────────────────────────────────────────

class ChatReportsView extends StatelessWidget {
  const ChatReportsView({super.key});

  @override
  Widget build(BuildContext context) => RecordPage(
        title: 'Reported chats',
        empty: 'No reported chats.',
        load: (api) async => jsonList((await api.get<dynamic>('/chat/reports')).data),
        row: (c, r, run) => RecordRow(
          title: '${r['reporter_name'] ?? 'Someone'} reported ${r['reported_name'] ?? 'someone'}',
          details: '${words(r['reason'])}, ${when(r['created_at'])}',
          status: words(r['status']),
          tone: r['status'] == 'open' ? PillTone.warning : PillTone.neutral,
          onTap: () async {
            await Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => _ChatReportView(id: '${r['id']}')));
            await run.reload();
          },
        ),
      );
}

class _ChatReportView extends StatelessWidget {
  const _ChatReportView({required this.id});
  final String id;

  @override
  Widget build(BuildContext context) {
    Json report = const {};
    return RecordPage(
      title: 'Reported chat',
      empty: 'No messages to show.',
      addLabel: 'Update',
      load: (api) async => jsonList((report = await _get(api, '/chat/reports/$id'))['messages']),
      header: (c, _, __) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        child: OwnerPanel(
          child: Text([
            '${words(report['reason'])} (${words(report['status']).toLowerCase()})',
            if ('${report['details'] ?? ''}'.isNotEmpty) '${report['details']}',
            if ('${report['message_excerpt'] ?? ''}'.isNotEmpty) 'Reported message: ${report['message_excerpt']}',
            if ('${report['resolution_note'] ?? ''}'.isNotEmpty) 'Note: ${report['resolution_note']}',
          ].join('\n')),
        ),
      ),
      onAdd: (c, run) async {
        if (await RecordForm.open(
            c,
            RecordForm(
                title: 'Update report',
                initial: {'status': report['status']},
                fields: const [
                  FieldSpec('status', 'Status', kind: FieldKind.choice, required: true,
                      options: {'open': 'Open', 'reviewing': 'Reviewing', 'resolved': 'Resolved', 'dismissed': 'Dismissed'}),
                  FieldSpec('note', 'What you decided', kind: FieldKind.lines),
                ],
                onSave: (v) => run.api.patch<dynamic>('/chat/reports/$id', data: v)))) {
          await run.reload();
        }
      },
      row: (_, m, __) => RecordRow(title: words(m['sender_kind'] ?? m['sender_name']), details: '${m['body'] ?? m['content'] ?? ''}\n${when(m['created_at'])}'),
    );
  }
}

// ─── How members pay the gym ──────────────────────────────────────────

class MemberPaymentSettingsView extends ConsumerStatefulWidget {
  const MemberPaymentSettingsView({super.key});

  @override
  ConsumerState<MemberPaymentSettingsView> createState() => _MemberPaymentSettingsViewState();
}

class _MemberPaymentSettingsViewState extends ConsumerState<MemberPaymentSettingsView> {
  static const _groups = <(String, String, List<FieldSpec>)>[
    ('UPI', 'upi_enabled', [
      FieldSpec('upi_enabled', 'Accept UPI', kind: FieldKind.toggle),
      FieldSpec('upi_id', 'UPI ID', hint: 'yourgym@okaxis'),
      FieldSpec('upi_name', 'Name shown to members'),
      FieldSpec('upi_instructions', 'Note for members', kind: FieldKind.lines),
    ]),
    ('Mobile number', 'phone_enabled', [
      FieldSpec('phone_enabled', 'Accept payments to a mobile number', kind: FieldKind.toggle),
      FieldSpec('phone_number', 'Mobile number'),
      FieldSpec('phone_name', 'Name shown to members'),
    ]),
    ('Bank transfer', 'bank_enabled', [
      FieldSpec('bank_enabled', 'Accept bank transfer', kind: FieldKind.toggle),
      FieldSpec('bank_account_name', 'Account name'),
      FieldSpec('bank_name', 'Bank'),
      FieldSpec('bank_account_number', 'Account number'),
      FieldSpec('bank_ifsc', 'IFSC'),
      FieldSpec('bank_branch', 'Branch'),
      FieldSpec('bank_instructions', 'Note for members', kind: FieldKind.lines),
    ]),
    ('Note for all payments', '', [FieldSpec('general_notes', 'Note', kind: FieldKind.lines)]),
  ];

  @override
  Widget build(BuildContext context) => RecordPage(
        title: 'How members pay you',
        empty: '',
        load: (api) async {
          final s = await _get(api, '/payments/settings');
          return [for (final g in _groups) {'title': g.$1, 'on': g.$2.isEmpty ? null : s[g.$2] == true, 'fields': g.$3, 'settings': s}];
        },
        header: (c, items, run) {
          final s = items.first['settings'] as Json;
          final hasQr = s['qr_image_url'] != null;
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: OwnerListPanel(children: [
              RecordRow(
                title: 'Payment QR code',
                details: hasQr ? 'Members scan your own QR code.' : 'Add a picture of your UPI QR code.',
                status: s['qr_enabled'] == true ? 'On' : 'Off',
                tone: s['qr_enabled'] == true ? PillTone.success : PillTone.neutral,
                menu: {
                  hasQr ? 'Replace picture' : 'Add picture': () => run(() async {
                        final file = await pickUpload();
                        if (file != null) await run.api.post<dynamic>('/payments/settings/qr-code', data: FormData.fromMap({'file': file}));
                      }),
                  if (hasQr)
                    s['qr_enabled'] == true ? 'Turn off' : 'Turn on': () =>
                        run(() => run.api.put<dynamic>('/payments/settings', data: {'qr_enabled': s['qr_enabled'] != true})),
                  if (hasQr) 'Remove picture': () => run(() => run.api.delete<dynamic>('/payments/settings/qr-code'), 'QR code removed'),
                },
              ),
            ]),
          );
        },
        row: (c, g, run) => RecordRow(
          title: '${g['title']}',
          status: g['on'] == null ? null : (g['on'] == true ? 'On' : 'Off'),
          tone: g['on'] == true ? PillTone.success : PillTone.neutral,
          details: 'Tap to change',
          onTap: () async {
            if (await RecordForm.open(
                c,
                RecordForm(
                    title: '${g['title']}',
                    fields: g['fields'] as List<FieldSpec>,
                    initial: g['settings'] as Json,
                    onSave: (v) => run.api.put<dynamic>('/payments/settings', data: v)))) {
              await run.reload();
            }
          },
        ),
      );
}

// ─── Attendance history ───────────────────────────────────────────────

class AttendanceHistoryView extends StatefulWidget {
  const AttendanceHistoryView({super.key});

  @override
  State<AttendanceHistoryView> createState() => _AttendanceHistoryViewState();
}

class _AttendanceHistoryViewState extends State<AttendanceHistoryView> {
  DateTime _from = DateTime.now().subtract(const Duration(days: 7)), _to = DateTime.now();
  String _search = '';
  int _page = 1;

  Json get _range => {'date_from': isoDay(_from), 'date_to': isoDay(_to)};

  Future<void> _correct(BuildContext context, Json a, RecordActions run) async {
    DateTime? local(Object? v) => v == null ? null : DateTime.parse('$v'.contains(RegExp(r'Z|\+')) ? '$v' : '${v}Z').toLocal();
    String show(DateTime? d) => d == null ? '' : '${isoDay(d)} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    final saved = await RecordForm.open(
      context,
      RecordForm(
        title: 'Correct this visit',
        note: 'The first times stay in the record. Write times like 2026-12-20 18:30.',
        initial: {'in': show(local(a['check_in_time'])), 'out': show(local(a['check_out_time']))},
        fields: const [
          FieldSpec('in', 'Checked in', required: true),
          FieldSpec('out', 'Checked out'),
          FieldSpec('reason', 'Reason', required: true, hint: 'Forgot to check out'),
        ],
        onSave: (v) async {
          String? utc(Object? s) {
            if (s == null) return null;
            final d = DateTime.tryParse('$s');
            if (d == null) throw const FormatException();
            return d.toUtc().toIso8601String();
          }

          final body = {'reason': v['reason'], 'check_in_time': utc(v['in']), 'check_out_time': utc(v['out'])}..removeWhere((_, x) => x == null);
          await run.api.post<dynamic>('/attendance/${a['id']}/correct', data: body);
        },
      ),
    );
    if (saved) await run.reload();
  }

  @override
  Widget build(BuildContext context) => RecordPage(
        key: ValueKey('$_from$_to$_search$_page'),
        title: 'Attendance history',
        empty: 'No visits in these dates.',
        load: (api) async => jsonList(((await api.get<dynamic>('/attendance/history/page',
                queryParameters: {..._range, if (_search.isNotEmpty) 'search': _search, 'page': _page, 'page_size': 50}))
            .data as Map)['items']),
        actions: (c, run) => [
          TextButton(
              onPressed: () => downloadCsv(c, run.api, '/attendance/export-csv', 'attendance_${isoDay(_from)}_${isoDay(_to)}.csv', query: _range),
              child: const Text('Download')),
        ],
        header: (c, items, _) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: Column(children: [
            Row(children: [
              Expanded(child: DateField(label: 'From', value: _from, onChanged: (d) => setState(() { _from = d ?? _from; _page = 1; }))),
              const SizedBox(width: AppSpacing.md),
              Expanded(child: DateField(label: 'To', value: _to, onChanged: (d) => setState(() { _to = d ?? _to; _page = 1; }))),
            ]),
            const SizedBox(height: AppSpacing.md),
            TextFormField(
                initialValue: _search,
                decoration: const InputDecoration(labelText: 'Search by name'),
                textInputAction: TextInputAction.search,
                onFieldSubmitted: (v) => setState(() { _search = v.trim(); _page = 1; })),
            if (_page > 1 || items.length == 50)
              Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                if (_page > 1) TextButton(onPressed: () => setState(() => _page--), child: const Text('Newer')),
                if (items.length == 50) TextButton(onPressed: () => setState(() => _page++), child: const Text('Older')),
              ]),
          ]),
        ),
        row: (c, a, run) => RecordRow(
          title: '${a['person_name']}',
          details: '${when(a['check_in_time'])}${a['check_out_time'] == null ? '' : ' to ${when(a['check_out_time'])}'}',
          status: a['corrected_at'] != null ? 'Corrected' : (a['check_out_time'] == null ? 'Inside' : null),
          menu: {'Correct times': () => _correct(c, a, run)},
        ),
      );
}

// ─── Gym profile, opening hours and branches ──────────────────────────

class GymProfileView extends StatelessWidget {
  const GymProfileView({super.key});

  static const _days = {'mon': 'Monday', 'tue': 'Tuesday', 'wed': 'Wednesday', 'thu': 'Thursday', 'fri': 'Friday', 'sat': 'Saturday', 'sun': 'Sunday'};

  Future<void> _hours(BuildContext context, Json org, RecordActions run) async {
    final hours = Json.from((org['opening_hours'] as Map?) ?? const {});
    final initial = <String, dynamic>{'closed_dates': [for (final d in jsonList(org['closed_dates'])) '${d['date']} ${d['label'] ?? ''}'.trim()].join('\n')};
    for (final d in _days.keys) {
      final h = Json.from((hours[d] as Map?) ?? const {});
      initial[d] = h['closed'] == true ? 'closed' : '${h['open'] ?? '06:00'}-${h['close'] ?? '22:00'}';
    }
    final saved = await RecordForm.open(
      context,
      RecordForm(
        title: 'Opening hours',
        note: 'Write hours like 06:00-22:00, or closed.',
        initial: initial,
        fields: [
          for (final d in _days.entries) FieldSpec(d.key, d.value, required: true),
          const FieldSpec('closed_dates', 'Holidays, one per line', kind: FieldKind.lines, hint: '2027-01-14 Pongal'),
        ],
        onSave: (v) async {
          final out = <String, dynamic>{};
          for (final d in _days.entries) {
            final text = '${v[d.key]}'.toLowerCase().replaceAll(' ', '');
            final m = RegExp(r'^(\d{2}:\d{2})-(\d{2}:\d{2})$').firstMatch(text);
            if (text != 'closed' && m == null) throw _Problem('Check the hours for ${d.value}.');
            out[d.key] = {'closed': m == null, 'open': m?.group(1), 'close': m?.group(2)};
          }
          await run.api.put<dynamic>('/organization/preferences', data: {
            'timezone': org['timezone'] ?? 'Asia/Kolkata',
            'currency': org['currency'] ?? 'INR',
            if (org['locale'] != null) 'locale': org['locale'],
            'default_language': org['default_language'],
            'opening_hours': out,
            'closed_dates': [
              for (final line in '${v['closed_dates'] ?? ''}'.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty))
                {'date': line.split(' ').first, 'label': line.split(' ').skip(1).join(' ')},
            ],
          });
        },
      ),
    );
    if (saved) await run.reload();
  }

  /// Changes how amounts are shown and what new payments are recorded in. Past payments keep theirs.
  Future<void> _currency(BuildContext context, Json org, RecordActions run) async {
    final saved = await RecordForm.open(
      context,
      RecordForm(
        title: 'Currency',
        note: 'Your prices keep their numbers: 500 stays 500. Payments already recorded keep the currency they were paid in.',
        initial: {'currency': org['currency'] ?? 'INR'},
        fields: [
          FieldSpec('currency', 'Currency', required: true, kind: FieldKind.choice, options: {for (final (code, name) in Money.currencies) code: '$code, $name'}),
        ],
        onSave: (v) async {
          await run.api.put<dynamic>('/organization/preferences', data: {
            'timezone': org['timezone'] ?? 'Asia/Kolkata',
            'currency': v['currency'],
            if (org['locale'] != null) 'locale': org['locale'],
            'default_language': org['default_language'],
            'opening_hours': org['opening_hours'],
            'closed_dates': org['closed_dates'] ?? const [],
          });
          Money.use('${v['currency']}');
        },
      ),
    );
    if (saved) await run.reload();
  }

  @override
  Widget build(BuildContext context) => RecordPage(
        title: 'Logo, hours and branches',
        empty: 'No branches yet.',
        addLabel: 'Add branch',
        load: (api) async {
          final org = await _get(api, '/organization');
          final b = jsonList((await api.get<dynamic>('/branches', queryParameters: {'include_inactive': true})).data);
          return [{'org': org}, ...b];
        },
        onAdd: (c, run) => _branch(c, run),
        row: (c, x, run) {
          if (x['org'] case final Json org) {
            return Column(children: [
              RecordRow(title: 'Logo', details: org['logo_url'] == null ? 'No logo yet' : 'Shown to members and on receipts', menu: {
                org['logo_url'] == null ? 'Add logo' : 'Replace logo': () => run(() async {
                      final file = await pickUpload();
                      if (file != null) await run.api.post<dynamic>('/organization/logo', data: FormData.fromMap({'file': file}));
                    }),
                if (org['logo_url'] != null) 'Remove logo': () => run(() => run.api.delete<dynamic>('/organization/logo'), 'Logo removed'),
              }),
              RecordRow(title: 'Opening hours', details: 'Weekly hours and holidays', onTap: () => _hours(c, org, run)),
              RecordRow(title: 'Currency', details: 'Prices and payments show in ${org['currency'] ?? 'INR'}', onTap: () => _currency(c, org, run)),
            ]);
          }
          final active = x['is_active'] != false;
          return RecordRow(
            title: '${x['name']}',
            details: [x['city'], '${x['member_count'] ?? 0} members'].where((s) => '${s ?? ''}'.isNotEmpty).join(', '),
            status: x['is_primary'] == true ? 'Main branch' : (active ? 'Branch' : 'Closed'),
            onTap: () => _branch(c, run, x),
            menu: {
              'Edit': () => _branch(c, run, x),
              if (x['is_primary'] != true)
                active ? 'Close branch' : 'Open again': () =>
                    run(() => run.api.post<dynamic>('/branches/${x['id']}/${active ? 'deactivate' : 'activate'}'), active ? 'Branch closed' : 'Branch open again'),
            },
          );
        },
      );

  Future<void> _branch(BuildContext context, RecordActions run, [Json? b]) async {
    final saved = await RecordForm.open(
      context,
      RecordForm(
        title: b == null ? 'Add a branch' : 'Edit branch',
        initial: b ?? const {'country_code': 'IN'},
        fields: const [
          FieldSpec('name', 'Name', required: true),
          FieldSpec('address_line1', 'Address'),
          FieldSpec('address_line2', 'Area'),
          FieldSpec('city', 'City'),
          FieldSpec('state', 'State'),
          FieldSpec('postal_code', 'Postcode'),
          FieldSpec('phone', 'Phone'),
          FieldSpec('email', 'Email'),
          FieldSpec('is_primary', 'Main branch', kind: FieldKind.toggle),
        ],
        onSave: (v) async {
          // PUT replaces the branch, so fields without a box here go back unchanged.
          final body = {...v, for (final k in ['code', 'country_code', 'timezone', 'opening_hours']) k: b?[k]}..removeWhere((_, x) => x == null);
          b == null ? await run.api.post<dynamic>('/branches', data: {...body, 'country_code': 'IN'}) : await run.api.put<dynamic>('/branches/${b['id']}', data: body);
        },
      ),
    );
    if (saved) await run.reload();
  }
}

class _Problem implements Exception {
  _Problem(this.message);
  final String message;
}

// ─── Email invitations ────────────────────────────────────────────────

class InvitationsView extends StatelessWidget {
  const InvitationsView({super.key});

  @override
  Widget build(BuildContext context) => RecordPage(
        title: 'Email invitations',
        empty: 'No invitations yet. Invite a member, trainer or staff by email.',
        addLabel: 'Invite',
        load: (api) async => jsonList((await api.get<dynamic>('/invitations')).data),
        onAdd: (c, run) async {
          if (await RecordForm.open(
              c,
              RecordForm(
                  title: 'Invite by email',
                  saveLabel: 'Send invitation',
                  initial: const {'role': 'member'},
                  fields: const [
                    FieldSpec('name', 'Name', required: true),
                    FieldSpec('email', 'Email', required: true),
                    FieldSpec('phone', 'Mobile number'),
                    FieldSpec('role', 'Joins as', kind: FieldKind.choice, required: true, options: {'member': 'Member', 'trainer': 'Trainer', 'staff': 'Staff'}),
                    FieldSpec('specialization', 'Trainer speciality'),
                  ],
                  onSave: (v) => run.api.post<dynamic>('/invitations', data: {...v}..removeWhere((_, x) => x == null))))) {
            await run.reload();
          }
        },
        row: (c, i, run) {
          final open = '${i['status']}'.toLowerCase() == 'pending';
          return RecordRow(
            title: '${i['name']}',
            details: '${i['email']}, ${words(i['role']).toLowerCase()}',
            status: words(i['status']),
            tone: open ? PillTone.warning : PillTone.neutral,
            menu: {
              if ('${i['status']}'.toLowerCase() != 'accepted')
                'Send again': () => run(() => run.api.post<dynamic>('/invitations/${i['id']}/resend'), 'Invitation sent again'),
              if (open) 'Cancel invitation': () => run(() => run.api.post<dynamic>('/invitations/${i['id']}/revoke'), 'Invitation cancelled'),
            },
          );
        },
      );
}

// ─── Message delivery log ─────────────────────────────────────────────

class DeliveryLogView extends StatelessWidget {
  const DeliveryLogView({super.key});

  @override
  Widget build(BuildContext context) => RecordPage(
        title: 'Sent messages',
        empty: 'No messages sent yet.',
        load: (api) async => jsonList(((await api.get<dynamic>('/notification-deliveries', queryParameters: {'page_size': 50})).data as Map)['items']),
        row: (_, d, __) => RecordRow(
          title: '${d['recipient_name'] ?? d['destination'] ?? 'Member'}',
          details: '${words(d['event_type'])} by ${words(d['channel'])}, ${when(d['created_at'])}${d['error'] == null ? '' : '\n${d['error']}'}',
          status: words(d['status']),
          tone: d['status'] == 'failed' ? PillTone.error : PillTone.success,
        ),
      );
}

// ─── Diet plans ───────────────────────────────────────────────────────

class DietPlansView extends StatelessWidget {
  const DietPlansView({super.key});

  @override
  Widget build(BuildContext context) => RecordPage(
        title: 'Diet plans',
        empty: 'No diet plans yet. Build one, then give it to members.',
        addLabel: 'New diet plan',
        load: (api) async => jsonList((await api.get<dynamic>('/nutrition/plans', queryParameters: {'include_archived': true})).data),
        onAdd: (c, run) async {
          await Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => const DietPlanEditor()));
          await run.reload();
        },
        row: (c, p, run) {
          final active = p['status'] == 'active';
          Future<void> edit() async {
            await Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => DietPlanEditor(id: '${p['id']}', canEdit: p['can_edit'] == true)));
            await run.reload();
          }

          return RecordRow(
            title: '${p['name']}',
            details: [words(p['goal']), words(p['diet_type'])].where((s) => s.isNotEmpty).join(', '),
            status: active ? null : words(p['status']),
            onTap: edit,
            menu: {
              if (p['can_edit'] == true) 'Edit': edit,
              if (p['can_edit'] == true)
                active ? 'Archive' : 'Use again': () =>
                    run(() => run.api.post<dynamic>('/nutrition/plans/${p['id']}/status', data: {'status': active ? 'archived' : 'active'})),
            },
          );
        },
      );
}

class DietPlanEditor extends ConsumerStatefulWidget {
  const DietPlanEditor({super.key, this.id, this.canEdit = true});
  final String? id;
  final bool canEdit;

  @override
  ConsumerState<DietPlanEditor> createState() => _DietPlanEditorState();
}

class _DietPlanEditorState extends ConsumerState<DietPlanEditor> {
  Json? _plan;
  List<Json> _meals = [];
  Object? _error;
  bool _busy = false;

  static const _slots = {
    'early_morning': 'Early morning', 'breakfast': 'Breakfast', 'mid_morning': 'Mid-morning', 'lunch': 'Lunch',
    'evening': 'Evening', 'pre_workout': 'Before workout', 'post_workout': 'After workout', 'dinner': 'Dinner', 'bedtime': 'Bedtime',
  };
  static const _details = [
    FieldSpec('name', 'Plan name', required: true),
    FieldSpec('goal', 'Goal', hint: 'Fat loss'),
    FieldSpec('diet_type', 'Food type', kind: FieldKind.choice,
        options: {'vegetarian': 'Vegetarian', 'vegan': 'Vegan', 'eggetarian': 'Vegetarian with egg', 'non_vegetarian': 'Non-vegetarian'}),
    FieldSpec('calories_target', 'Calories a day', kind: FieldKind.number),
    FieldSpec('protein_target', 'Protein (g)', kind: FieldKind.number),
    FieldSpec('carbs_target', 'Carbs (g)', kind: FieldKind.number),
    FieldSpec('fat_target', 'Fat (g)', kind: FieldKind.number),
    FieldSpec('water_ml_target', 'Water (ml)', kind: FieldKind.number),
    FieldSpec('notes', 'Notes for the member', kind: FieldKind.lines),
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (widget.id == null) return setState(() => _plan = {});
    try {
      final p = await _get(ref.read(apiClientProvider), '/nutrition/plans/${widget.id}');
      final v = Json.from((p['current_version'] as Map?) ?? const {});
      if (mounted) {
        setState(() {
          _error = null;
          _plan = {for (final f in _details) f.key: p[f.key] ?? v[f.key]};
          _meals = [for (final m in jsonList(v['meals'])) {...m, 'items': jsonList(m['items'])}];
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _editDetails() async {
    await RecordForm.open(context, RecordForm(title: 'Plan details', saveLabel: 'Done', fields: _details, initial: _plan!, onSave: (v) async => _plan = v));
    if (mounted) setState(() {});
  }

  /// Foods are typed one per line: "Idli, 3 pieces, 180" (food, portion, calories).
  Future<void> _editMeal([int? at]) async {
    final m = at == null ? const <String, dynamic>{} : _meals[at];
    final old = jsonList(m['items']);
    String line(Json i) => [i['food'], i['portion'] ?? '', if (i['calories'] != null) '${i['calories']}'].join(', ').replaceAll(RegExp(r'[, ]+$'), '');
    final slot = m['slot'] as String?;
    await RecordForm.open(
      context,
      RecordForm(
        title: at == null ? 'Add a meal' : 'Edit meal',
        saveLabel: 'Done',
        note: 'One food per line: food, portion, calories. Example: Idli, 3 pieces, 180',
        initial: {...m, 'items': old.map(line).join('\n')},
        fields: [
          FieldSpec('slot', 'Meal', kind: FieldKind.choice, required: true, options: {..._slots, if (slot != null && !_slots.containsKey(slot)) slot: words(slot)}),
          const FieldSpec('time', 'Time', hint: '08:00'),
          const FieldSpec('title', 'Title'),
          const FieldSpec('items', 'Foods', kind: FieldKind.lines, required: true),
        ],
        onSave: (v) async {
          final items = <Json>[];
          for (final l in '${v['items']}'.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty)) {
            // An unchanged line keeps its protein, carbs and fat.
            final same = old.where((i) => line(i) == l).firstOrNull;
            final parts = l.split(',').map((x) => x.trim()).toList();
            final kcal = parts.length > 2 ? num.tryParse(parts.last) : null;
            items.add(same ??
                {
                  'food': parts.first,
                  if (parts.length > 1 && parts[1].isNotEmpty) 'portion': (kcal == null ? parts.skip(1) : parts.sublist(1, parts.length - 1)).join(', '),
                  if (kcal != null) 'calories': kcal,
                });
          }
          final meal = {...m, ...v, 'items': items};
          at == null ? _meals.add(meal) : _meals[at] = meal;
        },
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _save() async {
    if ('${_plan!['name'] ?? ''}'.isEmpty) return _editDetails();
    if (_meals.isEmpty) return showSnack(context, 'Add at least one meal.', error: true);
    setState(() => _busy = true);
    try {
      final api = ref.read(apiClientProvider);
      final body = {..._plan!, 'meals': _meals}..removeWhere((_, v) => v == null);
      widget.id == null ? await api.post<dynamic>('/nutrition/plans', data: body) : await api.put<dynamic>('/nutrition/plans/${widget.id}', data: body);
      if (!mounted) return;
      showSnack(context, '${_plan!['name']} saved');
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showSnack(context, errorText(e), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette, plan = _plan;
    return OwnerToolScaffold(
      title: widget.id == null ? 'New diet plan' : 'Diet plan',
      onRefresh: widget.id == null ? () async {} : _load,
      children: [
        if (_error != null) OwnerInlineError(message: errorText(_error!), onRetry: _load),
        if (plan == null && _error == null) const OwnerListSkeleton(),
        if (plan != null) ...[
          OwnerListPanel(children: [
            RecordRow(
              title: '${plan['name'] ?? 'Name and targets'}',
              details: [
                words(plan['goal']),
                if (plan['calories_target'] != null) '${formatCount(asDouble(plan['calories_target']))} calories a day',
                '${plan['notes'] ?? ''}',
              ].where((s) => s.isNotEmpty).join('\n'),
              onTap: widget.canEdit ? _editDetails : null,
            ),
            for (var i = 0; i < _meals.length; i++)
              RecordRow(
                title: [_slots[_meals[i]['slot']] ?? words(_meals[i]['slot']), _meals[i]['time']].where((s) => '${s ?? ''}'.isNotEmpty).join(', '),
                details: jsonList(_meals[i]['items']).map((f) => [f['food'], f['portion']].where((s) => '${s ?? ''}'.isNotEmpty).join(', ')).join('\n'),
                onTap: widget.canEdit ? () => _editMeal(i) : null,
                menu: widget.canEdit ? {'Remove meal': () => setState(() => _meals.removeAt(i))} : const {},
              ),
          ]),
          if (widget.canEdit) ...[
            const SizedBox(height: AppSpacing.md),
            RepsiButton(text: 'Add a meal', variant: RepsiButtonVariant.outline, isFullWidth: true, onPressed: () => _editMeal()),
            const SizedBox(height: AppSpacing.md),
            RepsiButton(text: 'Save plan', isFullWidth: true, isLoading: _busy, onPressed: _busy ? null : _save),
          ] else
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.md),
              child: Text('Only the business or the trainer who made this plan can change it.', style: AppTypography.bodySmall.copyWith(color: p.textSecondary)),
            ),
        ],
      ],
    );
  }
}

// ─── Entry page ───────────────────────────────────────────────────────

/// The less-used gym tools, one tap each.
class MoreGymToolsView extends StatelessWidget {
  const MoreGymToolsView({super.key});

  static const _pages = <(String, String, Widget)>[
    ('Renewals due', 'Who to remind, on WhatsApp', RenewalsDueView()),
    ('Check-in rules and devices', 'Closing time, QR code, fingerprint readers', CheckInRulesView()),
    ('Staff roles', 'Change a role, branches or access', StaffRolesView()),
    ('Add members from a file', 'Import a spreadsheet (CSV)', ImportMembersView()),
    ('Reports in plain words', 'A short summary of your numbers', ReportSummaryView()),
    ('Logo, hours and branches', 'Logo, opening hours, holidays', GymProfileView()),
    ('How members pay you', 'UPI, QR code, bank account', MemberPaymentSettingsView()),
    ('Diet plans', 'Build plans to give members', DietPlansView()),
    ('Attendance history', 'Search, correct and download visits', AttendanceHistoryView()),
    ('Machines', 'Equipment and how to use it', MachinesAdminView()),
    ('Email invitations', 'Invite, send again or cancel', InvitationsView()),
    ('Sent messages', 'Which reminders reached members', DeliveryLogView()),
    ('Reported chats', 'Review what members or trainers report', ChatReportsView()),
    ('Activity log', 'Who changed what, and when', ActivityLogView()),
    ('Repsi support', 'Ask us for help', SupportTicketsView()),
  ];

  @override
  Widget build(BuildContext context) => Consumer(
        builder: (context, ref, _) => OwnerToolScaffold(title: 'More tools', onRefresh: () async {}, children: [
          OwnerListPanel(children: [
            for (final (title, details, page) in _pages) RecordRow(title: title, details: details, onTap: () => _push(context, page)),
            RecordRow(title: 'Download members', details: 'All members as a spreadsheet', onTap: () => downloadCsv(context, ref.read(apiClientProvider), '/members/export-csv', 'members.csv')),
            RecordRow(title: 'Download collections', details: 'Payments of the last 30 days as a spreadsheet', onTap: () {
              final now = DateTime.now();
              downloadCsv(context, ref.read(apiClientProvider), '/payments/reports/collections', 'collections.csv',
                  query: {'start': isoDay(now.subtract(const Duration(days: 30))), 'end': isoDay(now), 'format': 'csv'});
            }),
            RecordRow(title: 'Freeze many memberships', details: 'For holidays or a closed week', onTap: () => _bulkFreeze(context, ref.read(apiClientProvider))),
          ]),
        ]),
      );

  Future<void> _bulkFreeze(BuildContext context, ApiClient api) async {
    Json result = const {};
    final done = await RecordForm.open(
      context,
      RecordForm(
        title: 'Freeze many memberships',
        saveLabel: 'Freeze memberships',
        note: 'Every active membership is paused for these days and ends that much later. Leave the section empty for all members.',
        fields: const [
          FieldSpec('start_date', 'First day', kind: FieldKind.date, required: true),
          FieldSpec('end_date', 'Last day', kind: FieldKind.date, required: true),
          FieldSpec('category', 'Member section', hint: 'hosteller'),
          FieldSpec('reason', 'Reason', required: true, hint: 'Semester break'),
        ],
        onSave: (v) async {
          if (!await _sure(context, 'Freeze memberships?', 'This changes the end date of every membership it covers.', 'Freeze')) throw _Problem('Nothing was changed.');
          result = Json.from((await api.post<dynamic>('/memberships/bulk-freeze', data: {...v}..removeWhere((_, x) => x == null))).data as Map);
        },
      ),
    );
    if (!done || !context.mounted) return;
    int count(Object? x) => x is List ? x.length : asInt(x);
    final failed = count(result['failed']);
    showSnack(context, '${count(result['frozen'])} memberships frozen${failed == 0 ? '' : ', $failed could not be'}');
  }
}
