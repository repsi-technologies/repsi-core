import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../shared/widgets/repsi_avatar.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../../shared/widgets/repsi_empty_state.dart';
import '../../../shared/widgets/repsi_error_state.dart';
import '../trainers/owner_widgets.dart';
import 'owner_classes_api.dart';

final _when = DateFormat('EEE, d MMM · h:mm a');

(String, OwnerTone) _bookingLabel(GymClassBooking b) => switch (b.status) {
      'booked' => ('Booked', OwnerTone.info),
      'attended' => ('Checked in', OwnerTone.success),
      'waitlisted' => (b.waitlistPosition != null ? 'Waitlist #${b.waitlistPosition}' : 'Waitlist', OwnerTone.warning),
      'no_show' => ('No-show', OwnerTone.error),
      'cancelled' => (b.lateCancel ? 'Cancelled late' : 'Cancelled', OwnerTone.neutral),
      _ => (b.status, OwnerTone.neutral),
    };

/// Who is booked into one class session: book members, check them in, cancel bookings,
/// or cancel the whole session.
class SessionRosterView extends ConsumerStatefulWidget {
  const SessionRosterView({super.key, required this.session, this.trainerName});
  final GymClassSession session;
  final String? trainerName;

  @override
  ConsumerState<SessionRosterView> createState() => _SessionRosterViewState();
}

class _SessionRosterViewState extends ConsumerState<SessionRosterView> {
  final Set<String> _busy = {};
  bool _booking = false;

  GymClassSession get s => widget.session;
  bool get _open => s.status == 'scheduled';

  void _reload() => ref.invalidate(ownerSessionBookingsProvider(s.id));

  Future<void> _run(String key, Future<void> Function() action, String done, String failed) async {
    setState(() => _busy.add(key));
    try {
      await action();
      if (mounted) showOwnerSnack(context, done);
    } catch (e) {
      if (mounted) showOwnerSnack(context, ownerErrorText(e, failed), error: true);
    }
    if (!mounted) return;
    setState(() => _busy.remove(key));
    _reload();
  }

  Future<void> _book() async {
    final member = await pickGymMember(context, title: 'Book a member');
    if (member == null || !mounted) return;
    setState(() => _booking = true);
    try {
      final b = await ref.read(ownerClassesApiProvider).book(s.id, member.id);
      if (mounted) {
        showOwnerSnack(
          context,
          b.status == 'waitlisted'
              ? '${b.memberName} is on the waitlist${b.waitlistPosition != null ? ' (#${b.waitlistPosition})' : ''}.'
              : '${b.memberName} is booked.',
        );
      }
    } catch (e) {
      if (mounted) showOwnerSnack(context, ownerErrorText(e, 'Could not book this class.'), error: true);
    }
    if (!mounted) return;
    setState(() => _booking = false);
    _reload();
  }

  Future<void> _cancelBooking(GymClassBooking b) async {
    final ok = await confirmOwnerAction(
      context,
      title: 'Cancel ${b.memberName}\'s booking?',
      message: b.status == 'waitlisted'
          ? 'They are taken off the waitlist.'
          : 'Their place is freed up and the next person on the waitlist moves in.',
      confirmLabel: 'Cancel booking',
    );
    if (!ok || !mounted) return;
    await _run(b.id, () => ref.read(ownerClassesApiProvider).cancelBooking(b.id), 'Booking cancelled.',
        'Could not cancel the booking.');
  }

  Future<void> _cancelSession() async {
    final reason = await showDialog<String>(context: context, builder: (_) => const _CancelSessionDialog());
    if (reason == null || !mounted) return;
    setState(() => _busy.add('session'));
    try {
      await ref.read(ownerClassesApiProvider).cancelSession(s.id, reason);
      if (!mounted) return;
      showOwnerSnack(context, 'Session cancelled. Booked members are told.');
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy.remove('session'));
      showOwnerSnack(context, ownerErrorText(e, 'Could not cancel the session.'), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final bookings = ref.watch(ownerSessionBookingsProvider(s.id));

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.background,
        surfaceTintColor: Colors.transparent,
        title: Text(s.className, style: AppTypography.heading.copyWith(color: palette.text)),
        actions: [
          if (_open)
            PopupMenuButton<String>(
              tooltip: 'Session actions',
              icon: const Icon(LucideIcons.ellipsisVertical, size: 20),
              onSelected: (_) => _cancelSession(),
              itemBuilder: (_) => [
                PopupMenuItem(value: 'cancel', child: Text('Cancel session', style: TextStyle(color: palette.error))),
              ],
            ),
        ],
      ),
      floatingActionButton: _open
          ? FloatingActionButton.extended(
              onPressed: _booking ? null : _book,
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              icon: _booking
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(LucideIcons.userPlus, size: 20),
              label: const Text('Book a member'),
            )
          : null,
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => ref.refresh(ownerSessionBookingsProvider(s.id).future),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: ownerListPadding(context, maxWidth: 720),
          children: [
            _Header(session: s, trainerName: widget.trainerName, bookings: bookings.valueOrNull),
            const SizedBox(height: 8),
            bookings.when(
              skipLoadingOnRefresh: true,
              loading: () => const Padding(
                padding: EdgeInsets.only(top: 8),
                child: OwnerListSkeleton(count: 4, height: 64),
              ),
              error: (e, _) => Padding(
                padding: const EdgeInsets.only(top: 32),
                child: RepsiErrorState(message: ownerErrorText(e, 'Could not load bookings.'), onRetry: _reload),
              ),
              data: (rows) {
                final active = rows.where((b) => b.status != 'cancelled').toList();
                final cancelled = rows.where((b) => b.status == 'cancelled').toList();
                if (rows.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 32),
                    child: RepsiEmptyState(
                      icon: LucideIcons.users,
                      title: 'No bookings yet',
                      message: _open
                          ? 'Members can book from their app, or you can book someone in for them.'
                          : 'Nobody booked this session.',
                      actionLabel: _open ? 'Book a member' : null,
                      onAction: _open ? _book : null,
                    ),
                  );
                }
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  OwnerSectionHeader(title: 'Bookings', subtitle: '${active.length} active'),
                  if (active.isEmpty)
                    Text('Everyone who booked has cancelled.', style: AppTypography.caption.copyWith(color: palette.textMuted))
                  else
                    _BookingList(
                      rows: active,
                      busy: _busy,
                      open: _open,
                      onCheckIn: (b) => _run(b.id, () => ref.read(ownerClassesApiProvider).checkIn(b.id),
                          '${b.memberName} checked in.', 'Could not check in.'),
                      onCancel: _cancelBooking,
                    ),
                  if (cancelled.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    OwnerSectionHeader(title: 'Cancelled', subtitle: '${cancelled.length}'),
                    _BookingList(rows: cancelled, busy: _busy, open: false, onCheckIn: (_) {}, onCancel: (_) {}),
                  ],
                  if (_open) ...[
                    const SizedBox(height: 24),
                    RepsiButton(
                      text: 'Cancel this session',
                      variant: RepsiButtonVariant.ghost,
                      isFullWidth: true,
                      isLoading: _busy.contains('session'),
                      leadingIcon: Icon(LucideIcons.circleX, size: 16, color: palette.error),
                      onPressed: _busy.contains('session') ? null : _cancelSession,
                    ),
                  ],
                ]);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.session, required this.trainerName, required this.bookings});
  final GymClassSession session;
  final String? trainerName;
  final List<GymClassBooking>? bookings;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = session;
    // Live counts once bookings load; the list's numbers until then.
    final booked = bookings?.where((b) => b.status == 'booked' || b.status == 'attended').length ?? s.booked;
    final waiting = bookings?.where((b) => b.status == 'waitlisted').length ?? s.waitlisted;
    final checkedIn = bookings?.where((b) => b.status == 'attended').length;
    final muted = AppTypography.caption.copyWith(color: p.textMuted);
    Widget line(IconData icon, String text) => Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(children: [
            Icon(icon, size: 14, color: p.textMuted),
            const SizedBox(width: 6),
            Expanded(child: Text(text, style: muted)),
          ]),
        );
    return OwnerCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(_when.format(s.startsAt),
                style: AppTypography.body.copyWith(fontWeight: FontWeight.w700, color: p.text)),
          ),
          if (s.status == 'cancelled')
            const OwnerPill(label: 'Cancelled', tone: OwnerTone.error)
          else if (s.status == 'completed')
            const OwnerPill(label: 'Completed', tone: OwnerTone.neutral),
        ]),
        line(LucideIcons.clock, '${s.endsAt.difference(s.startsAt).inMinutes} min'),
        if ((s.room ?? '').isNotEmpty) line(LucideIcons.mapPin, s.room!),
        if (trainerName != null) line(LucideIcons.userCheck, trainerName!),
        const SizedBox(height: 14),
        Row(children: [
          _Count(value: '$booked/${s.capacity}', label: 'Booked'),
          _Count(value: '$waiting', label: 'Waiting'),
          if (checkedIn != null) _Count(value: '$checkedIn', label: 'Checked in'),
        ]),
      ]),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Expanded(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(value, style: AppTypography.headingMedium.copyWith(color: p.text)),
        Text(label, style: AppTypography.caption.copyWith(color: p.textMuted)),
      ]),
    );
  }
}

class _BookingList extends StatelessWidget {
  const _BookingList({
    required this.rows,
    required this.busy,
    required this.open,
    required this.onCheckIn,
    required this.onCancel,
  });
  final List<GymClassBooking> rows;
  final Set<String> busy;
  final bool open;
  final ValueChanged<GymClassBooking> onCheckIn;
  final ValueChanged<GymClassBooking> onCancel;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return OwnerCard(
      padding: EdgeInsets.zero,
      child: Column(children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) Divider(height: 1, color: p.borderLight),
          _BookingRow(
            booking: rows[i],
            busy: busy.contains(rows[i].id),
            open: open,
            onCheckIn: () => onCheckIn(rows[i]),
            onCancel: () => onCancel(rows[i]),
          ),
        ],
      ]),
    );
  }
}

class _BookingRow extends StatelessWidget {
  const _BookingRow({
    required this.booking,
    required this.busy,
    required this.open,
    required this.onCheckIn,
    required this.onCancel,
  });
  final GymClassBooking booking;
  final bool busy;
  final bool open;
  final VoidCallback onCheckIn;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final b = booking;
    final (label, tone) = _bookingLabel(b);
    final canCheckIn = b.status == 'booked';
    final canCancel = open && (b.status == 'booked' || b.status == 'waitlisted');
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
      child: Row(children: [
        RepsiAvatar(name: b.memberName, size: 36),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(b.memberName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.body.copyWith(fontWeight: FontWeight.w600, color: p.text)),
            const SizedBox(height: 4),
            OwnerPill(label: label, tone: tone),
          ]),
        ),
        if (busy)
          const Padding(
            padding: EdgeInsets.all(12),
            child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
          )
        else ...[
          if (canCheckIn)
            TextButton.icon(
              onPressed: onCheckIn,
              style: TextButton.styleFrom(foregroundColor: AppColors.primary),
              icon: const Icon(LucideIcons.circleCheck, size: 16),
              label: const Text('Check in'),
            ),
          if (canCancel)
            IconButton(
              tooltip: 'Cancel booking',
              onPressed: onCancel,
              icon: Icon(LucideIcons.x, size: 18, color: p.textMuted),
            )
          else
            const SizedBox(width: 8),
        ],
      ]),
    );
  }
}

/// Asks why the session is cancelled (3-255 characters, sent to booked members).
class _CancelSessionDialog extends StatefulWidget {
  const _CancelSessionDialog();

  @override
  State<_CancelSessionDialog> createState() => _CancelSessionDialogState();
}

class _CancelSessionDialogState extends State<_CancelSessionDialog> {
  final _form = GlobalKey<FormState>();
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Cancel this session?'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Form(
            key: _form,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Everyone booked or waiting is cancelled and told why. This can\'t be undone.'),
              const SizedBox(height: 16),
              TextFormField(
                controller: _reason,
                autofocus: true,
                maxLength: 255,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Reason',
                  hintText: 'e.g. Trainer is unwell',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => (v ?? '').trim().length < 3 ? 'Tell members why (at least 3 characters)' : null,
              ),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Keep it')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () {
              if (_form.currentState!.validate()) Navigator.pop(context, _reason.text.trim());
            },
            child: const Text('Cancel session'),
          ),
        ],
      );
}
