import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../shared/widgets/repsi_bottom_sheet.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../../shared/widgets/repsi_empty_state.dart';
import '../../../shared/widgets/repsi_error_state.dart';
import '../../../shared/widgets/repsi_text_field.dart';
import '../trainers/owner_trainers_api.dart';
import '../trainers/owner_widgets.dart';
import 'owner_classes_api.dart';
import 'session_roster_view.dart';

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']; // API: 0 = Monday
final _time = DateFormat('h:mm a');
final _dayHeader = DateFormat('EEEE, d MMM');
final _shortDate = DateFormat('EEE, d MMM yyyy');
final _apiDate = DateFormat('yyyy-MM-dd');

String _dayLabel(DateTime d) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(d.year, d.month, d.day);
  final diff = day.difference(today).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Tomorrow';
  return _dayHeader.format(d);
}

/// Trainer id -> name, from the trainers list (empty while loading or on error).
Map<String, String> _trainerNames(WidgetRef ref) =>
    {for (final t in ref.watch(ownerTrainersProvider).valueOrNull ?? const <OwnerTrainer>[]) t.id: t.name};

/// Group classes: class types, the next 14 days of sessions, and each session's bookings.
/// Mirrors app/web/features/classes/classes-manager.tsx. Every permission is enforced by the API.
class OwnerClassesView extends ConsumerStatefulWidget {
  const OwnerClassesView({super.key});

  @override
  ConsumerState<OwnerClassesView> createState() => _OwnerClassesViewState();
}

class _OwnerClassesViewState extends ConsumerState<OwnerClassesView> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this)..addListener(_onTab);

  void _onTab() {
    if (!_tabs.indexIsChanging) setState(() {});
  }

  @override
  void dispose() {
    _tabs
      ..removeListener(_onTab)
      ..dispose();
    super.dispose();
  }

  void _refreshAll() {
    ref.invalidate(ownerClassTypesProvider);
    ref.invalidate(ownerUpcomingSessionsProvider);
  }

  Future<void> _editClass([GymClassType? gymClass]) async {
    final saved = await RepsiBottomSheet.show<bool>(
      context: context,
      title: gymClass == null ? 'New class' : 'Edit class',
      child: _ClassForm(initial: gymClass),
    );
    if (saved == true && mounted) {
      showOwnerSnack(context, gymClass == null ? 'Class created. Now schedule its sessions.' : 'Class saved.');
      ref.invalidate(ownerClassTypesProvider);
      if (gymClass != null) ref.invalidate(ownerUpcomingSessionsProvider);
    }
  }

  Future<void> _schedule(GymClassType gymClass) async {
    final created = await RepsiBottomSheet.show<int>(
      context: context,
      title: 'Schedule ${gymClass.name}',
      child: _ScheduleForm(gymClass: gymClass),
    );
    if (created != null && mounted) {
      showOwnerSnack(context, '$created ${created == 1 ? 'session' : 'sessions'} scheduled.');
      ref.invalidate(ownerUpcomingSessionsProvider);
      _tabs.animateTo(0);
    }
  }

  /// FAB on the schedule tab: choose which class to schedule.
  Future<void> _scheduleAny(List<GymClassType> classes) async {
    if (classes.isEmpty) return _editClass();
    if (classes.length == 1) return _schedule(classes.first);
    final picked = await RepsiBottomSheet.show<GymClassType>(
      context: context,
      title: 'Which class?',
      child: OwnerSheetBody(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final c in classes)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              leading: const _ClassIcon(),
              title: Text(c.name, style: AppTypography.body.copyWith(fontWeight: FontWeight.w600)),
              subtitle: Text('${c.category} · ${c.durationMinutes} min · ${c.capacity} places'),
              onTap: () => Navigator.pop(context, c),
            ),
        ]),
      ),
    );
    if (picked != null && mounted) await _schedule(picked);
  }

  Future<void> _openSession(GymClassSession s, String? trainerName) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => SessionRosterView(session: s, trainerName: trainerName),
    ));
    if (mounted) ref.invalidate(ownerUpcomingSessionsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final classes = ref.watch(ownerClassTypesProvider);
    final onSchedule = _tabs.index == 0;

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.background,
        surfaceTintColor: Colors.transparent,
        title: Text('Classes', style: AppTypography.heading.copyWith(color: palette.text)),
        bottom: TabBar(
          controller: _tabs,
          labelColor: AppColors.primary,
          unselectedLabelColor: palette.textMuted,
          indicatorColor: AppColors.primary,
          dividerColor: palette.border,
          labelStyle: AppTypography.labelLarge,
          tabs: const [Tab(text: 'Schedule'), Tab(text: 'Class types')],
        ),
      ),
      floatingActionButton: classes.hasValue
          ? FloatingActionButton.extended(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              onPressed: onSchedule ? () => _scheduleAny(classes.value!) : () => _editClass(),
              icon: Icon(onSchedule ? LucideIcons.calendarPlus : LucideIcons.plus, size: 20),
              label: Text(onSchedule ? 'Schedule' : 'New class'),
            )
          : null,
      body: TabBarView(
        controller: _tabs,
        children: [
          _ScheduleTab(
            onOpen: _openSession,
            onRefresh: _refreshAll,
            onGoToClasses: () => _tabs.animateTo(1),
            onNewClass: () => _editClass(),
          ),
          _ClassTypesTab(onEdit: _editClass, onSchedule: _schedule, onRefresh: _refreshAll),
        ],
      ),
    );
  }
}

class _ClassIcon extends StatelessWidget {
  const _ClassIcon();

  @override
  Widget build(BuildContext context) => Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(color: context.palette.primarySoft, borderRadius: BorderRadius.circular(12)),
        child: const Icon(LucideIcons.dumbbell, size: 18, color: AppColors.primary),
      );
}

// ─── Schedule tab ──────────────────────────────────────────────────────

class _ScheduleTab extends ConsumerWidget {
  const _ScheduleTab({required this.onOpen, required this.onRefresh, required this.onGoToClasses, required this.onNewClass});
  final void Function(GymClassSession, String?) onOpen;
  final VoidCallback onRefresh;
  final VoidCallback onGoToClasses;
  final VoidCallback onNewClass;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = ref.watch(ownerUpcomingSessionsProvider);
    final hasClasses = ref.watch(ownerClassTypesProvider).valueOrNull?.isNotEmpty ?? false;
    final trainers = _trainerNames(ref);

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () async {
        onRefresh();
        await ref.read(ownerUpcomingSessionsProvider.future);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: ownerListPadding(context),
        children: [
          sessions.when(
            skipLoadingOnRefresh: true,
            loading: () => const Column(children: [SizedBox(height: 12), OwnerListSkeleton(count: 5, height: 76)]),
            error: (e, _) => Padding(
              padding: const EdgeInsets.only(top: 48),
              child: RepsiErrorState(
                message: ownerErrorText(e, 'Could not load the schedule.'),
                onRetry: () => ref.invalidate(ownerUpcomingSessionsProvider),
              ),
            ),
            data: (list) {
              if (list.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.only(top: 48),
                  child: RepsiEmptyState(
                    icon: LucideIcons.calendar,
                    title: 'Nothing scheduled',
                    message: hasClasses
                        ? 'No sessions in the next 14 days. Open a class and tap Schedule to add some.'
                        : 'Create a class first, then schedule its sessions here.',
                    actionLabel: hasClasses ? 'Go to class types' : 'Create a class',
                    onAction: hasClasses ? onGoToClasses : onNewClass,
                  ),
                );
              }
              final groups = <String, List<GymClassSession>>{};
              for (final s in list) {
                groups.putIfAbsent(_dayLabel(s.startsAt), () => []).add(s);
              }
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                OwnerSectionHeader(
                  title: 'Next 14 days',
                  subtitle: '${list.length} ${list.length == 1 ? 'session' : 'sessions'} · tap one to see bookings',
                ),
                for (final entry in groups.entries) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 8, bottom: 8),
                    child: Text(entry.key.toUpperCase(),
                        style: AppTypography.caption.copyWith(
                            fontWeight: FontWeight.w700, letterSpacing: 0.6, color: context.palette.textMuted)),
                  ),
                  for (final s in entry.value)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _SessionTile(
                        session: s,
                        trainerName: trainers[s.trainerId],
                        onTap: () => onOpen(s, trainers[s.trainerId]),
                      ),
                    ),
                ],
              ]);
            },
          ),
        ],
      ),
    );
  }
}

class _SessionTile extends StatelessWidget {
  const _SessionTile({required this.session, required this.trainerName, required this.onTap});
  final GymClassSession session;
  final String? trainerName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = session;
    final full = s.capacity > 0 && s.booked >= s.capacity;
    final ratio = s.capacity == 0 ? 0.0 : (s.booked / s.capacity).clamp(0.0, 1.0);
    final details = [
      if ((s.room ?? '').isNotEmpty) s.room!,
      if (trainerName != null) trainerName!,
    ].join(' · ');
    return OwnerCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      child: Row(children: [
        Container(
          width: 72,
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(color: p.surfaceSubtle, borderRadius: BorderRadius.circular(12)),
          child: Column(children: [
            Text(_time.format(s.startsAt),
                style: AppTypography.bodySmall.copyWith(fontWeight: FontWeight.w700, color: p.text)),
            Text('${s.endsAt.difference(s.startsAt).inMinutes} min',
                style: AppTypography.caption.copyWith(fontSize: 11, color: p.textMuted)),
          ]),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.className,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.body.copyWith(fontWeight: FontWeight.w600, color: p.text)),
            if (details.isNotEmpty)
              Text(details,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.caption.copyWith(color: p.textMuted)),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 5,
                backgroundColor: p.surfaceSubtle,
                color: full ? p.warning : AppColors.primary,
              ),
            ),
          ]),
        ),
        const SizedBox(width: 12),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(LucideIcons.users, size: 14, color: p.textMuted),
            const SizedBox(width: 4),
            Text('${s.booked}/${s.capacity}',
                style: AppTypography.bodySmall.copyWith(
                    fontWeight: FontWeight.w700, color: p.text, fontFeatures: const [FontFeature.tabularFigures()])),
          ]),
          if (s.waitlisted > 0) ...[
            const SizedBox(height: 4),
            OwnerPill(label: '${s.waitlisted} waiting', tone: OwnerTone.warning),
          ] else if (full) ...[
            const SizedBox(height: 4),
            const OwnerPill(label: 'Full', tone: OwnerTone.warning),
          ],
        ]),
      ]),
    );
  }
}

// ─── Class types tab ───────────────────────────────────────────────────

class _ClassTypesTab extends ConsumerWidget {
  const _ClassTypesTab({required this.onEdit, required this.onSchedule, required this.onRefresh});
  final void Function([GymClassType?]) onEdit;
  final void Function(GymClassType) onSchedule;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final classes = ref.watch(ownerClassTypesProvider);
    final trainers = _trainerNames(ref);

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () async {
        onRefresh();
        await ref.read(ownerClassTypesProvider.future);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: ownerListPadding(context),
        children: [
          classes.when(
            skipLoadingOnRefresh: true,
            loading: () => const Column(children: [SizedBox(height: 12), OwnerListSkeleton(count: 4, height: 130)]),
            error: (e, _) => Padding(
              padding: const EdgeInsets.only(top: 48),
              child: RepsiErrorState(
                message: ownerErrorText(e, 'Could not load your classes.'),
                onRetry: () => ref.invalidate(ownerClassTypesProvider),
              ),
            ),
            data: (list) {
              if (list.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.only(top: 48),
                  child: RepsiEmptyState(
                    icon: LucideIcons.dumbbell,
                    title: 'No classes yet',
                    message: 'Create a class such as Morning HIIT or Yoga, then schedule its sessions so members can book.',
                    actionLabel: 'Create your first class',
                    onAction: () => onEdit(),
                  ),
                );
              }
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                OwnerSectionHeader(
                  title: 'Class types',
                  subtitle: '${list.length} ${list.length == 1 ? 'class' : 'classes'} members can book',
                ),
                OwnerCardGrid(children: [
                  for (final c in list)
                    _ClassCard(
                      gymClass: c,
                      trainerName: trainers[c.trainerId],
                      onEdit: () => onEdit(c),
                      onSchedule: () => onSchedule(c),
                    ),
                ]),
              ]);
            },
          ),
        ],
      ),
    );
  }
}

class _ClassCard extends StatelessWidget {
  const _ClassCard({required this.gymClass, required this.trainerName, required this.onEdit, required this.onSchedule});
  final GymClassType gymClass;
  final String? trainerName;
  final VoidCallback onEdit;
  final VoidCallback onSchedule;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final c = gymClass;
    final muted = AppTypography.caption.copyWith(color: p.textMuted);
    Widget fact(IconData icon, String text) => Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: p.textMuted),
          const SizedBox(width: 4),
          Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: muted)),
        ]);
    return OwnerCard(
      onTap: onEdit,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const _ClassIcon(),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.body.copyWith(fontWeight: FontWeight.w700, color: p.text)),
              if (c.category.isNotEmpty)
                Text(c.category,
                    style: AppTypography.caption.copyWith(color: AppColors.primary, fontWeight: FontWeight.w600)),
            ]),
          ),
          if (c.waitlistEnabled) const OwnerPill(label: 'Waitlist', tone: OwnerTone.info),
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 14, runSpacing: 6, children: [
          fact(LucideIcons.clock, '${c.durationMinutes} min'),
          fact(LucideIcons.users, '${c.capacity} places'),
          if ((c.room ?? '').isNotEmpty) fact(LucideIcons.mapPin, c.room!),
          fact(LucideIcons.userCheck, trainerName ?? 'No trainer'),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(
            child: RepsiButton(
              text: 'Schedule',
              size: RepsiButtonSize.small,
              leadingIcon: const Icon(LucideIcons.calendarPlus, size: 16, color: Colors.white),
              onPressed: onSchedule,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: RepsiButton(
              text: 'Edit',
              size: RepsiButtonSize.small,
              variant: RepsiButtonVariant.outline,
              leadingIcon: const Icon(LucideIcons.pencil, size: 16),
              onPressed: onEdit,
            ),
          ),
        ]),
      ]),
    );
  }
}

// ─── Forms ─────────────────────────────────────────────────────────────

String? _intIn(String? v, int min, int max, String what) {
  final n = int.tryParse((v ?? '').trim());
  if (n == null) return 'Enter $what';
  if (n < min || n > max) return 'Between $min and $max';
  return null;
}

/// Two fields side by side on wide sheets, stacked on narrow phones.
Widget _pair(BuildContext context, Widget a, Widget b) {
  if (MediaQuery.sizeOf(context).width < 400) return Column(children: [a, const SizedBox(height: 14), b]);
  return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Expanded(child: a),
    const SizedBox(width: 12),
    Expanded(child: b),
  ]);
}

Widget _trainerDropdown(WidgetRef ref, String? value, ValueChanged<String?> onChanged, {String label = 'Trainer'}) {
  final trainers = (ref.watch(ownerTrainersProvider).valueOrNull ?? const <OwnerTrainer>[])
      .where((t) => t.status == 'ACTIVE' || t.id == value)
      .toList();
  final known = value == null || trainers.any((t) => t.id == value);
  return DropdownButtonFormField<String?>(
    initialValue: known ? value : null,
    isExpanded: true,
    decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
    items: [
      const DropdownMenuItem<String?>(value: null, child: Text('No trainer')),
      for (final t in trainers) DropdownMenuItem<String?>(value: t.id, child: Text(t.name)),
    ],
    onChanged: onChanged,
  );
}

class _ClassForm extends ConsumerStatefulWidget {
  const _ClassForm({this.initial});
  final GymClassType? initial;

  @override
  ConsumerState<_ClassForm> createState() => _ClassFormState();
}

class _ClassFormState extends ConsumerState<_ClassForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.initial?.name);
  late final _category = TextEditingController(text: widget.initial?.category ?? 'Strength');
  late final _room = TextEditingController(text: widget.initial?.room);
  late final _capacity = TextEditingController(text: '${widget.initial?.capacity ?? 20}');
  late final _duration = TextEditingController(text: '${widget.initial?.durationMinutes ?? 60}');
  late final _openHours = TextEditingController(text: '${widget.initial?.bookingOpenHours ?? 168}');
  late final _cutoff = TextEditingController(text: '${widget.initial?.cancelCutoffHours ?? 2}');
  late final _description = TextEditingController(text: widget.initial?.description);
  late String? _trainerId = widget.initial?.trainerId;
  late bool _waitlist = widget.initial?.waitlistEnabled ?? true;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _category, _room, _capacity, _duration, _openHours, _cutoff, _description]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final isNew = widget.initial == null;
    final room = _room.text.trim();
    final description = _description.text.trim();
    final body = <String, dynamic>{
      'name': _name.text.trim(),
      'category': _category.text.trim().isEmpty ? 'General' : _category.text.trim(),
      'capacity': int.parse(_capacity.text.trim()),
      'duration_minutes': int.parse(_duration.text.trim()),
      'booking_open_hours': int.parse(_openHours.text.trim()),
      'cancel_cutoff_hours': int.parse(_cutoff.text.trim()),
      'waitlist_enabled': _waitlist,
      // Creating: leave unset fields to the server defaults. Editing: allow clearing them.
      if (!isNew || room.isNotEmpty) 'room': room.isEmpty ? null : room,
      if (!isNew || _trainerId != null) 'trainer_id': _trainerId,
      if (!isNew || description.isNotEmpty) 'description': description.isEmpty ? null : description,
    };
    try {
      final api = ref.read(ownerClassesApiProvider);
      isNew ? await api.createClass(body) : await api.updateClass(widget.initial!.id, body);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = ownerErrorText(e, 'Could not save the class.');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final digits = [FilteringTextInputFormatter.digitsOnly];
    return OwnerSheetBody(
      child: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          if (_error != null) OwnerFormError(_error!),
          RepsiTextField(
            controller: _name,
            label: 'Class name',
            hintText: 'e.g. Morning HIIT',
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            validator: (v) {
              final s = (v ?? '').trim();
              if (s.length < 2) return 'Give the class a name';
              return s.length > 150 ? 'Keep it under 150 characters' : null;
            },
          ),
          const SizedBox(height: 14),
          _pair(
            context,
            RepsiTextField(
              controller: _category,
              label: 'Category',
              hintText: 'e.g. Strength, Yoga',
              textCapitalization: TextCapitalization.words,
              validator: (v) => (v ?? '').trim().length > 50 ? 'Too long' : null,
            ),
            RepsiTextField(
              controller: _room,
              label: 'Room (optional)',
              hintText: 'e.g. Studio A',
              validator: (v) => (v ?? '').trim().length > 100 ? 'Too long' : null,
            ),
          ),
          const SizedBox(height: 14),
          _pair(
            context,
            RepsiTextField(
              controller: _capacity,
              label: 'Places',
              keyboardType: TextInputType.number,
              inputFormatters: digits,
              validator: (v) => _intIn(v, 1, 500, 'the number of places'),
            ),
            RepsiTextField(
              controller: _duration,
              label: 'Length (minutes)',
              keyboardType: TextInputType.number,
              inputFormatters: digits,
              validator: (v) => _intIn(v, 10, 480, 'a length'),
            ),
          ),
          const SizedBox(height: 14),
          _pair(
            context,
            RepsiTextField(
              controller: _openHours,
              label: 'Booking opens (hours before)',
              keyboardType: TextInputType.number,
              inputFormatters: digits,
              validator: (v) => _intIn(v, 1, 1440, 'hours'),
            ),
            RepsiTextField(
              controller: _cutoff,
              label: 'Late cancel within (hours)',
              keyboardType: TextInputType.number,
              inputFormatters: digits,
              validator: (v) => _intIn(v, 0, 72, 'hours'),
            ),
          ),
          const SizedBox(height: 14),
          _trainerDropdown(ref, _trainerId, (v) => setState(() => _trainerId = v), label: 'Default trainer'),
          const SizedBox(height: 6),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            value: _waitlist,
            activeTrackColor: AppColors.primary,
            onChanged: (v) => setState(() => _waitlist = v),
            title: Text('Keep a waitlist', style: AppTypography.body.copyWith(color: p.text)),
            subtitle: Text('When the class is full, members can join a waitlist and move up automatically.',
                style: AppTypography.caption.copyWith(color: p.textMuted)),
          ),
          const SizedBox(height: 6),
          RepsiTextField(
            controller: _description,
            label: 'Description (optional)',
            hintText: 'What members should expect or bring',
            maxLines: 3,
            minLines: 2,
            validator: (v) => (v ?? '').trim().length > 2000 ? 'Keep it under 2000 characters' : null,
          ),
          const SizedBox(height: 20),
          RepsiButton(
            text: widget.initial == null ? 'Create class' : 'Save changes',
            isFullWidth: true,
            isLoading: _saving,
            onPressed: _saving ? null : _save,
          ),
        ]),
      ),
    );
  }
}

/// One session, or a weekly series. Pops the number of sessions created.
class _ScheduleForm extends ConsumerStatefulWidget {
  const _ScheduleForm({required this.gymClass});
  final GymClassType gymClass;

  @override
  ConsumerState<_ScheduleForm> createState() => _ScheduleFormState();
}

class _ScheduleFormState extends ConsumerState<_ScheduleForm> {
  bool _weekly = false;
  late DateTime _date = DateUtils.dateOnly(DateTime.now()).add(const Duration(days: 1));
  late DateTime _until = DateUtils.dateOnly(DateTime.now()).add(const Duration(days: 28));
  TimeOfDay _time = const TimeOfDay(hour: 7, minute: 0);
  final Set<int> _days = {0, 2, 4};
  late String? _trainerId = widget.gymClass.trainerId;
  bool _saving = false;
  String? _error;

  String get _hhmm => '${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}';

  Future<void> _pickDate({required bool until}) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final first = until ? _date : today;
    final current = until ? _until : _date;
    final picked = await showDatePicker(
      context: context,
      initialDate: current.isBefore(first) ? first : current,
      firstDate: first,
      lastDate: today.add(const Duration(days: 366)),
    );
    if (picked == null) return;
    setState(() {
      if (until) {
        _until = picked;
      } else {
        _date = picked;
        if (_until.isBefore(picked)) _until = picked.add(const Duration(days: 28));
      }
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: _time);
    if (picked != null) setState(() => _time = picked);
  }

  String? _validate() {
    if (_weekly) {
      if (_days.isEmpty) return 'Pick at least one day of the week.';
      if (_until.isBefore(_date)) return 'The end date must be after the start date.';
      if (_until.difference(_date).inDays > 366) return 'A series can span at most a year.';
      return null;
    }
    final start = DateTime(_date.year, _date.month, _date.day, _time.hour, _time.minute);
    return start.isBefore(DateTime.now()) ? 'Pick a time in the future.' : null;
  }

  Future<void> _save() async {
    final problem = _validate();
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    // Naive date/time strings: the API reads them in the gym's own time zone.
    final body = <String, dynamic>{
      if (_weekly) ...{
        'weekdays': (_days.toList()..sort()),
        'start_time': _hhmm,
        'from_date': _apiDate.format(_date),
        'until_date': _apiDate.format(_until),
      } else
        'starts_at': '${_apiDate.format(_date)}T$_hhmm:00',
      if (_trainerId != null) 'trainer_id': _trainerId,
    };
    try {
      final n = await ref.read(ownerClassesApiProvider).createSessions(widget.gymClass.id, body);
      if (mounted) Navigator.pop(context, n);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = ownerErrorText(e, 'Could not schedule the session.');
      });
    }
  }

  Widget _pickerField({required String label, required String value, required IconData icon, required VoidCallback onTap}) {
    final p = context.palette;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          suffixIcon: Icon(icon, size: 18, color: p.textMuted),
        ),
        child: Text(value, style: AppTypography.body.copyWith(color: p.text)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return OwnerSheetBody(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (_error != null) OwnerFormError(_error!),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('One time'), icon: Icon(LucideIcons.calendar, size: 16)),
            ButtonSegment(value: true, label: Text('Every week'), icon: Icon(LucideIcons.repeat, size: 16)),
          ],
          selected: {_weekly},
          showSelectedIcon: false,
          onSelectionChanged: (v) => setState(() {
            _weekly = v.first;
            _error = null;
          }),
        ),
        const SizedBox(height: 16),
        _pair(
          context,
          _pickerField(
            label: _weekly ? 'Starting' : 'Date',
            value: _shortDate.format(_date),
            icon: LucideIcons.calendar,
            onTap: () => _pickDate(until: false),
          ),
          _pickerField(label: 'Start time', value: _time.format(context), icon: LucideIcons.clock, onTap: _pickTime),
        ),
        if (_weekly) ...[
          const SizedBox(height: 14),
          _pickerField(
            label: 'Until',
            value: _shortDate.format(_until),
            icon: LucideIcons.calendar,
            onTap: () => _pickDate(until: true),
          ),
          const SizedBox(height: 14),
          Text('On these days', style: AppTypography.labelMedium.copyWith(color: p.textSecondary)),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (var i = 0; i < _weekdays.length; i++)
              FilterChip(
                label: Text(_weekdays[i]),
                selected: _days.contains(i),
                showCheckmark: false,
                selectedColor: p.primarySoft,
                side: BorderSide(color: _days.contains(i) ? AppColors.primary : p.border),
                labelStyle: AppTypography.bodySmall.copyWith(
                  fontWeight: FontWeight.w600,
                  color: _days.contains(i) ? AppColors.primary : p.text,
                ),
                onSelected: (on) => setState(() => on ? _days.add(i) : _days.remove(i)),
              ),
          ]),
        ],
        const SizedBox(height: 14),
        _trainerDropdown(ref, _trainerId, (v) => setState(() => _trainerId = v)),
        const SizedBox(height: 10),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(LucideIcons.info, size: 14, color: p.textMuted),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Times are in your gym\'s time zone. Each session uses the class\'s ${widget.gymClass.durationMinutes} min '
              'length and ${widget.gymClass.capacity} places.',
              style: AppTypography.caption.copyWith(color: p.textMuted),
            ),
          ),
        ]),
        const SizedBox(height: 20),
        RepsiButton(
          text: _weekly ? 'Schedule series' : 'Schedule session',
          isFullWidth: true,
          isLoading: _saving,
          onPressed: _saving ? null : _save,
        ),
      ]),
    );
  }
}
