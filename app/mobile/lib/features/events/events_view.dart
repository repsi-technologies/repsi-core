import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';
import '../../app/theme/repsi_palette.dart';
import '../../shared/widgets/repsi_avatar.dart';
import '../../shared/widgets/repsi_bottom_sheet.dart';
import '../../shared/widgets/repsi_button.dart';
import '../../shared/widgets/repsi_card.dart';
import '../../shared/widgets/repsi_empty_state.dart';
import '../../shared/widgets/repsi_skeleton.dart';
import '../../shared/widgets/repsi_text_field.dart';
import '../owner_tools/finance_tools/owner_tools_common.dart';
import 'events_api.dart';

String _when(GymEvent e) {
  final start = DateFormat('EEE d MMM, h:mm a').format(e.startsAt);
  if (e.endsAt == null) return start;
  final sameDay = DateUtils.isSameDay(e.startsAt, e.endsAt);
  return '$start – ${DateFormat(sameDay ? 'h:mm a' : 'EEE d MMM, h:mm a').format(e.endsAt!)}';
}

/// The gym's events. Staff ([manage]) create, edit, cancel and see who is coming; members say
/// whether they're coming. The API decides who may do what.
class EventsView extends ConsumerStatefulWidget {
  final bool manage;

  const EventsView({super.key, required this.manage});

  @override
  ConsumerState<EventsView> createState() => _EventsViewState();
}

class _EventsViewState extends ConsumerState<EventsView> {
  String _scope = 'upcoming';

  Future<void> _edit([GymEvent? event]) async {
    final saved = await RepsiBottomSheet.show<bool>(
      context: context,
      title: event == null ? 'New event' : 'Edit event',
      child: _EventForm(initial: event),
    );
    if (saved == true && mounted) showSnack(context, event == null ? 'Event created.' : 'Event saved.');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final events = ref.watch(gymEventsProvider(_scope));
    final canAdd = widget.manage && _scope == 'upcoming';
    return OwnerToolScaffold(
      title: 'Events',
      onRefresh: () async => ref.invalidate(gymEventsProvider(_scope)),
      floatingActionButton: widget.manage
          ? FloatingActionButton.extended(
              onPressed: _edit,
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded),
              label: const Text('New event'),
            )
          : null,
      children: [
        Wrap(spacing: AppSpacing.sm, children: [
          for (final (key, label) in const [('upcoming', 'Upcoming'), ('past', 'Past')])
            ChoiceChip(
              label: Text(label),
              selected: _scope == key,
              showCheckmark: false,
              selectedColor: AppColors.primary,
              backgroundColor: p.surface,
              side: BorderSide(color: _scope == key ? AppColors.primary : p.borderStrong),
              labelStyle: AppTypography.caption
                  .copyWith(color: _scope == key ? Colors.white : p.text, fontWeight: FontWeight.w600),
              onSelected: (_) => setState(() => _scope = key),
            ),
        ]),
        const SizedBox(height: AppSpacing.lg),
        ...events.when(
          loading: () => [
            for (var i = 0; i < 3; i++)
              const Padding(padding: EdgeInsets.only(bottom: AppSpacing.md), child: RepsiSkeleton(height: 132)),
          ],
          error: (e, _) => [Text(errorText(e), style: AppTypography.bodySmall.copyWith(color: p.textSecondary))],
          data: (list) => [
            if (list.isEmpty)
              RepsiEmptyState(
                icon: Icons.event_outlined,
                title: _scope == 'past' ? 'No past events' : 'No upcoming events',
                message: widget.manage
                    ? 'Plan an open day, a challenge or a workshop and members can say they\'re coming.'
                    : 'When your gym plans something, it shows up here.',
                actionLabel: canAdd ? 'New event' : null,
                onAction: canAdd ? _edit : null,
              ),
            for (final e in list)
              _EventCard(event: e, manage: widget.manage, past: _scope == 'past', onEdit: () => _edit(e)),
          ],
        ),
      ],
    );
  }
}

class _EventCard extends ConsumerStatefulWidget {
  final GymEvent event;
  final bool manage, past;
  final VoidCallback onEdit;

  const _EventCard({required this.event, required this.manage, required this.past, required this.onEdit});

  @override
  ConsumerState<_EventCard> createState() => _EventCardState();
}

class _EventCardState extends ConsumerState<_EventCard> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) showSnack(context, done);
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Cancel ${widget.event.title}?'),
        content: const Text('Everyone who said they\'re coming gets a notification.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep event')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Cancel event', style: TextStyle(color: ctx.palette.error)),
          ),
        ],
      ),
    );
    if (ok == true) await _run(() => ref.read(eventActionsProvider).cancel(widget.event.id), 'Event cancelled.');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final e = widget.event;
    final open = !widget.past && !e.cancelled;
    final places = e.capacity == null ? '${e.goingCount} going' : '${e.goingCount} of ${e.capacity} places taken';
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: RepsiCard(
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: 52,
            child: Column(children: [
              Text(DateFormat('MMM').format(e.startsAt),
                  style: AppTypography.caption.copyWith(color: p.primaryDark, fontWeight: FontWeight.w700)),
              Text('${e.startsAt.day}', style: AppTypography.display.copyWith(color: p.text, height: 1)),
            ]),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(e.title, style: AppTypography.sectionHeading.copyWith(color: p.text)),
              const SizedBox(height: 4),
              Text(_when(e), style: AppTypography.caption.copyWith(color: p.textSecondary)),
              if (e.location?.isNotEmpty == true)
                Text(e.location!, style: AppTypography.caption.copyWith(color: p.textSecondary)),
              if (e.description?.isNotEmpty == true) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(e.description!, style: AppTypography.bodySmall.copyWith(color: p.text)),
              ],
              const SizedBox(height: AppSpacing.sm),
              Text(e.cancelled ? 'Cancelled' : places,
                  style: AppTypography.caption.copyWith(color: e.cancelled ? p.error : p.text, fontWeight: FontWeight.w700)),
              if (widget.manage || open) ...[
                const SizedBox(height: AppSpacing.md),
                Wrap(spacing: AppSpacing.sm, runSpacing: AppSpacing.sm, children: [
                  if (widget.manage) ...[
                    RepsiButton(
                      text: 'Who\'s coming',
                      size: RepsiButtonSize.small,
                      variant: RepsiButtonVariant.secondary,
                      onPressed: () =>
                          RepsiBottomSheet.show<void>(context: context, title: e.title, child: _GuestList(eventId: e.id)),
                    ),
                    if (open) ...[
                      RepsiButton(
                        text: 'Edit',
                        size: RepsiButtonSize.small,
                        variant: RepsiButtonVariant.outline,
                        onPressed: widget.onEdit,
                      ),
                      RepsiButton(
                        text: 'Cancel event',
                        size: RepsiButtonSize.small,
                        variant: RepsiButtonVariant.ghost,
                        isLoading: _busy,
                        onPressed: _cancel,
                      ),
                    ],
                  ] else
                    RepsiButton(
                      text: e.going ? 'You\'re going' : (e.full ? 'Full' : 'I\'m coming'),
                      size: RepsiButtonSize.small,
                      variant: e.going ? RepsiButtonVariant.outline : RepsiButtonVariant.primary,
                      leadingIcon: e.going ? Icon(Icons.check_rounded, size: 16, color: p.success) : null,
                      isLoading: _busy,
                      onPressed: !e.going && e.full
                          ? null
                          : () => _run(() => ref.read(eventActionsProvider).rsvp(e.id, !e.going),
                              e.going ? 'You\'re no longer going.' : 'See you there.'),
                    ),
                ]),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}

class _GuestList extends ConsumerWidget {
  final String eventId;

  const _GuestList({required this.eventId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.5,
      child: ref.watch(eventGuestsProvider(eventId)).when(
            loading: () => const Center(child: CircularProgressIndicator(strokeWidth: 2)),
            error: (e, _) => Center(child: Text(errorText(e))),
            data: (guests) => guests.isEmpty
                ? Center(
                    child: Text('No one has said they\'re coming yet.',
                        style: AppTypography.bodySmall.copyWith(color: p.textSecondary)))
                : ListView(children: [
                    for (final g in guests)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: RepsiAvatar(name: g.name, imageUrl: g.avatarUrl, size: 44),
                        title: Text(g.name, style: AppTypography.labelLarge.copyWith(color: p.text)),
                        subtitle: g.phone == null
                            ? null
                            : Text(g.phone!, style: AppTypography.caption.copyWith(color: p.textSecondary)),
                      ),
                  ]),
          ),
    );
  }
}

class _EventForm extends ConsumerStatefulWidget {
  final GymEvent? initial;

  const _EventForm({this.initial});

  @override
  ConsumerState<_EventForm> createState() => _EventFormState();
}

class _EventFormState extends ConsumerState<_EventForm> {
  late final _title = TextEditingController(text: widget.initial?.title);
  late final _place = TextEditingController(text: widget.initial?.location);
  late final _about = TextEditingController(text: widget.initial?.description);
  late final _capacity = TextEditingController(text: widget.initial?.capacity?.toString());
  late DateTime _start = widget.initial?.startsAt ?? _nextSunday();
  late DateTime? _end = widget.initial?.endsAt;
  bool _notify = true, _busy = false;
  String? _error;

  static DateTime _nextSunday() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day + 7 - now.weekday % 7, 7);
  }

  @override
  void dispose() {
    for (final c in [_title, _place, _about, _capacity]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<DateTime?> _pick(DateTime from) async {
    final now = DateTime.now();
    final first = from.isBefore(now) ? from : now;
    final day = await showDatePicker(
        context: context, initialDate: from, firstDate: first, lastDate: now.add(const Duration(days: 730)));
    if (day == null || !mounted) return null;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(from));
    return time == null ? null : DateTime(day.year, day.month, day.day, time.hour, time.minute);
  }

  Future<void> _save() async {
    if (_title.text.trim().length < 2) return setState(() => _error = 'Give the event a name.');
    if (_end != null && !_end!.isAfter(_start)) {
      return setState(() => _error = 'The event has to end after it starts.');
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    String? orNull(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    try {
      await ref.read(eventActionsProvider).save(widget.initial?.id, {
        'title': _title.text.trim(),
        'description': orNull(_about),
        'location': orNull(_place),
        'starts_at': _start.toUtc().toIso8601String(),
        'ends_at': _end?.toUtc().toIso8601String(),
        'capacity': int.tryParse(_capacity.text.trim()),
        if (widget.initial == null) 'notify_members': _notify,
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = errorText(e);
        });
      }
    }
  }

  Widget _timeField(String label, DateTime? value, ValueChanged<DateTime> set) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(label, style: AppTypography.labelMedium.copyWith(color: context.palette.textSecondary)),
      const SizedBox(height: 6),
      RepsiButton(
        text: value == null ? 'Not set' : DateFormat('EEE d MMM, h:mm a').format(value),
        variant: RepsiButtonVariant.outline,
        isFullWidth: true,
        onPressed: () async {
          final picked = await _pick(value ?? _start.add(const Duration(hours: 2)));
          if (picked != null) setState(() => set(picked));
        },
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    const gap = SizedBox(height: AppSpacing.md);
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.75),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          RepsiTextField(
              label: 'Name',
              hintText: 'Sunday beach run',
              controller: _title,
              textCapitalization: TextCapitalization.sentences),
          gap,
          _timeField('Starts', _start, (v) => _start = v),
          gap,
          _timeField('Ends (optional)', _end, (v) => _end = v),
          gap,
          RepsiTextField(
              label: 'Place',
              hintText: 'Main floor',
              controller: _place,
              textCapitalization: TextCapitalization.sentences),
          gap,
          RepsiTextField(
            label: 'Places (leave empty for no limit)',
            hintText: '30',
            controller: _capacity,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          ),
          gap,
          RepsiTextField(
              label: 'Details',
              controller: _about,
              maxLines: 4,
              minLines: 3,
              textCapitalization: TextCapitalization.sentences),
          if (widget.initial == null)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _notify,
              onChanged: (v) => setState(() => _notify = v),
              title: Text('Tell members in the app', style: AppTypography.bodySmall.copyWith(color: p.text)),
            ),
          if (_error != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(_error!, style: AppTypography.caption.copyWith(color: p.error)),
          ],
          const SizedBox(height: AppSpacing.lg),
          RepsiButton(
              text: widget.initial == null ? 'Create event' : 'Save', isFullWidth: true, isLoading: _busy, onPressed: _save),
        ]),
      ),
    );
  }
}
