import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/api/api_error.dart';
import '../../../shared/widgets/repsi_data_table.dart';
import '../data/gym_admin_repository.dart';

final _money = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);

String _duration(int months) =>
    months % 12 == 0 ? '${months ~/ 12} ${months == 12 ? 'year' : 'years'}' : '$months ${months == 1 ? 'month' : 'months'}';

/// The gym's membership plans: create, edit price/duration, deactivate.
/// Plans that members already used are deactivated by the server, never deleted (history).
class MembershipPlansView extends ConsumerStatefulWidget {
  const MembershipPlansView({super.key});

  @override
  ConsumerState<MembershipPlansView> createState() => _MembershipPlansViewState();
}

class _MembershipPlansViewState extends ConsumerState<MembershipPlansView> {
  bool _showInactive = false;

  Future<void> _edit([GymPlan? plan]) async {
    final saved = await showDialog<bool>(context: context, builder: (_) => _PlanDialog(plan: plan));
    if (saved == true) ref.invalidate(gymPlansProvider);
  }

  Future<void> _remove(GymPlan plan) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Remove ${plan.name}?'),
        content: const Text(
          'New members can no longer pick it. If anyone has ever had this plan it is kept as inactive, so their history stays correct.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final msg = await ref.read(gymAdminRepositoryProvider).removePlan(plan.id);
      messenger.showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e is ApiError ? e.message : 'Could not remove the plan.')));
    }
    ref.invalidate(gymPlansProvider);
  }

  Future<void> _reactivate(GymPlan plan) async {
    try {
      await ref.read(gymAdminRepositoryProvider).updatePlan(plan.id, {'is_active': true});
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e is ApiError ? e.message : 'Could not reactivate.')));
      }
    }
    ref.invalidate(gymPlansProvider);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final plans = ref.watch(gymPlansProvider);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.background,
        title: Text('Membership plans', style: AppTypography.heading.copyWith(color: palette.text)),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: () => _edit(),
              icon: const Icon(LucideIcons.plus, size: 18),
              label: const Text('New plan'),
              style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(gymPlansProvider.future),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: FilterChip(
                label: const Text('Show inactive plans'),
                selected: _showInactive,
                onSelected: (v) => setState(() => _showInactive = v),
              ),
            ),
            const SizedBox(height: 12),
            plans.when(
              loading: () => const RepsiDataTable<GymPlan>(columns: [], rows: [], rowId: _id, loading: true),
              error: (e, _) => Center(
                child: TextButton(
                  onPressed: () => ref.invalidate(gymPlansProvider),
                  child: Text(e is ApiError ? '${e.message} Try again' : 'Could not load plans. Try again'),
                ),
              ),
              data: (all) {
                final rows = all.where((p) => _showInactive || p.isActive).toList()
                  ..sort((a, b) => a.durationMonths.compareTo(b.durationMonths));
                return RepsiDataTable<GymPlan>(
                  rows: rows,
                  rowId: _id,
                  onRowTap: _edit,
                  empty: Text('No plans yet. Create your first plan so members can join.',
                      style: AppTypography.body.copyWith(color: palette.textMuted)),
                  columns: [
                    RepsiColumn(
                      label: 'Plan',
                      flex: 4,
                      cell: (c, p) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                        if ((p.description ?? '').isNotEmpty)
                          Text(p.description!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.caption.copyWith(color: palette.textMuted)),
                      ]),
                    ),
                    RepsiColumn(label: 'Duration', flex: 2, cell: (c, p) => Text(_duration(p.durationMonths))),
                    RepsiColumn(
                        label: 'Price',
                        flex: 2,
                        numeric: true,
                        cell: (c, p) => Text(_money.format(p.price), style: const TextStyle(fontWeight: FontWeight.w600))),
                    RepsiColumn(
                        label: 'Per month', flex: 2, numeric: true, cell: (c, p) => Text(_money.format(p.price / p.durationMonths))),
                    RepsiColumn(label: 'Status', flex: 2, cell: (c, p) => _Active(active: p.isActive)),
                    RepsiColumn(
                        label: '',
                        fixedWidth: 48,
                        cell: (c, p) => _Menu(plan: p, onEdit: _edit, onRemove: _remove, onReactivate: _reactivate)),
                  ],
                  mobileRowBuilder: (c, p) => Container(
                    padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
                    decoration: BoxDecoration(border: Border(bottom: BorderSide(color: palette.borderLight))),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(p.name, style: AppTypography.body.copyWith(fontWeight: FontWeight.w600, color: palette.text)),
                          Text('${_duration(p.durationMonths)} · ${_money.format(p.price)}',
                              style: AppTypography.caption.copyWith(color: palette.textMuted)),
                        ]),
                      ),
                      _Active(active: p.isActive),
                      _Menu(plan: p, onEdit: _edit, onRemove: _remove, onReactivate: _reactivate),
                    ]),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  static String _id(GymPlan p) => p.id;
}

class _Active extends StatelessWidget {
  const _Active({required this.active});
  final bool active;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: active ? p.successSoft : p.surfaceSubtle, borderRadius: BorderRadius.circular(20)),
      child: Text(active ? 'Active' : 'Inactive',
          style: AppTypography.caption.copyWith(fontSize: 11, fontWeight: FontWeight.w700, color: active ? p.successDark : p.textMuted)),
    );
  }
}

class _Menu extends StatelessWidget {
  const _Menu({required this.plan, required this.onEdit, required this.onRemove, required this.onReactivate});
  final GymPlan plan;
  final ValueChanged<GymPlan> onEdit;
  final ValueChanged<GymPlan> onRemove;
  final ValueChanged<GymPlan> onReactivate;

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
        tooltip: 'Plan actions',
        icon: const Icon(Icons.more_vert, size: 20),
        onSelected: (v) => switch (v) {
          'edit' => onEdit(plan),
          'remove' => onRemove(plan),
          _ => onReactivate(plan),
        },
        itemBuilder: (_) => [
          const PopupMenuItem(value: 'edit', child: Text('Edit')),
          if (plan.isActive) const PopupMenuItem(value: 'remove', child: Text('Remove')),
          if (!plan.isActive) const PopupMenuItem(value: 'reactivate', child: Text('Make active again')),
        ],
      );
}

class _PlanDialog extends ConsumerStatefulWidget {
  const _PlanDialog({this.plan});
  final GymPlan? plan;

  @override
  ConsumerState<_PlanDialog> createState() => _PlanDialogState();
}

class _PlanDialogState extends ConsumerState<_PlanDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.plan?.name);
  late final _price = TextEditingController(text: widget.plan == null ? '' : widget.plan!.price.toStringAsFixed(0));
  late final _desc = TextEditingController(text: widget.plan?.description);
  late final _features = TextEditingController(text: widget.plan?.features);
  late int _months = widget.plan?.durationMonths ?? 1;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _price, _desc, _features]) {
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
    final body = {
      'name': _name.text.trim(),
      'duration_months': _months,
      'price': double.parse(_price.text.trim()),
      'description': _desc.text.trim().isEmpty ? null : _desc.text.trim(),
      'features': _features.text.trim().isEmpty ? null : _features.text.trim(),
    };
    try {
      final repo = ref.read(gymAdminRepositoryProvider);
      widget.plan == null ? await repo.createPlan(body) : await repo.updatePlan(widget.plan!.id, body);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      setState(() {
        _saving = false;
        _error = e is ApiError ? e.message : 'Could not save the plan.';
      });
    }
  }

  /// Side by side on wide screens, stacked on phones (a 360 px dialog can't fit both).
  Widget _durationAndPrice(BuildContext context) {
    final duration = DropdownButtonFormField<int>(
      initialValue: _months,
      decoration: const InputDecoration(labelText: 'Duration', border: OutlineInputBorder()),
      items: [
        for (final m in const [1, 2, 3, 6, 9, 12, 18, 24, 36]) DropdownMenuItem(value: m, child: Text(_duration(m))),
        if (!const [1, 2, 3, 6, 9, 12, 18, 24, 36].contains(_months)) DropdownMenuItem(value: _months, child: Text(_duration(_months))),
      ],
      onChanged: (v) => setState(() => _months = v ?? _months),
    );
    final price = TextFormField(
      controller: _price,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
      decoration: const InputDecoration(labelText: 'Price', prefixText: '₹ ', border: OutlineInputBorder()),
      validator: (v) {
        final n = double.tryParse((v ?? '').trim());
        if (n == null) return 'Enter a price';
        if (n < 0 || n > 10000000) return 'Price looks wrong';
        return null;
      },
    );
    if (MediaQuery.sizeOf(context).width < 480) {
      return Column(children: [duration, const SizedBox(height: 12), price]);
    }
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: duration),
      const SizedBox(width: 12),
      Expanded(child: price),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.plan == null ? 'New plan' : 'Edit plan'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextFormField(
                controller: _name,
                autofocus: widget.plan == null,
                maxLength: 150,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'Name', hintText: 'e.g. Quarterly', border: OutlineInputBorder()),
                validator: (v) => (v ?? '').trim().isEmpty ? 'Give the plan a name' : null,
              ),
              const SizedBox(height: 8),
              _durationAndPrice(context),
              const SizedBox(height: 12),
              TextFormField(
                controller: _desc,
                maxLength: 300,
                decoration: const InputDecoration(labelText: 'Short description (optional)', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 4),
              TextFormField(
                controller: _features,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'What\'s included (optional, one per line)',
                  hintText: 'Gym floor access\nLocker',
                  border: OutlineInputBorder(),
                ),
              ),
              if (widget.plan != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Changes apply to new memberships and renewals.',
                    style: AppTypography.caption.copyWith(color: context.palette.textMuted),
                  ),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(_error!, style: AppTypography.body.copyWith(color: context.palette.error)),
                ),
            ]),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(
          onPressed: _saving ? null : _save,
          style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
          child: Text(_saving ? 'Saving…' : 'Save'),
        ),
      ],
    );
  }
}
