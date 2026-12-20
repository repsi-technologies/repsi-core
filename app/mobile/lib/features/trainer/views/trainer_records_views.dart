import 'package:flutter/material.dart';

import '../../../core/api/api_error.dart';
import '../../owner_tools/finance_tools/owner_tools_common.dart';
import '../../owner_tools/records/records_kit.dart';

/// A trainer's private notes about one client.
class ClientNotesView extends StatelessWidget {
  const ClientNotesView({super.key, required this.memberId, required this.memberName});
  final String memberId;
  final String memberName;

  @override
  Widget build(BuildContext context) => RecordPage(
        title: 'Notes on $memberName',
        empty: 'No notes yet.',
        addLabel: 'Add note',
        load: (api) async => jsonList((await api.get<dynamic>('/trainer/clients/$memberId/notes')).data),
        onAdd: (c, run) async {
          if (await RecordForm.open(
              c,
              RecordForm(
                  title: 'Add note',
                  fields: const [FieldSpec('content', 'Note', kind: FieldKind.lines, required: true)],
                  onSave: (v) => run.api.post<dynamic>('/trainer/clients/$memberId/notes', data: v)))) {
            await run.reload();
          }
        },
        row: (_, n, __) => RecordRow(title: '${n['content']}', details: when(n['created_at'])),
      );
}

/// One-to-one sessions with a client: plan, mark done or cancel.
class ClientSessionsView extends StatelessWidget {
  const ClientSessionsView({super.key, required this.memberId, required this.memberName});
  final String memberId;
  final String memberName;

  @override
  Widget build(BuildContext context) => RecordPage(
        title: 'Sessions with $memberName',
        empty: 'No sessions planned.',
        addLabel: 'Plan session',
        load: (api) async => jsonList((await api.get<dynamic>('/trainer/sessions', queryParameters: {'client_id': memberId})).data),
        onAdd: (c, run) async {
          if (await RecordForm.open(
              c,
              RecordForm(
                title: 'Plan a session',
                initial: const {'title': 'Personal training', 'time': '07:00', 'duration_minutes': 60},
                fields: const [
                  FieldSpec('title', 'Session', required: true),
                  FieldSpec('day', 'Day', kind: FieldKind.date, required: true),
                  FieldSpec('time', 'Start time', required: true, hint: '18:30'),
                  FieldSpec('duration_minutes', 'Minutes', kind: FieldKind.number, required: true),
                  FieldSpec('notes', 'Notes', kind: FieldKind.lines),
                ],
                onSave: (v) async {
                  final time = '${v['time']}'.padLeft(5, '0');
                  final at = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(time) ? DateTime.tryParse('${v['day']}T$time:00') : null;
                  if (at == null) throw ApiError(message: 'Write the start time like 18:30.');
                  await run.api.post<dynamic>('/trainer/sessions', data: {
                    'title': v['title'],
                    'client_id': memberId,
                    'scheduled_at': at.toUtc().toIso8601String(),
                    'duration_minutes': v['duration_minutes'],
                    'notes': v['notes'],
                  });
                },
              ))) {
            await run.reload();
          }
        },
        row: (_, s, run) {
          final status = '${s['status']}'.toUpperCase();
          Future<void> set(String to, String done) => run(() => run.api.patch<dynamic>('/trainer/sessions/${s['id']}', data: {'status': to}), done);
          return RecordRow(
            title: '${s['title']}',
            details: ['${when(s['scheduled_at'])}, ${s['duration_minutes']} minutes', '${s['notes'] ?? ''}'].where((x) => x.isNotEmpty).join('\n'),
            status: words(status.toLowerCase()),
            tone: status == 'COMPLETED' ? PillTone.success : PillTone.neutral,
            menu: status == 'SCHEDULED'
                ? {'Mark done': () => set('COMPLETED', 'Session done'), 'Cancel session': () => set('CANCELLED', 'Session cancelled')}
                : const {},
          );
        },
      );
}
