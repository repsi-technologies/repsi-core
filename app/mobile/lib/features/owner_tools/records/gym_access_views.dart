import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/theme/app_spacing.dart';
import '../../ai/widgets/ai_report.dart';
import '../finance_tools/owner_tools_common.dart';
import 'records_kit.dart';

Json _map(Object? v) => Json.from(v as Map);

// ─── Check-in rules, QR code and fingerprint devices ──────────────────

class CheckInRulesView extends StatelessWidget {
  const CheckInRulesView({super.key});

  static const _fields = [
    FieldSpec('gym_closing_time', 'Closing time', hint: '22:00', required: true),
    FieldSpec('auto_checkout_enabled', 'Check members out automatically', kind: FieldKind.toggle, hint: 'After closing time or the longest visit'),
    FieldSpec('max_session_duration_minutes', 'Longest visit (minutes)', kind: FieldKind.number, required: true),
    FieldSpec('allow_member_manual_checkout', 'Members can check themselves out', kind: FieldKind.toggle),
    FieldSpec('allow_staff_manual_checkout', 'Staff can check members out', kind: FieldKind.toggle),
    FieldSpec('require_active_membership', 'Only members with an active plan can check in', kind: FieldKind.toggle),
    FieldSpec('block_on_overdue_invoice', 'Stop check-in when a payment is overdue', kind: FieldKind.toggle),
    FieldSpec('expiry_grace_days', 'Days allowed after a plan ends', kind: FieldKind.number, required: true),
    FieldSpec('max_visits_per_day', 'Visits a day (0 for no limit)', kind: FieldKind.number, required: true),
    FieldSpec('qr_rotation_interval_minutes', 'Change the QR code every (minutes, 0 for never)', kind: FieldKind.number, required: true),
  ];

  @override
  Widget build(BuildContext context) {
    Json settings = const {};
    Json qr = const {};
    return RecordPage(
      title: 'Check-in rules and devices',
      empty: 'No fingerprint devices. Add one if you use a fingerprint reader.',
      addLabel: 'Add device',
      load: (api) async {
        settings = _map((await api.get<dynamic>('/attendance/settings')).data);
        qr = _map((await api.get<dynamic>('/attendance/qr')).data);
        return [
          for (final d in jsonList((await api.get<dynamic>('/attendance/biometric/devices')).data))
            if (d['is_active'] != false) d,
        ];
      },
      header: (c, _, run) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.lg),
        child: OwnerListPanel(children: [
          RecordRow(
            title: 'Check-in rules',
            details: 'Closes at ${settings['gym_closing_time']}, visits up to ${settings['max_session_duration_minutes']} minutes',
            onTap: () async {
              if (await RecordForm.open(c,
                  RecordForm(title: 'Check-in rules', fields: _fields, initial: settings, onSave: (v) => run.api.put<dynamic>('/attendance/settings', data: v)))) {
                await run.reload();
              }
            },
          ),
          RecordRow(
            title: 'Check-in QR code',
            details: 'Make a new code if the old one was shared outside.',
            status: qr['is_active'] == true ? 'On' : 'Off',
            tone: qr['is_active'] == true ? PillTone.success : PillTone.neutral,
            menu: {
              qr['is_active'] == true ? 'Turn off' : 'Turn on': () =>
                  run(() => run.api.post<dynamic>('/attendance/qr/${qr['id']}/toggle', data: {'is_active': qr['is_active'] != true})),
              'Make a new code': () async {
                if (await confirmOwnerAction(c,
                    title: 'Make a new QR code?',
                    content: const Text('The printed code stops working. Print the new one.'),
                    confirmLabel: 'Make new code',
                    destructive: true)) {
                  await run(() => run.api.post<dynamic>('/attendance/qr/generate', data: const <String, dynamic>{}), 'New QR code ready');
                }
              },
            },
          ),
          RecordRow(
            title: 'Check out everyone who forgot',
            details: 'Closes visits past closing time or the longest visit.',
            onTap: () => run(() async {
              final n = asInt(_map((await run.api.post<dynamic>('/attendance/auto-checkout')).data)['auto_checked_out_sessions']);
              if (c.mounted) showSnack(c, n == 0 ? 'No open visits to close' : '$n visits closed');
            }),
          ),
        ]),
      ),
      onAdd: (c, run) async {
        String? token;
        final saved = await RecordForm.open(
          c,
          RecordForm(
            title: 'Add a fingerprint device',
            initial: const {'port': 4370, 'device_model': 'ZKTeco K40 Network Terminal', 'location_name': 'Main Reception Entrance'},
            fields: const [
              FieldSpec('device_name', 'Name', required: true, hint: 'Front door'),
              FieldSpec('device_serial', 'Serial number', required: true),
              FieldSpec('device_model', 'Model', required: true),
              FieldSpec('ip_address', 'IP address', hint: '192.168.1.201'),
              FieldSpec('port', 'Port', kind: FieldKind.number, required: true),
              FieldSpec('location_name', 'Where it is', required: true),
            ],
            onSave: (v) async {
              final r = _map((await run.api.post<dynamic>('/attendance/biometric/devices', data: v)).data);
              token = '${_map(r['device'])['device_token']}';
            },
          ),
        );
        if (!saved) return;
        if (c.mounted && token != null) {
          await showDialog<void>(
            context: c,
            builder: (d) => AlertDialog(
              title: const Text('Device key'),
              content: SelectableText('Enter this key in the device or its gateway. It is shown only once.\n\n$token'),
              actions: [TextButton(onPressed: () => Navigator.of(d).pop(), child: const Text('Done'))],
            ),
          );
        }
        await run.reload();
      },
      row: (c, d, run) => RecordRow(
        title: '${d['device_name']}',
        details: [d['device_model'], d['location_name'], d['ip_address']].where((x) => '${x ?? ''}'.isNotEmpty).join(', '),
        status: words(d['status']),
        tone: d['status'] == 'connected' ? PillTone.success : PillTone.warning,
        menu: {
          'Test connection': () => run(() async {
                final r = _map((await run.api.post<dynamic>('/attendance/biometric/devices/${d['id']}/test')).data);
                if (c.mounted) showSnack(c, '${r['message'] ?? words(r['status'])}');
              }),
          'Remove': () async {
            if (await confirmOwnerAction(c,
                title: 'Remove ${d['device_name']}?', content: const Text('It can no longer check members in.'), confirmLabel: 'Remove', destructive: true)) {
              await run(() => run.api.delete<dynamic>('/attendance/biometric/devices/${d['id']}'), 'Device removed');
            }
          },
        },
      ),
    );
  }
}

// ─── Renewals due ─────────────────────────────────────────────────────

class RenewalsDueView extends StatefulWidget {
  const RenewalsDueView({super.key});

  @override
  State<RenewalsDueView> createState() => _RenewalsDueViewState();
}

class _RenewalsDueViewState extends State<RenewalsDueView> {
  int _days = 7;

  @override
  Widget build(BuildContext context) => RecordPage(
        key: ValueKey(_days),
        title: 'Renewals due',
        empty: 'Nobody needs to renew in the next $_days days.',
        load: (api) async => jsonList((await api.get<dynamic>('/memberships/renewal-reminders', queryParameters: {'days': _days})).data),
        header: (_, __, run) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (final d in const [7, 15, 30])
              ChoiceChip(label: Text('$d days'), selected: _days == d, onSelected: (_) => setState(() => _days = d)),
            ActionChip(
                label: const Text('Update ended plans'),
                onPressed: () => run(() => run.api.post<dynamic>('/memberships/check-expiries'), 'Plans past their last day are marked expired')),
          ]),
        ),
        row: (c, m, _) {
          final left = asInt(m['days_remaining']);
          return RecordRow(
            title: '${m['member_name']}',
            details: '${m['plan_name']}, ${left < 0 ? 'ended' : 'ends'} ${when(m['expiry_date'])}\nTap to send a WhatsApp reminder',
            status: left < 0 ? 'Ended' : (left == 0 ? 'Today' : '$left days left'),
            tone: left < 0 ? PillTone.error : PillTone.warning,
            onTap: () async {
              final url = Uri.tryParse('${m['whatsapp_url']}');
              if (url == null || !await launchUrl(url, mode: LaunchMode.externalApplication, webOnlyWindowName: '_blank')) {
                if (c.mounted) showSnack(c, 'Could not open WhatsApp.', error: true);
              }
            },
          );
        },
      );
}

// ─── Add many members from a spreadsheet ──────────────────────────────

class ImportMembersView extends StatefulWidget {
  const ImportMembersView({super.key});

  @override
  State<ImportMembersView> createState() => _ImportMembersViewState();
}

class _ImportMembersViewState extends State<ImportMembersView> {
  List<Json> _rows = const [];

  @override
  Widget build(BuildContext context) => RecordPage(
        title: 'Add members from a file',
        empty: 'Choose a CSV file with the columns name, phone and email. People you already have are skipped.',
        addLabel: 'Choose file',
        load: (_) async => _rows,
        onAdd: (c, run) => run(() async {
          final file = await pickUpload(extensions: const ['csv']);
          if (file == null) return;
          final r = _map((await run.api.post<dynamic>('/members/import-csv', data: FormData.fromMap({'file': file}))).data);
          _rows = jsonList(r['details']);
          if (c.mounted) showSnack(c, '${asInt(r['imported'])} members added, ${asInt(r['duplicates'])} already there, ${asInt(r['errors'])} with problems');
        }),
        row: (_, m, __) => RecordRow(
          title: '${m['name'] ?? 'Row ${m['row']}'}',
          details: '${m['message'] ?? ''}',
          status: switch (m['status']) { 'imported' => 'Added', 'skipped' => 'Skipped', _ => 'Problem' },
          tone: switch (m['status']) { 'imported' => PillTone.success, 'skipped' => PillTone.neutral, _ => PillTone.error },
        ),
      );
}

// ─── Staff roles ──────────────────────────────────────────────────────

class StaffRolesView extends StatelessWidget {
  const StaffRolesView({super.key});

  @override
  Widget build(BuildContext context) {
    List<Json> branches = const [];
    return RecordPage(
      title: 'Staff roles',
      empty: 'No staff yet. Invite them by email or Repsi ID.',
      load: (api) async {
        branches = jsonList((await api.get<dynamic>('/branches')).data);
        return jsonList((await api.get<dynamic>('/team')).data);
      },
      row: (c, m, run) {
        final editable = m['is_self'] != true && m['role'] != 'OWNER';
        final mine = [for (final b in (m['branch_ids'] as List? ?? const [])) '$b'];
        return RecordRow(
          title: '${m['full_name']}',
          details: [m['email'], '${words('${m['role']}'.toLowerCase())}${m['is_self'] == true ? ' (you)' : ''}'].join('\n'),
          status: m['is_active'] == false ? 'Off' : null,
          onTap: !editable
              ? null
              : () async {
                  if (await RecordForm.open(
                      c,
                      RecordForm(
                        title: '${m['full_name']}',
                        initial: {'role': m['role'], 'is_active': m['is_active'] != false, for (final b in branches) 'b_${b['id']}': mine.contains('${b['id']}')},
                        note: branches.length > 1 ? 'Leave every branch off to allow all branches.' : null,
                        fields: [
                          const FieldSpec('role', 'Role', kind: FieldKind.choice, required: true,
                              options: {'ADMIN': 'Admin', 'MANAGER': 'Manager', 'STAFF': 'Staff', 'TRAINER': 'Trainer', 'USER': 'Member'}),
                          const FieldSpec('is_active', 'Can sign in here', kind: FieldKind.toggle),
                          if (branches.length > 1)
                            for (final b in branches) FieldSpec('b_${b['id']}', '${b['name']}', kind: FieldKind.toggle),
                        ],
                        onSave: (v) => run.api.patch<dynamic>('/team/${m['id']}', data: {
                          'role': v['role'],
                          'is_active': v['is_active'],
                          if (branches.length > 1) 'branch_ids': [for (final b in branches) if (v['b_${b['id']}'] == true) b['id']],
                        }),
                      ))) {
                    await run.reload();
                  }
                },
        );
      },
    );
  }
}

// ─── Who used a coupon ────────────────────────────────────────────────

class CouponUsesView extends StatelessWidget {
  const CouponUsesView({super.key, required this.couponId, required this.code});
  final String couponId;
  final String code;

  @override
  Widget build(BuildContext context) => RecordPage(
        title: 'Who used $code',
        empty: 'Nobody has used this code yet.',
        load: (api) async => jsonList((await api.get<dynamic>('/offers/coupons/$couponId/redemptions')).data),
        row: (_, r, __) => RecordRow(
          title: '${r['member_name']}',
          details: 'Paid ${formatCount(asDouble(r['final_price']))} instead of ${formatCount(asDouble(r['list_price']))}, ${when(r['redeemed_at'])}',
        ),
      );
}

// ─── Reports in plain words ───────────────────────────────────────────

class ReportSummaryView extends StatefulWidget {
  const ReportSummaryView({super.key});

  @override
  State<ReportSummaryView> createState() => _ReportSummaryViewState();
}

class _ReportSummaryViewState extends State<ReportSummaryView> {
  String _type = 'overview';

  @override
  Widget build(BuildContext context) {
    Json r = const {};
    return RecordPage(
      key: ValueKey(_type),
      title: 'Reports in plain words',
      empty: 'Not enough data yet.',
      load: (api) async {
        r = _map((await api.get<dynamic>('/ai/reports/$_type/summary')).data);
        return [
          for (final k in const ['highlights', 'actions'])
            for (final t in (r[k] as List? ?? const [])) {'text': t, 'kind': k},
        ];
      },
      // The choices stay on screen when a report cannot load.
      actions: (_, __) => [
        PopupMenuButton<String>(
          tooltip: 'Choose a report',
          onSelected: (v) => setState(() => _type = v),
          itemBuilder: (_) => [for (final t in const ['overview', 'revenue', 'attendance', 'memberships']) PopupMenuItem(value: t, child: Text(words(t)))],
        ),
      ],
      header: (_, __, ___) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          OwnerSectionHeader(words(_type), subtitle: '${r['summary'] ?? ''}'),
          if (r['summary'] != null)
            AiReportButton(
              feature: 'report_summary',
              answer: [
                '${r['summary']}',
                for (final k in const ['highlights', 'actions'])
                  for (final t in (r[k] as List? ?? const [])) '- $t',
              ].join('\n'),
            ),
        ]),
      ),
      row: (_, i, __) => RecordRow(title: '${i['text']}', status: i['kind'] == 'actions' ? 'To do' : null, tone: PillTone.info),
    );
  }
}
