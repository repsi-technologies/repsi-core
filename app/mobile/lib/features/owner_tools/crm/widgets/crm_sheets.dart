import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../app/theme/repsi_palette.dart';
import '../../../../shared/widgets/repsi_badge.dart';
import '../../../../shared/widgets/repsi_bottom_sheet.dart';
import '../../../../shared/widgets/repsi_button.dart';
import '../../../../shared/widgets/repsi_text_field.dart';
import '../data/crm_api.dart';
import 'crm_widgets.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../shared/money.dart';

/// Keeps a sheet's form scrollable above the keyboard on short phones.
class _SheetScroll extends StatelessWidget {
  const _SheetScroll({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: (mq.size.height - mq.viewInsets.bottom) * 0.78),
      child: SingleChildScrollView(child: child),
    );
  }
}

class _FormError extends StatelessWidget {
  const _FormError(this.message);
  final String? message;

  @override
  Widget build(BuildContext context) {
    if (message == null) return const SizedBox.shrink();
    final p = context.palette;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: p.errorSoft, borderRadius: BorderRadius.circular(AppSpacing.radiusLg)),
      child: Row(children: [
        Icon(LucideIcons.circleAlert, size: 16, color: p.error),
        const SizedBox(width: 8),
        Expanded(child: Text(message!, style: AppTypography.bodySmall.copyWith(color: p.error))),
      ]),
    );
  }
}

InputDecoration _dropdownDecoration(BuildContext context, String label) => InputDecoration(
      labelText: label,
      isDense: true,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusInput)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusInput), borderSide: BorderSide(color: context.palette.border)),
    );

// ---------------------------------------------------------------------------------------------
// Add lead
// ---------------------------------------------------------------------------------------------

Future<bool?> showAddLeadSheet(BuildContext context) =>
    RepsiBottomSheet.show<bool>(context: context, title: 'New lead', child: const _AddLeadForm());

class _AddLeadForm extends ConsumerStatefulWidget {
  const _AddLeadForm();

  @override
  ConsumerState<_AddLeadForm> createState() => _AddLeadFormState();
}

class _AddLeadFormState extends ConsumerState<_AddLeadForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _plan = TextEditingController();
  final _value = TextEditingController();
  final _notes = TextEditingController();
  String _source = leadSources.first;
  String _priority = 'medium';
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _phone, _email, _plan, _value, _notes]) {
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
    final parts = _name.text.trim().split(RegExp(r'\s+'));
    String? opt(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    try {
      await ref.read(crmApiProvider).createLead({
        'first_name': parts.first,
        'last_name': parts.skip(1).join(' '),
        'phone': _phone.text.trim(),
        'email': opt(_email),
        'source': _source,
        'priority': _priority,
        'interested_plan': opt(_plan),
        'expected_value': double.tryParse(_value.text.trim()) ?? 0,
        'notes': opt(_notes),
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = crmError(e, 'Could not save the lead.');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 480;
    final source = DropdownButtonFormField<String>(
      initialValue: _source,
      decoration: _dropdownDecoration(context, 'Source'),
      items: [for (final s in leadSources) DropdownMenuItem(value: s, child: Text(s))],
      onChanged: (v) => setState(() => _source = v ?? _source),
    );
    final priority = DropdownButtonFormField<String>(
      initialValue: _priority,
      decoration: _dropdownDecoration(context, 'Priority'),
      items: [
        for (final p in leadPriorities) DropdownMenuItem(value: p, child: Text('${p[0].toUpperCase()}${p.substring(1)}')),
      ],
      onChanged: (v) => setState(() => _priority = v ?? _priority),
    );
    return _SheetScroll(
      child: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _FormError(_error),
          RepsiTextField(
            label: 'Full name',
            hintText: 'e.g. Priya Sharma',
            controller: _name,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            validator: (v) => (v ?? '').trim().length < 2 ? 'Enter the lead\'s name' : null,
          ),
          const SizedBox(height: 12),
          RepsiTextField(
            label: 'Phone',
            hintText: '98765 43210',
            controller: _phone,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9+ \-]'))],
            prefixIcon: const Icon(LucideIcons.phone, size: 18),
            validator: (v) {
              final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
              if (digits.isEmpty) return 'Phone number is required';
              if (digits.length < 7 || digits.length > 15) return 'Enter a valid phone number';
              return null;
            },
          ),
          const SizedBox(height: 12),
          RepsiTextField(
            label: 'Email (optional)',
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            validator: (v) {
              final s = (v ?? '').trim();
              if (s.isEmpty) return null;
              return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s) ? null : 'Enter a valid email';
            },
          ),
          const SizedBox(height: 14),
          if (wide)
            Row(children: [Expanded(child: source), const SizedBox(width: 12), Expanded(child: priority)])
          else ...[
            source,
            const SizedBox(height: 12),
            priority,
          ],
          const SizedBox(height: 12),
          RepsiTextField(label: 'Interested in (optional)', hintText: 'e.g. Quarterly plan, PT', controller: _plan),
          const SizedBox(height: 12),
          RepsiTextField(
            label: 'Expected value (optional)',
            hintText: '0',
            controller: _value,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
            prefixIcon: Padding(padding: const EdgeInsets.all(14), child: Text(Money.unit)),
            validator: (v) {
              final s = (v ?? '').trim();
              if (s.isEmpty) return null;
              final n = double.tryParse(s);
              return n == null || n < 0 || n > 10000000 ? 'Amount looks wrong' : null;
            },
          ),
          const SizedBox(height: 12),
          RepsiTextField(label: 'Notes (optional)', controller: _notes, maxLines: 3, minLines: 2),
          const SizedBox(height: 18),
          RepsiButton(text: 'Save lead', isFullWidth: true, isLoading: _saving, onPressed: _saving ? null : _save),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------
// Schedule follow-up
// ---------------------------------------------------------------------------------------------

Future<bool?> showFollowUpSheet(BuildContext context, {Lead? lead}) => RepsiBottomSheet.show<bool>(
    context: context, title: 'Schedule follow-up', child: _FollowUpForm(lead: lead));

class _FollowUpForm extends ConsumerStatefulWidget {
  const _FollowUpForm({this.lead});
  final Lead? lead;

  @override
  ConsumerState<_FollowUpForm> createState() => _FollowUpFormState();
}

class _FollowUpFormState extends ConsumerState<_FollowUpForm> {
  final _form = GlobalKey<FormState>();
  final _notes = TextEditingController();
  late String? _leadId = widget.lead?.id;
  String _type = 'call';
  late DateTime _at = () {
    final t = DateTime.now().add(const Duration(days: 1));
    return DateTime(t.year, t.month, t.day, 10);
  }();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _at,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (d != null) setState(() => _at = DateTime(d.year, d.month, d.day, _at.hour, _at.minute));
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_at));
    if (t != null) setState(() => _at = DateTime(_at.year, _at.month, _at.day, t.hour, t.minute));
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_at.isBefore(DateTime.now().subtract(const Duration(minutes: 1)))) {
      setState(() => _error = 'Pick a time in the future.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(crmApiProvider)
          .createFollowUp(leadId: _leadId, type: _type, scheduledAt: _at, notes: _notes.text.trim());
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = crmError(e, 'Could not schedule the follow-up.');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final leads = widget.lead == null ? ref.watch(crmOpenLeadsProvider) : null;
    return _SheetScroll(
      child: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _FormError(_error),
          if (widget.lead != null)
            Row(children: [
              LeadAvatar(name: widget.lead!.name),
              const SizedBox(width: 12),
              Expanded(
                child: Text(widget.lead!.name, style: AppTypography.body.copyWith(fontWeight: FontWeight.w600, color: p.text)),
              ),
            ])
          else
            leads!.when(
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => Text(crmError(e, 'Could not load leads.'), style: AppTypography.bodySmall.copyWith(color: p.error)),
              data: (list) => list.isEmpty
                  ? Text('Add a lead first, then schedule follow-ups for them.',
                      style: AppTypography.bodySmall.copyWith(color: p.textMuted))
                  : DropdownButtonFormField<String>(
                      initialValue: _leadId,
                      isExpanded: true,
                      decoration: _dropdownDecoration(context, 'Lead'),
                      items: [
                        for (final l in list)
                          DropdownMenuItem(value: l.id, child: Text('${l.name} · ${l.phone}', overflow: TextOverflow.ellipsis)),
                      ],
                      validator: (v) => v == null ? 'Choose a lead' : null,
                      onChanged: (v) => setState(() => _leadId = v),
                    ),
            ),
          const SizedBox(height: 16),
          Text('Type', style: AppTypography.labelMedium.copyWith(color: p.textSecondary)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (key, label) in followUpTypes)
              ChoiceChip(
                label: Text(label),
                selected: _type == key,
                showCheckmark: false,
                selectedColor: p.primarySoft,
                side: BorderSide(color: _type == key ? AppColors.primary : p.border),
                onSelected: (_) => setState(() => _type = key),
              ),
          ]),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _pickDate,
                icon: const Icon(LucideIcons.calendar, size: 16),
                label: Text(DateFormat('EEE, d MMM').format(_at)),
                style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(46), side: BorderSide(color: p.border), foregroundColor: p.text),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _pickTime,
                icon: const Icon(LucideIcons.clock, size: 16),
                label: Text(DateFormat('h:mm a').format(_at)),
                style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(46), side: BorderSide(color: p.border), foregroundColor: p.text),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          RepsiTextField(label: 'Notes (optional)', hintText: 'What to talk about', controller: _notes, maxLines: 3, minLines: 2),
          const SizedBox(height: 18),
          RepsiButton(text: 'Schedule', isFullWidth: true, isLoading: _saving, onPressed: _saving ? null : _save),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------
// Lead detail: stage, contact, follow-up, convert, delete
// ---------------------------------------------------------------------------------------------

enum LeadSheetResult { changed, scheduleFollowUp }

Future<LeadSheetResult?> showLeadSheet(BuildContext context, Lead lead) =>
    RepsiBottomSheet.show<LeadSheetResult>(context: context, child: _LeadDetail(lead: lead));

class _LeadDetail extends ConsumerStatefulWidget {
  const _LeadDetail({required this.lead});
  final Lead lead;

  @override
  ConsumerState<_LeadDetail> createState() => _LeadDetailState();
}

class _LeadDetailState extends ConsumerState<_LeadDetail> {
  late Lead _lead = widget.lead;
  bool _busy = false;

  Future<void> _moveTo(String status) async {
    if (status == _lead.status || _busy) return;
    String? lostReason;
    if (status == 'lost') {
      lostReason = await _askText(
        title: 'Mark as lost?',
        message: 'The lead stays in your records under Lost.',
        label: 'Reason (optional)',
        confirm: 'Mark lost',
      );
      if (lostReason == null) return;
    }
    setState(() => _busy = true);
    try {
      final updated = await ref
          .read(crmApiProvider)
          .updateStatus(_lead.id, status, notes: 'Moved to ${stageLabel(status)}', lostReason: lostReason);
      invalidateCrm(ref);
      if (mounted) setState(() => _lead = updated);
    } catch (e) {
      if (mounted) crmToast(context, crmError(e, 'Could not update the stage.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String?> _askText({required String title, required String message, required String label, required String confirm}) {
    final ctrl = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(message),
          const SizedBox(height: 12),
          TextField(
            controller: ctrl,
            maxLength: 200,
            decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(),
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: Text(confirm),
          ),
        ],
      ),
    ).whenComplete(ctrl.dispose);
  }

  Future<void> _convert() async {
    final pwd = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Convert ${_lead.name} to a member?'),
        content: Form(
          key: formKey,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text(
              'If a member with this phone or email already exists, the lead is linked to them. Otherwise Repsi '
              'creates the member and their app login. Assign a membership from Members afterwards.',
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: pwd,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'App password (optional)',
                helperText: 'Leave empty to use their phone number',
                border: OutlineInputBorder(),
              ),
              validator: (v) => (v ?? '').isNotEmpty && v!.length < 8 ? 'At least 8 characters' : null,
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(),
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: const Text('Convert'),
          ),
        ],
      ),
    );
    final password = pwd.text;
    pwd.dispose();
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final r = await ref.read(crmApiProvider).convert(_lead.id, password: password);
      invalidateCrm(ref);
      if (!mounted) return;
      crmToast(context, r.wasExisting ? 'Linked to the existing member.' : r.message);
      Navigator.pop(context, LeadSheetResult.changed);
    } catch (e) {
      if (mounted) {
        crmToast(context, crmError(e, 'Could not convert the lead.'));
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete ${_lead.name}?'),
        content: const Text('Their follow-ups and activity history are deleted too. This can\'t be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(crmApiProvider).deleteLead(_lead.id);
      invalidateCrm(ref);
      if (!mounted) return;
      crmToast(context, 'Lead deleted.');
      Navigator.pop(context, LeadSheetResult.changed);
    } catch (e) {
      if (mounted) {
        crmToast(context, crmError(e, 'Could not delete the lead.'));
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = _lead;
    final facts = <(IconData, String, String)>[
      (LucideIcons.phone, 'Phone', l.phone),
      if (l.email != null) (LucideIcons.mail, 'Email', l.email!),
      (LucideIcons.tag, 'Source', l.source),
      (LucideIcons.flag, 'Priority', '${l.priority[0].toUpperCase()}${l.priority.substring(1)}'),
      if (l.expectedValue > 0) (LucideIcons.wallet, 'Expected value', Money.compact(l.expectedValue)),
      if (l.interestedPlan?.isNotEmpty == true) (LucideIcons.dumbbell, 'Interested in', l.interestedPlan!),
      if (l.nextFollowUpAt != null) (LucideIcons.alarmClock, 'Next follow-up', crmWhen.format(l.nextFollowUpAt!)),
      if (l.createdAt != null) (LucideIcons.calendarPlus, 'Added', DateFormat('d MMM yyyy').format(l.createdAt!)),
      if (l.lostReason?.isNotEmpty == true) (LucideIcons.circleX, 'Lost reason', l.lostReason!),
    ];

    return _SheetScroll(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            LeadAvatar(name: l.name, color: priorityColor(context, l.priority)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l.name, style: AppTypography.headingSmall.copyWith(color: p.text)),
                const SizedBox(height: 4),
                RepsiBadge(label: stageLabel(l.status), variant: stageVariant(l.status)),
              ]),
            ),
            ContactButtons(phone: l.phone),
          ]),
          if (_busy) const Padding(padding: EdgeInsets.only(top: 12), child: LinearProgressIndicator()),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(color: p.surfaceSubtle, borderRadius: BorderRadius.circular(AppSpacing.radiusPill)),
            child: Column(children: [
              for (final (icon, label, value) in facts)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(icon, size: 15, color: p.textMuted),
                    const SizedBox(width: 10),
                    SizedBox(
                        width: 110, child: Text(label, style: AppTypography.bodySmall.copyWith(color: p.textMuted))),
                    Expanded(
                      child: Text(value,
                          style: AppTypography.bodySmall.copyWith(color: p.text, fontWeight: FontWeight.w600)),
                    ),
                  ]),
                ),
            ]),
          ),
          if (l.notes?.isNotEmpty == true) ...[
            const SizedBox(height: 12),
            Text(l.notes!, style: AppTypography.bodySmall.copyWith(color: p.textSecondary)),
          ],
          if (!l.isConverted) ...[
            const SizedBox(height: 18),
            Text('Stage', style: AppTypography.labelMedium.copyWith(color: p.textSecondary)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              // "Converted" is only reachable through the convert action, which creates/links the member.
              for (final (key, label) in leadStages.where((s) => s.$1 != 'converted'))
                ChoiceChip(
                  label: Text(label),
                  selected: l.status == key,
                  showCheckmark: false,
                  selectedColor: p.primarySoft,
                  side: BorderSide(color: l.status == key ? AppColors.primary : p.border),
                  onSelected: _busy ? null : (_) => _moveTo(key),
                ),
            ]),
            const SizedBox(height: 20),
            RepsiButton(
              text: 'Convert to member',
              isFullWidth: true,
              leadingIcon: const Icon(LucideIcons.userCheck, size: 18, color: Colors.white),
              onPressed: _busy ? null : _convert,
            ),
            const SizedBox(height: 10),
            RepsiButton(
              text: 'Schedule follow-up',
              variant: RepsiButtonVariant.outline,
              isFullWidth: true,
              leadingIcon: Icon(LucideIcons.calendarClock, size: 18, color: p.text),
              onPressed: _busy ? null : () => Navigator.pop(context, LeadSheetResult.scheduleFollowUp),
            ),
          ] else ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: p.successSoft, borderRadius: BorderRadius.circular(AppSpacing.radiusLg)),
              child: Row(children: [
                Icon(LucideIcons.circleCheck, size: 16, color: p.successDark),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('Converted to a member. Manage them from Members.',
                      style: AppTypography.bodySmall.copyWith(color: p.successDark)),
                ),
              ]),
            ),
          ],
          const SizedBox(height: 6),
          TextButton.icon(
            onPressed: _busy ? null : _delete,
            icon: Icon(LucideIcons.trash2, size: 16, color: p.error),
            label: Text('Delete lead', style: TextStyle(color: p.error)),
          ),
        ]),
    );
  }
}
