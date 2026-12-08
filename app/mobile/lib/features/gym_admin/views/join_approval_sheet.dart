import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/api/api_error.dart';
import '../../owner_tools/trainers/owner_trainers_api.dart';
import '../data/gym_admin_repository.dart';
import '../data/member_sections.dart';

/// What the owner sets up while approving a join request: plan, joining date, first due date,
/// dues for the first period, trainer, section (built-in or the gym's own; no-fee sections are
/// fee-exempt) and roll number.
/// Returns the `JoinApproval` body, `{}` to approve without set-up, or null when cancelled.
class JoinApprovalSheet extends ConsumerStatefulWidget {
  const JoinApprovalSheet({super.key, required this.name});
  final String name;

  static Future<Map<String, dynamic>?> show(BuildContext context, String name) => showModalBottomSheet<Map<String, dynamic>>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        constraints: const BoxConstraints(maxWidth: 560),
        builder: (_) => JoinApprovalSheet(name: name),
      );

  @override
  ConsumerState<JoinApprovalSheet> createState() => _JoinApprovalSheetState();
}

class _JoinApprovalSheetState extends ConsumerState<JoinApprovalSheet> {
  GymPlan? _plan;
  String? _trainerId;
  String _category = 'general';
  bool _feeExempt = false;
  DateTime _start = DateUtils.dateOnly(DateTime.now());
  DateTime? _due;
  final _amount = TextEditingController();
  final _roll = TextEditingController();
  final _date = DateFormat('d MMM yyyy');

  @override
  void dispose() {
    _amount.dispose();
    _roll.dispose();
    super.dispose();
  }

  /// Same calendar-month end as the API's `period_end`: start + n months, clamped to month end.
  static DateTime _planEnd(DateTime start, int months) {
    final total = start.month - 1 + months;
    final year = start.year + total ~/ 12;
    final month = total % 12 + 1;
    final lastDay = DateUtils.getDaysInMonth(year, month);
    return DateTime(year, month, start.day > lastDay ? lastDay : start.day);
  }

  static String _money(double v) => v.toStringAsFixed(v.truncateToDouble() == v ? 0 : 2);

  /// Default dues, same rule as the API: the section's monthly fee x the plan's months when the
  /// section has a fee, otherwise the plan price.
  void _suggestAmount() {
    final plan = _plan;
    if (plan == null) return;
    final sections = ref.read(memberSectionsProvider).valueOrNull ?? MemberSection.builtins;
    final fee = sections.where((s) => s.key == _category).map((s) => s.feeAmount).firstOrNull;
    _amount.text = _money(fee != null ? fee * (plan.durationMonths < 1 ? 1 : plan.durationMonths) : plan.price);
  }

  void _pickPlan(GymPlan? plan) => setState(() {
        _plan = plan;
        if (plan != null) {
          _due = _planEnd(_start, plan.durationMonths);
          _suggestAmount();
        }
      });

  Future<void> _pickDate({required bool start}) async {
    final initial = start ? _start : (_due ?? _start.add(const Duration(days: 30)));
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: start ? DateTime(2020) : _start.add(const Duration(days: 1)),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      if (start) {
        _start = picked;
        if (_plan != null) _due = _planEnd(picked, _plan!.durationMonths);
      } else {
        _due = picked;
      }
    });
  }

  static const _newSection = '__new_section__';
  int _sectionField = 0;
  MemberSection? _justCreated;

  /// Names a new section right here, so an owner who skipped sections at setup isn't stuck.
  Future<MemberSection?> _createSection() async {
    final name = TextEditingController();
    var free = false;
    String? error;
    final created = await showDialog<MemberSection>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('New section'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: name,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: 'Section name', hintText: 'e.g. Day scholar 18-21', errorText: error),
            ),
            CheckboxListTile(
              value: free,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: const Text('Members here pay no fee'),
              onChanged: (v) => setLocal(() => free = v ?? false),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () async {
                final label = name.text.trim();
                if (label.length < 2) {
                  setLocal(() => error = 'At least 2 characters.');
                  return;
                }
                try {
                  final s = await ref.read(memberSectionsApiProvider).create(label, feeExempt: free);
                  if (ctx.mounted) Navigator.pop(ctx, s);
                } catch (e) {
                  setLocal(() => error = e is ApiError ? e.message : 'Could not add the section. Try again.');
                }
              },
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
    name.dispose();
    if (created != null) {
      _justCreated = created; // listed until the refreshed sections arrive
      ref.invalidate(memberSectionsProvider);
    }
    return created;
  }

  String _iso(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

  Map<String, dynamic> _body() => {
        'start_date': _iso(_start),
        if (_plan != null) 'plan_id': _plan!.id,
        if (_plan != null && _due != null) 'end_date': _iso(_due!),
        if (_plan != null && !_feeExempt && double.tryParse(_amount.text.trim()) != null)
          'amount_due': double.parse(_amount.text.trim()),
        if (_trainerId != null) 'trainer_id': _trainerId,
        'member_category': _category,
        'fee_exempt': _feeExempt,
        if (_roll.text.trim().isNotEmpty) 'roll_number': _roll.text.trim(),
      };

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final loaded = ref.watch(memberSectionsProvider).valueOrNull ?? MemberSection.builtins;
    final sections = [
      ...loaded,
      if (_justCreated != null && !loaded.any((s) => s.key == _justCreated!.key)) _justCreated!,
    ];
    final plans = ref.watch(gymPlansProvider).valueOrNull?.where((x) => x.isActive).toList() ?? const <GymPlan>[];
    final trainers = ref.watch(ownerTrainersProvider).valueOrNull?.where((t) => t.isActive && t.status == 'ACTIVE').toList() ??
        const <OwnerTrainer>[];
    InputDecoration deco(String label, {String? hint}) =>
        InputDecoration(labelText: label, hintText: hint, border: const OutlineInputBorder(), isDense: true);
    Widget dateField(String label, DateTime? value, VoidCallback onTap) => InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(4),
          child: InputDecorator(
            decoration: deco(label),
            child: Text(value == null ? 'Choose' : _date.format(value), style: AppTypography.body.copyWith(color: p.text)),
          ),
        );

    // The fields scroll; Approve stays pinned at the bottom so it's reachable on short screens.
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Flexible(
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Approve ${widget.name}', style: AppTypography.heading.copyWith(fontSize: 18, color: p.text)),
              const SizedBox(height: 4),
              Text('Set them up now, or approve and do it later from their member page.',
                  style: AppTypography.caption.copyWith(color: p.textSecondary)),
              const SizedBox(height: 18),
              DropdownButtonFormField<String?>(
                initialValue: _plan?.id,
                isExpanded: true,
                decoration: deco('Membership plan'),
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('No plan yet')),
                  for (final plan in plans)
                    DropdownMenuItem<String?>(
                      value: plan.id,
                      child: Text('${plan.name} · ₹${plan.price.toStringAsFixed(0)} · ${plan.durationMonths} mo',
                          overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (id) => _pickPlan(id == null ? null : plans.firstWhere((x) => x.id == id)),
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: dateField('Joining date', _start, () => _pickDate(start: true))),
                const SizedBox(width: 12),
                Expanded(
                  child: Opacity(
                    opacity: _plan == null ? 0.5 : 1,
                    child: dateField('Next due date', _plan == null ? null : _due, () {
                      if (_plan != null) _pickDate(start: false);
                    }),
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              TextField(
                controller: _amount,
                enabled: _plan != null && !_feeExempt,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: deco('Dues for this period (₹)', hint: _feeExempt ? 'No fee' : null),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                initialValue: _trainerId,
                isExpanded: true,
                decoration: deco('Trainer'),
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('No trainer')),
                  for (final t in trainers)
                    DropdownMenuItem<String?>(value: t.id, child: Text(t.name, overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (id) => setState(() => _trainerId = id),
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    key: ValueKey('section-$_sectionField'),
                    initialValue: _category,
                    isExpanded: true,
                    decoration: deco('Section'),
                    items: [
                      for (final s in sections)
                        DropdownMenuItem(
                          value: s.key,
                          child: Text(s.feeExempt ? '${s.label} (no fee)' : s.label, overflow: TextOverflow.ellipsis),
                        ),
                      DropdownMenuItem(
                        value: _newSection,
                        child: Text('+ New section…',
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.body.copyWith(color: AppColors.primary, fontWeight: FontWeight.w600)),
                      ),
                    ],
                    onChanged: (v) async {
                      if (v == _newSection) {
                        final created = await _createSection();
                        if (!mounted) return;
                        setState(() {
                          if (created != null) {
                            _category = created.key;
                            _feeExempt = created.feeExempt;
                            _suggestAmount();
                          }
                          _sectionField++; // rebuild the dropdown on the chosen (or previous) value
                        });
                        return;
                      }
                      setState(() {
                        _category = v ?? 'general';
                        _feeExempt = sections.any((s) => s.key == _category && s.feeExempt);
                        _suggestAmount();
                      });
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(child: TextField(controller: _roll, decoration: deco('Roll number (optional)'))),
              ]),
              CheckboxListTile(
                value: _feeExempt,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: const Text('No fee (never billed or reminded)'),
                onChanged: (v) => setState(() => _feeExempt = v ?? false),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: OutlinedButton(
              onPressed: () => Navigator.of(context).pop(<String, dynamic>{}),
              child: const Text('Approve only'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
              onPressed: () => Navigator.of(context).pop(_body()),
              child: const Text('Approve'),
            ),
          ),
        ]),
      ]),
    );
  }
}
