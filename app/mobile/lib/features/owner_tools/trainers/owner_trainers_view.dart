import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:go_router/go_router.dart';
import '../../../app/routes/route_names.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../shared/models/member_model.dart';
import '../../../shared/widgets/repsi_avatar.dart';
import '../../../shared/widgets/repsi_bottom_sheet.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../../shared/widgets/repsi_empty_state.dart';
import '../../../shared/widgets/repsi_error_state.dart';
import '../../../shared/widgets/repsi_search_field.dart';
import '../../../shared/widgets/repsi_text_field.dart';
import 'owner_trainers_api.dart';
import 'owner_widgets.dart';

final _money = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);

const _specializations = [
  'Strength & Conditioning',
  'Personal Training',
  'HIIT & Functional',
  'CrossFit',
  'Yoga & Mobility',
  'Rehabilitation',
  'General Fitness',
];

const _statuses = {'ACTIVE': 'Active', 'INACTIVE': 'Inactive', 'SUSPENDED': 'Suspended'};

String _statusLabel(String s) => switch (s) {
      'ACTIVE' => 'Active',
      'INACTIVE' => 'Inactive',
      'SUSPENDED' => 'Suspended',
      'INVITED' => 'Invited',
      _ => s.isEmpty ? 'Unknown' : '${s[0]}${s.substring(1).toLowerCase()}',
    };

OwnerTone _statusTone(String s) => switch (s) {
      'ACTIVE' => OwnerTone.success,
      'SUSPENDED' => OwnerTone.error,
      'INVITED' => OwnerTone.info,
      _ => OwnerTone.neutral,
    };

/// The gym's trainers and coaches: add, edit, remove, and assign members to a trainer.
/// Mirrors app/web/features/trainers/trainers-client.tsx. Every permission is enforced by the API.
class OwnerTrainersView extends ConsumerStatefulWidget {
  const OwnerTrainersView({super.key});

  @override
  ConsumerState<OwnerTrainersView> createState() => _OwnerTrainersViewState();
}

class _OwnerTrainersViewState extends ConsumerState<OwnerTrainersView> {
  String _search = '';

  Future<void> _openForm([OwnerTrainer? trainer]) async {
    final saved = await RepsiBottomSheet.show<bool>(
      context: context,
      title: trainer == null ? 'Add trainer' : 'Edit ${trainer.name}',
      child: _TrainerForm(trainer: trainer),
    );
    if (saved == true && mounted) {
      showOwnerSnack(context, trainer == null ? 'Trainer added.' : 'Changes saved.');
      ref.invalidate(ownerTrainersProvider);
    }
  }

  Future<void> _assign(OwnerTrainer trainer) async {
    final assigned = await RepsiBottomSheet.show<String>(
      context: context,
      title: 'Assign a member',
      child: _AssignForm(trainer: trainer),
    );
    if (assigned != null && mounted) {
      showOwnerSnack(context, '$assigned is now training with ${trainer.name}.');
      ref.invalidate(ownerTrainersProvider);
    }
  }

  Future<void> _remove(OwnerTrainer trainer) async {
    final ok = await confirmOwnerAction(
      context,
      title: 'Remove ${trainer.name}?',
      message: 'They lose access to your gym and their member assignments end. '
          'Past sessions and history are kept.',
      confirmLabel: 'Remove trainer',
    );
    if (!ok || !mounted) return;
    try {
      await ref.read(ownerTrainersApiProvider).remove(trainer.id);
      if (mounted) showOwnerSnack(context, '${trainer.name} was removed.');
    } catch (e) {
      if (mounted) showOwnerSnack(context, ownerErrorText(e, 'Could not remove the trainer.'), error: true);
    }
    ref.invalidate(ownerTrainersProvider);
  }

  bool _matches(OwnerTrainer t) {
    if (_search.isEmpty) return true;
    final q = _search.toLowerCase();
    return t.name.toLowerCase().contains(q) ||
        (t.specialization ?? '').toLowerCase().contains(q) ||
        t.phone.contains(q) ||
        (t.email ?? '').toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final trainers = ref.watch(ownerTrainersProvider);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.background,
        surfaceTintColor: Colors.transparent,
        title: Text('Trainers', style: AppTypography.heading.copyWith(color: palette.text)),
      ),
      floatingActionButton: trainers.valueOrNull?.isNotEmpty == true
          ? FloatingActionButton.extended(
              onPressed: () => context.push(RouteNames.addTrainer).then((_) => ref.invalidate(ownerTrainersProvider)),
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              icon: const Icon(LucideIcons.userPlus, size: 20),
              label: const Text('Add trainer'),
            )
          : null,
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => ref.refresh(ownerTrainersProvider.future),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: ownerListPadding(context),
          children: [
            trainers.when(
              skipLoadingOnRefresh: true,
              loading: () => const Column(children: [
                SizedBox(height: 8),
                OwnerListSkeleton(count: 1, height: 76),
                OwnerListSkeleton(count: 3, height: 150),
              ]),
              error: (e, _) => Padding(
                padding: const EdgeInsets.only(top: 48),
                child: RepsiErrorState(
                  message: ownerErrorText(e, 'Could not load your trainers.'),
                  onRetry: () => ref.invalidate(ownerTrainersProvider),
                ),
              ),
              data: (all) {
                if (all.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 48),
                    child: RepsiEmptyState(
                      icon: LucideIcons.dumbbell,
                      title: 'No trainers yet',
                      message: 'Add your coaches so you can assign members to them and schedule classes.',
                      actionLabel: 'Add your first trainer',
                      onAction: () => context.push(RouteNames.addTrainer).then((_) => ref.invalidate(ownerTrainersProvider)),
                    ),
                  );
                }
                final shown = all.where(_matches).toList();
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _Summary(trainers: all),
                  const SizedBox(height: 16),
                  RepsiSearchField(
                    hintText: 'Search by name, specialty or phone',
                    onChanged: (v) => setState(() => _search = v.trim()),
                    onClear: () => setState(() => _search = ''),
                  ),
                  OwnerSectionHeader(
                    title: 'Your team',
                    subtitle: _search.isEmpty ? '${all.length} ${all.length == 1 ? 'trainer' : 'trainers'}' : '${shown.length} found',
                  ),
                  if (shown.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 24),
                      child: RepsiEmptyState(
                        icon: LucideIcons.search,
                        title: 'No match',
                        message: 'Try another name, specialty or phone number.',
                      ),
                    )
                  else
                    OwnerCardGrid(children: [
                      for (final t in shown)
                        _TrainerCard(
                          trainer: t,
                          onEdit: () => _openForm(t),
                          onAssign: () => _assign(t),
                          onRemove: () => _remove(t),
                        ),
                    ]),
                ]);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.trainers});
  final List<OwnerTrainer> trainers;

  @override
  Widget build(BuildContext context) {
    final active = trainers.where((t) => t.status == 'ACTIVE').length;
    final clients = trainers.fold<int>(0, (sum, t) => sum + t.clientsCount);
    final today = trainers.fold<int>(0, (sum, t) => sum + t.todaySessions);
    return Row(children: [
      Expanded(child: _Stat(icon: LucideIcons.userCheck, label: 'Active', value: '$active / ${trainers.length}')),
      const SizedBox(width: 8),
      Expanded(child: _Stat(icon: LucideIcons.users, label: 'Members coached', value: '$clients')),
      const SizedBox(width: 8),
      Expanded(child: _Stat(icon: LucideIcons.calendar, label: 'Sessions today', value: '$today')),
    ]);
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return OwnerCard(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 18, color: AppColors.primary),
        const SizedBox(height: 8),
        Text(value, style: AppTypography.headingMedium.copyWith(color: p.text)),
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.caption.copyWith(color: p.textMuted)),
      ]),
    );
  }
}

class _TrainerCard extends StatelessWidget {
  const _TrainerCard({required this.trainer, required this.onEdit, required this.onAssign, required this.onRemove});
  final OwnerTrainer trainer;
  final VoidCallback onEdit;
  final VoidCallback onAssign;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = trainer;
    final muted = AppTypography.caption.copyWith(color: p.textMuted);
    return OwnerCard(
      onTap: onEdit,
      padding: const EdgeInsets.fromLTRB(16, 14, 4, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          RepsiAvatar(name: t.name, size: 48),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.body.copyWith(fontWeight: FontWeight.w700, color: p.text)),
              const SizedBox(height: 2),
              Text(t.specialization?.isNotEmpty == true ? t.specialization! : 'General Fitness',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.caption.copyWith(color: AppColors.primary, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              OwnerPill(label: _statusLabel(t.status), tone: _statusTone(t.status)),
            ]),
          ),
          PopupMenuButton<String>(
            tooltip: 'Trainer actions',
            icon: Icon(LucideIcons.ellipsisVertical, size: 20, color: p.textMuted),
            onSelected: (v) => switch (v) {
              'edit' => onEdit(),
              'assign' => onAssign(),
              _ => onRemove(),
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'edit', child: Text('Edit details')),
              const PopupMenuItem(value: 'assign', child: Text('Assign a member')),
              PopupMenuItem(value: 'remove', child: Text('Remove trainer', style: TextStyle(color: p.error))),
            ],
          ),
        ]),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: p.surfaceSubtle,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(LucideIcons.users, size: 14, color: AppColors.primary),
                const SizedBox(width: 6),
                Text('${t.clientsCount} ${t.clientsCount == 1 ? 'member' : 'members'}',
                    style: AppTypography.bodySmall.copyWith(fontWeight: FontWeight.w600, color: p.text)),
                const Spacer(),
                if (t.hourlyRate > 0) Text('${_money.format(t.hourlyRate)}/hr', style: muted),
              ]),
              if (t.phone.isNotEmpty) ...[
                const SizedBox(height: 6),
                Row(children: [
                  Icon(LucideIcons.phone, size: 14, color: p.textMuted),
                  const SizedBox(width: 6),
                  Expanded(child: Text(t.phone, style: muted)),
                ]),
              ],
              if ((t.email ?? '').isNotEmpty) ...[
                const SizedBox(height: 6),
                Row(children: [
                  Icon(LucideIcons.mail, size: 14, color: p.textMuted),
                  const SizedBox(width: 6),
                  Expanded(child: Text(t.email!, maxLines: 1, overflow: TextOverflow.ellipsis, style: muted)),
                ]),
              ],
            ]),
          ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: RepsiButton(
            text: 'Assign a member',
            variant: RepsiButtonVariant.outline,
            size: RepsiButtonSize.small,
            isFullWidth: true,
            leadingIcon: const Icon(LucideIcons.userPlus, size: 16),
            onPressed: t.status == 'ACTIVE' ? onAssign : null,
          ),
        ),
      ]),
    );
  }
}

/// Create (no [trainer]) or edit a trainer. Pops `true` once saved.
class _TrainerForm extends ConsumerStatefulWidget {
  const _TrainerForm({this.trainer});
  final OwnerTrainer? trainer;

  @override
  ConsumerState<_TrainerForm> createState() => _TrainerFormState();
}

class _TrainerFormState extends ConsumerState<_TrainerForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.trainer?.name);
  late final _phone = TextEditingController(text: widget.trainer?.phone);
  late final _email = TextEditingController(text: widget.trainer?.email);
  late final _rate = TextEditingController(
      text: (widget.trainer?.hourlyRate ?? 0) > 0 ? widget.trainer!.hourlyRate.toStringAsFixed(0) : '');
  late final _bio = TextEditingController(text: widget.trainer?.bio);
  late String _specialization = widget.trainer?.specialization?.isNotEmpty == true
      ? widget.trainer!.specialization!
      : _specializations.first;
  late String _status = _statuses.containsKey(widget.trainer?.status) ? widget.trainer!.status : 'ACTIVE';
  // Invited trainers show as Active in the picker; only send a status the owner actually changed.
  late final String _shownStatus = _status;
  bool _saving = false;
  String? _error;

  bool get _isEdit => widget.trainer != null;

  @override
  void dispose() {
    for (final c in [_name, _phone, _email, _rate, _bio]) {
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
    final api = ref.read(ownerTrainersApiProvider);
    final rate = double.tryParse(_rate.text.trim()) ?? 0;
    try {
      if (_isEdit) {
        await api.update(widget.trainer!.id, {
          'name': _name.text.trim(),
          'phone': _phone.text.trim(),
          if (_email.text.trim().isNotEmpty) 'email': _email.text.trim(),
          'specialization': _specialization,
          'hourly_rate': rate,
          'bio': _bio.text.trim().isEmpty ? null : _bio.text.trim(),
          if (_status != _shownStatus) 'status': _status,
        });
      } else {
        await api.create(
          name: _name.text.trim(),
          phone: _phone.text.trim(),
          email: _email.text.trim(),
          specialization: _specialization,
          hourlyRate: rate,
          bio: _bio.text.trim(),
        );
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = ownerErrorText(e, 'Could not save the trainer.');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final specs = [..._specializations, if (!_specializations.contains(_specialization)) _specialization];
    return OwnerSheetBody(
      child: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          if (!_isEdit)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text('They can sign in with this phone number or email to see their members and schedule.',
                  style: AppTypography.caption.copyWith(color: p.textMuted)),
            ),
          if (_error != null) OwnerFormError(_error!),
          RepsiTextField(
            controller: _name,
            label: 'Full name',
            hintText: 'e.g. Vikram Rathore',
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            validator: (v) => (v ?? '').trim().length < 2 ? 'Enter the trainer\'s name' : null,
          ),
          const SizedBox(height: 14),
          RepsiTextField(
            controller: _phone,
            label: 'Mobile number',
            hintText: '+91 98450 12345',
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9+ \-]'))],
            validator: (v) {
              final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
              if (digits.isEmpty) return 'Enter a mobile number';
              if (digits.length < 7 || digits.length > 15) return 'That number looks wrong';
              return null;
            },
          ),
          const SizedBox(height: 14),
          RepsiTextField(
            controller: _email,
            label: 'Email (optional)',
            hintText: 'trainer@example.com',
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            validator: (v) {
              final s = (v ?? '').trim();
              if (s.isEmpty) return null;
              return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s) ? null : 'Enter a valid email';
            },
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            initialValue: _specialization,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Specialty', border: OutlineInputBorder()),
            items: [for (final s in specs) DropdownMenuItem(value: s, child: Text(s))],
            onChanged: (v) => setState(() => _specialization = v ?? _specialization),
          ),
          const SizedBox(height: 14),
          RepsiTextField(
            controller: _rate,
            label: 'Personal training rate per hour (optional)',
            hintText: 'e.g. 800',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
            prefixIcon: const Padding(padding: EdgeInsets.all(14), child: Text('₹')),
            validator: (v) {
              final s = (v ?? '').trim();
              if (s.isEmpty) return null;
              final n = double.tryParse(s);
              return n == null || n < 0 || n > 1000000 ? 'Enter a valid amount' : null;
            },
          ),
          if (_isEdit) ...[
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: _status,
              decoration: const InputDecoration(labelText: 'Status', border: OutlineInputBorder()),
              items: [for (final e in _statuses.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
              onChanged: (v) => setState(() => _status = v ?? _status),
            ),
            if (_status != 'ACTIVE')
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('Their member assignments are paused while they are not active.',
                    style: AppTypography.caption.copyWith(color: p.warningDark)),
              ),
          ],
          const SizedBox(height: 14),
          RepsiTextField(
            controller: _bio,
            label: 'Bio and certifications (optional)',
            hintText: 'e.g. ACE certified, 5 years of strength coaching',
            maxLines: 3,
            minLines: 2,
          ),
          const SizedBox(height: 20),
          RepsiButton(
            text: _isEdit ? 'Save changes' : 'Add trainer',
            isFullWidth: true,
            isLoading: _saving,
            onPressed: _saving ? null : _save,
          ),
        ]),
      ),
    );
  }
}

/// Pick a member and assign them to [trainer]. Pops the member's name once assigned.
class _AssignForm extends ConsumerStatefulWidget {
  const _AssignForm({required this.trainer});
  final OwnerTrainer trainer;

  @override
  ConsumerState<_AssignForm> createState() => _AssignFormState();
}

class _AssignFormState extends ConsumerState<_AssignForm> {
  final _notes = TextEditingController();
  MemberModel? _member;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final m = await pickGymMember(context);
    if (m != null && mounted) setState(() => _member = m);
  }

  Future<void> _save() async {
    final m = _member;
    if (m == null) {
      setState(() => _error = 'Choose a member first.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(ownerTrainersApiProvider).assignClient(
            trainerId: widget.trainer.id,
            memberId: m.id,
            notes: _notes.text.trim(),
          );
      if (mounted) Navigator.pop(context, m.fullName.isEmpty ? 'The member' : m.fullName);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = ownerErrorText(e, 'Could not assign the member.');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = _member;
    return OwnerSheetBody(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text('Pick a member to train with ${widget.trainer.name}. They will see this trainer in their app.',
            style: AppTypography.caption.copyWith(color: p.textMuted)),
        const SizedBox(height: 16),
        if (_error != null) OwnerFormError(_error!),
        Text('Member', style: AppTypography.labelMedium.copyWith(color: p.textSecondary)),
        const SizedBox(height: 6),
        OwnerCard(
          onTap: _saving ? null : _pick,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(children: [
            if (m == null)
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: p.primarySoft, shape: BoxShape.circle),
                child: const Icon(LucideIcons.search, size: 18, color: AppColors.primary),
              )
            else
              RepsiAvatar(name: m.fullName, imageUrl: m.avatarUrl, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(m == null ? 'Choose a member' : (m.fullName.isEmpty ? 'Member' : m.fullName),
                    style: AppTypography.body.copyWith(fontWeight: FontWeight.w600, color: p.text)),
                Text(m == null ? 'Search your members by name or phone' : (m.phone ?? m.status.displayName),
                    style: AppTypography.caption.copyWith(color: p.textMuted)),
              ]),
            ),
            Icon(LucideIcons.chevronRight, size: 18, color: p.textMuted),
          ]),
        ),
        const SizedBox(height: 14),
        RepsiTextField(
          controller: _notes,
          label: 'Notes (optional)',
          hintText: 'e.g. 3 personal training sessions a week',
          maxLines: 3,
          minLines: 2,
        ),
        const SizedBox(height: 20),
        RepsiButton(
          text: 'Assign to ${widget.trainer.name}',
          isFullWidth: true,
          isLoading: _saving,
          onPressed: _saving ? null : _save,
        ),
      ]),
    );
  }
}
