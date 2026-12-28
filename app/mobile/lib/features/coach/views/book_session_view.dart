import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/providers/api_provider.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/widgets/dash_widgets.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../../shared/widgets/repsi_text_field.dart';
import '../../nutrition/data/coaching_repository.dart';
import '../../owner_tools/finance_tools/owner_tools_common.dart' show SheetError, errorText, showSnack;
import '../coach_api.dart';

/// Books a session, or moves [session] to another time. Refreshes Today and the calendar.
Future<void> bookSession(BuildContext context, WidgetRef ref, {String? memberId, DateTime? day, CoachSession? session}) async {
  final l = context.l10n;
  final done = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => BookSessionView(memberId: memberId, day: day, session: session)));
  if (done != true) return;
  ref.invalidate(coachTodayProvider);
  ref.invalidate(coachSessionsProvider);
  if (context.mounted) showSnack(context, session == null ? l.coachBooked : l.coachMoved);
}

class BookSessionView extends ConsumerStatefulWidget {
  final String? memberId;
  final DateTime? day;
  final CoachSession? session;
  const BookSessionView({super.key, this.memberId, this.day, this.session});

  @override
  ConsumerState<BookSessionView> createState() => _BookSessionViewState();
}

class _BookSessionViewState extends ConsumerState<BookSessionView> {
  late String? _member = widget.session?.memberId ?? widget.memberId;
  late DateTime _at = widget.session?.startsAt ?? _start();
  late int _minutes = widget.session?.minutes ?? 60;
  late bool _online = widget.session?.online ?? false;
  final _title = TextEditingController();
  final _link = TextEditingController();
  final _place = TextEditingController();
  final _notes = TextEditingController();
  String? _error;
  bool _busy = false;

  DateTime _start() {
    final now = DateTime.now(), d = widget.day ?? now;
    final next = DateTime(d.year, d.month, d.day, now.hour + 1);
    return next.isAfter(now) ? next : DateTime(now.year, now.month, now.day, now.hour + 1);
  }

  @override
  void dispose() {
    for (final c in [_title, _link, _place, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final d = await showDatePicker(context: context, initialDate: _at.isBefore(now) ? now : _at, firstDate: now, lastDate: now.add(const Duration(days: 365)));
    if (d != null) setState(() => _at = DateTime(d.year, d.month, d.day, _at.hour, _at.minute));
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_at));
    if (t != null) setState(() => _at = DateTime(_at.year, _at.month, _at.day, t.hour, t.minute));
  }

  Future<void> _save(String? savedLink) async {
    final l = context.l10n;
    if (_member == null) return setState(() => _error = l.coachPickClient);
    if (!_at.isAfter(DateTime.now())) return setState(() => _error = l.coachPickFuture);
    setState(() { _busy = true; _error = null; });
    try {
      final api = ref.read(apiClientProvider);
      final at = _at.toUtc().toIso8601String();
      if (widget.session != null) {
        await api.post<dynamic>('/appointments/${widget.session!.id}/reschedule', data: {'starts_at': at, 'duration_minutes': _minutes});
      } else {
        final settings = await ref.read(coachSettingsProvider.future);
        final link = _link.text.trim();
        await api.post<dynamic>('/appointments', data: {
          'trainer_id': settings['trainer_id'],
          'member_id': _member,
          'starts_at': at,
          'duration_minutes': _minutes,
          'title': _title.text.trim().isEmpty ? l.coachDefaultTitle : _title.text.trim(),
          if (_notes.text.trim().isNotEmpty) 'notes': _notes.text.trim(),
          'online': _online,
          if (_online && link.isNotEmpty) 'meeting_link': link,
          if (!_online && _place.text.trim().isNotEmpty) 'location': _place.text.trim(),
        });
        // The first link a trainer types becomes the one used next time.
        if (_online && link.isNotEmpty && (savedLink ?? '').isEmpty) {
          await api.put<dynamic>('/coach/settings', data: {'default_meeting_link': link});
          ref.invalidate(coachSettingsProvider);
        }
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() { _busy = false; _error = errorText(e, l.errorGeneric); });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, p = context.palette;
    final clients = ref.watch(trainerClientsProvider).valueOrNull ?? const <Json>[];
    final savedLink = ref.watch(coachSettingsProvider).valueOrNull?['default_meeting_link'] as String?;
    final moving = widget.session != null;
    Widget pick(IconData icon, String text, VoidCallback onTap) => Expanded(
          child: DashCard(
            onTap: onTap,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
            child: Row(children: [
              Icon(icon, size: 18, color: p.primaryDark),
              const SizedBox(width: 10),
              Expanded(child: Text(text, style: AppTypography.bodySmall.copyWith(color: p.text, fontWeight: FontWeight.w700))),
            ]),
          ),
        );
    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
          backgroundColor: p.background, title: Text(moving ? l.coachMove : l.coachBook, style: AppTypography.heading.copyWith(color: p.text))),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), children: [
        if (!moving)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: DropdownButtonFormField<String>(
              initialValue: clients.any((c) => c['client_id'] == _member) ? _member : null,
              isExpanded: true,
              decoration: InputDecoration(labelText: l.coachClient),
              items: [for (final c in clients) DropdownMenuItem(value: '${c['client_id']}', child: Text('${c['name']}', overflow: TextOverflow.ellipsis))],
              onChanged: (v) => setState(() => _member = v),
            ),
          ),
        Row(children: [
          pick(LucideIcons.calendarDays, DateFormat.MMMEd(L10n.localeName).format(_at), _pickDay),
          const SizedBox(width: 10),
          pick(LucideIcons.clock3, DateFormat.jm(L10n.localeName).format(_at), _pickTime),
        ]),
        const SizedBox(height: 16),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final m in {30, 45, 60, 90, _minutes})
            ChoiceChip(label: Text(l.unitMinutes(m)), selected: _minutes == m, onSelected: (_) => setState(() => _minutes = m)),
        ]),
        if (!moving) ...[
          const SizedBox(height: 20),
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(value: false, label: Text(l.coachInPerson), icon: const Icon(LucideIcons.mapPin, size: 16)),
              ButtonSegment(value: true, label: Text(l.coachOnline), icon: const Icon(LucideIcons.video, size: 16)),
            ],
            selected: {_online},
            showSelectedIcon: false,
            onSelectionChanged: (v) => setState(() => _online = v.first),
          ),
          const SizedBox(height: 16),
          if (_online)
            RepsiTextField(
              key: const ValueKey('link'),
              label: l.coachMeetingLink,
              hintText: savedLink ?? 'https://meet.google.com/…',
              controller: _link,
              keyboardType: TextInputType.url,
            )
          else
            RepsiTextField(key: const ValueKey('place'), label: l.coachPlace, controller: _place),
          if (_online)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(savedLink == null ? l.coachLinkHint : l.coachLinkSaved, style: AppTypography.caption.copyWith(color: p.textSecondary)),
            ),
          const SizedBox(height: 16),
          RepsiTextField(label: l.coachSessionTitle, hintText: l.coachDefaultTitle, controller: _title),
          const SizedBox(height: 16),
          RepsiTextField(label: l.coachNotes, controller: _notes, minLines: 2, maxLines: 4),
        ],
        const SizedBox(height: 20),
        if (_error != null) Padding(padding: const EdgeInsets.only(bottom: AppSpacing.md), child: SheetError(_error!)),
        RepsiButton(text: moving ? l.coachMove : l.coachBook, isFullWidth: true, isLoading: _busy, onPressed: _busy ? null : () => _save(savedLink)),
      ]),
    );
  }
}
