import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/api/api_client.dart';
import '../../../core/api/api_error.dart';
import '../../members/providers/member_detail_provider.dart';
import '../finance_tools/owner_tools_common.dart';
import 'records_kit.dart';

void _push(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

/// Freeze, extend and cancel a member's memberships, plus their documents, measurements and fitness
/// assessments. The server decides what each role may do.
class MemberRecordsView extends ConsumerWidget {
  const MemberRecordsView({super.key, required this.memberId, required this.memberName});
  final String memberId;
  final String memberName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Future<void> change(RecordActions run, String title, String action, String path, List<FieldSpec> fields, {String? note}) async {
      final done = await RecordForm.open(
          context, RecordForm(title: title, saveLabel: action, fields: fields, note: note, onSave: (v) => run.api.post<dynamic>(path, data: v)));
      if (!done) return;
      ref.invalidate(memberDetailProvider(memberId));
      await run.reload();
    }

    return RecordPage(
      title: memberName,
      empty: 'No memberships yet. Use Renew on the member page to add one.',
      load: (api) async => [
        for (final m in jsonList((await api.get<dynamic>('/memberships/', queryParameters: {'member_id': memberId})).data))
          if (m['member_id'] == memberId) m,
      ],
      header: (c, _, run) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.lg),
        child: OwnerListPanel(children: [
          RecordRow(title: 'Documents', details: 'Waivers, ID proof, medical notes', onTap: () => _push(c, MemberDocumentsView(memberId: memberId))),
          RecordRow(title: 'Measurements', details: 'Weight, waist and more over time', onTap: () => _push(c, MemberMeasurementsView(memberId: memberId))),
          RecordRow(title: 'Fitness assessments', details: 'Goals, limits and notes', onTap: () => _push(c, MemberAssessmentsView(memberId: memberId))),
          RecordRow(
            title: 'Member status',
            details: 'Suspend, archive or make active again',
            onTap: () => change(run, 'Member status', 'Save', '/members/$memberId/status', const [
              FieldSpec('status', 'Status', kind: FieldKind.choice, required: true,
                  options: {'active': 'Active', 'suspended': 'Suspended', 'inactive': 'Not active', 'archived': 'Archived'}),
              FieldSpec('reason', 'Reason'),
            ]),
          ),
        ]),
      ),
      row: (c, m, run) {
        final status = '${m['effective_status'] ?? m['status']}'.toLowerCase();
        final over = status == 'cancelled' || status == 'expired';
        final path = '/memberships/${m['id']}';
        return RecordRow(
          title: '${m['plan_name'] ?? 'Membership'}',
          details: '${when(m['start_date'])} to ${when(m['end_date'])}',
          status: words(status),
          tone: status == 'active' ? PillTone.success : PillTone.neutral,
          menu: {
            if (!over && status != 'frozen')
              'Freeze': () => change(run, 'Freeze membership', 'Freeze', '$path/freeze', const [
                    FieldSpec('start_date', 'First day', kind: FieldKind.date, required: true),
                    FieldSpec('end_date', 'Last day', kind: FieldKind.date, required: true),
                    FieldSpec('reason', 'Reason'),
                  ], note: 'The membership ends that many days later.'),
            if (status == 'frozen')
              'End freeze now': () async {
                await run(() => run.api.post<dynamic>('$path/unfreeze'), 'Membership active again');
                ref.invalidate(memberDetailProvider(memberId));
              },
            if (status != 'cancelled')
              'Add free days': () => change(run, 'Add free days', 'Add days', '$path/extend', const [
                    FieldSpec('days', 'Days', kind: FieldKind.number, required: true),
                    FieldSpec('reason', 'Reason', required: true),
                  ]),
            if (!over)
              'Cancel membership': () => change(run, 'Cancel membership', 'Cancel membership', '$path/cancel', const [
                    FieldSpec('reason', 'Reason', required: true),
                  ], note: 'The member loses access. Payments already recorded stay. Refunds are made under Receipts & day close.'),
          },
        );
      },
    );
  }
}

/// Files kept about a member. Members see the shared ones with [mine] and confirm those that need it.
class MemberDocumentsView extends StatelessWidget {
  const MemberDocumentsView({super.key, required this.memberId, this.mine = false});

  /// Null with [mine]: the signed-in member's own record is looked up.
  final String? memberId;
  final bool mine;

  Future<String> _id(ApiClient api) async => memberId ?? '${((await api.get<dynamic>('/members/me')).data as Map)['id']}';

  @override
  Widget build(BuildContext context) {
    String id = memberId ?? '';
    return RecordPage(
      title: 'Documents',
      empty: mine ? 'Your gym has not shared any documents.' : 'No documents yet.',
      addLabel: 'Add document',
      load: (api) async => jsonList((await api.get<dynamic>('/members/${id = await _id(api)}/documents')).data),
      onAdd: mine
          ? null
          : (c, run) async {
              final file = await pickUpload(extensions: const ['pdf', 'jpg', 'jpeg', 'png', 'webp']);
              if (file == null || !c.mounted) return;
              if (await RecordForm.open(
                  c,
                  RecordForm(
                      title: 'Add document',
                      saveLabel: 'Upload',
                      note: file.filename,
                      initial: const {'category': 'waiver', 'visible_to_member': true},
                      fields: const [
                        FieldSpec('title', 'Title', required: true),
                        FieldSpec('category', 'Type', kind: FieldKind.choice, required: true,
                            options: {'agreement': 'Agreement', 'waiver': 'Waiver', 'id_proof': 'ID proof', 'medical': 'Medical', 'other': 'Other'}),
                        FieldSpec('visible_to_member', 'Member can see it', kind: FieldKind.toggle),
                        FieldSpec('requires_acknowledgement', 'Member must confirm they read it', kind: FieldKind.toggle),
                        FieldSpec('expires_on', 'Valid until', kind: FieldKind.date),
                      ],
                      // clone(): a failed upload uses up the file stream, and the user may try again.
                      onSave: (v) => run.api.post<dynamic>('/members/$id/documents',
                          data: FormData.fromMap({...v..removeWhere((_, x) => x == null), 'file': file.clone()}))))) {
                await run.reload();
              }
            },
      row: (c, d, run) {
        final waiting = d['requires_acknowledgement'] == true && d['acknowledged_at'] == null;
        Future<void> open() async {
          try {
            final bytes = await fetchBytes(run.api, '/members/$id/documents/${d['id']}/file');
            if (c.mounted) {
              await saveAndAnnounce(c, bytes, fileName: '${d['original_filename'] ?? d['title']}', mimeType: '${d['content_type']}');
            }
          } catch (e) {
            if (c.mounted) showSnack(c, errorText(e), error: true);
          }
        }

        return RecordRow(
          title: '${d['title']}',
          details: [words(d['category']), if (d['expires_on'] != null) 'valid until ${when(d['expires_on'])}', when(d['created_at'])].join(', '),
          status: waiting ? 'To confirm' : (d['acknowledged_at'] != null ? 'Confirmed by ${d['acknowledged_name']}' : null),
          tone: waiting ? PillTone.warning : PillTone.success,
          onTap: open,
          menu: {
            'Download': open,
            if (mine && waiting)
              'Confirm I read it': () async {
                if (await RecordForm.open(
                    c,
                    RecordForm(
                        title: '${d['title']}',
                        saveLabel: 'Confirm',
                        note: 'Type your full name to confirm that you read and agree to this document.',
                        fields: const [FieldSpec('full_name', 'Full name', required: true)],
                        onSave: (v) => run.api.post<dynamic>('/members/$id/documents/${d['id']}/acknowledge', data: {...v, 'agree': true})))) {
                  await run.reload();
                }
              },
            if (!mine) 'Archive': () => run(() => run.api.post<dynamic>('/members/$id/documents/${d['id']}/archive'), 'Document archived'),
          },
        );
      },
    );
  }
}

class MemberMeasurementsView extends StatelessWidget {
  const MemberMeasurementsView({super.key, required this.memberId});
  final String memberId;

  @override
  Widget build(BuildContext context) {
    final path = '/fitness/members/$memberId/measurements';
    List<Json> types = const [];
    String label(Object? key) => '${types.where((t) => t['key'] == key).firstOrNull?['label'] ?? words(key)}';
    return RecordPage(
      title: 'Measurements',
      empty: 'No measurements yet.',
      addLabel: 'Add measurements',
      load: (api) async {
        types = jsonList((await api.get<dynamic>('/fitness/measurement-types')).data);
        return jsonList((await api.get<dynamic>(path)).data);
      },
      onAdd: (c, run) async {
        if (await RecordForm.open(
            c,
            RecordForm(
                title: 'Add measurements',
                note: 'Fill in only what you measured.',
                initial: {'measured_on': isoDay(DateTime.now())},
                fields: [
                  const FieldSpec('measured_on', 'Day', kind: FieldKind.date, required: true),
                  for (final t in types) FieldSpec('m:${t['key']}', '${t['label']} (${t['unit']})', kind: FieldKind.number),
                  const FieldSpec('notes', 'Notes', kind: FieldKind.lines),
                ],
                onSave: (v) async {
                  final values = [for (final t in types) if (v['m:${t['key']}'] != null) {'metric': t['key'], 'value': v['m:${t['key']}']}];
                  if (values.isEmpty) throw ApiError(message: 'Fill in at least one measurement.');
                  await run.api.post<dynamic>(path, data: {'measured_on': v['measured_on'], 'values': values, 'notes': v['notes']});
                }))) {
          await run.reload();
        }
      },
      row: (_, m, run) => RecordRow(
        title: '${label(m['metric'])}: ${m['value']} ${m['unit']}',
        details: [when(m['measured_on']), if (m['notes'] != null) '${m['notes']}'].join('\n'),
        menu: {'Delete': () => run(() => run.api.delete<dynamic>('$path/${m['id']}'), 'Measurement deleted')},
      ),
    );
  }
}

class MemberAssessmentsView extends StatelessWidget {
  const MemberAssessmentsView({super.key, required this.memberId});
  final String memberId;

  @override
  Widget build(BuildContext context) {
    final path = '/fitness/members/$memberId/assessments';
    return RecordPage(
      title: 'Fitness assessments',
      empty: 'No assessments yet.',
      addLabel: 'New assessment',
      load: (api) async => jsonList((await api.get<dynamic>(path)).data),
      onAdd: (c, run) async {
        if (await RecordForm.open(
            c,
            RecordForm(
                title: 'New assessment',
                initial: {'assessed_on': isoDay(DateTime.now())},
                fields: const [
                  FieldSpec('assessed_on', 'Day', kind: FieldKind.date, required: true),
                  FieldSpec('goals', 'Goals', kind: FieldKind.lines),
                  FieldSpec('fitness_level', 'Level', kind: FieldKind.choice,
                      options: {'beginner': 'Beginner', 'intermediate': 'Intermediate', 'advanced': 'Advanced'}),
                  FieldSpec('limitations', 'Injuries or limits', kind: FieldKind.lines),
                  FieldSpec('resting_heart_rate', 'Resting heart rate', kind: FieldKind.number),
                  FieldSpec('summary', 'Summary for the member', kind: FieldKind.lines),
                  FieldSpec('private_notes', 'Private notes, staff only', kind: FieldKind.lines),
                ],
                onSave: (v) => run.api.post<dynamic>(path, data: v)))) {
          await run.reload();
        }
      },
      row: (_, a, __) => RecordRow(
        title: when(a['assessed_on']),
        status: words(a['fitness_level']),
        details: [
          for (final (k, l) in [('goals', 'Goals'), ('limitations', 'Limits'), ('resting_heart_rate', 'Resting heart rate'), ('summary', 'Summary'), ('private_notes', 'Private')])
            if ('${a[k] ?? ''}'.isNotEmpty) '$l: ${a[k]}',
          if (a['assessed_by_name'] != null) 'By ${a['assessed_by_name']}',
        ].join('\n'),
      ),
    );
  }
}
