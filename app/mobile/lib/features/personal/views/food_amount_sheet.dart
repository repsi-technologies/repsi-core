import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/api/api_error.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../data/personal_repository.dart';
import 'meal_plans_view.dart' show mealSlots, slotLabel;
import 'nutrition_widgets.dart';
import 'quick_add_sheet.dart';

/// 2.0 reads as "2", 2.5 as "2.5".
String amountText(Object? q) => q is num && q == q.roundToDouble() ? '${q.round()}' : '$q';

const _nutrients = ['calories', 'protein_g', 'carbs_g', 'fat_g'];

/// The nutrients of [entry] for another amount of the same food.
Map<String, double> nutrientsFor(Map<String, dynamic> entry, double quantity) {
  final was = (entry['quantity'] as num?)?.toDouble() ?? 1;
  final factor = was <= 0 ? 1.0 : quantity / was;
  return {for (final k in _nutrients) k: double.parse((((entry[k] as num?)?.toDouble() ?? 0) * factor).toStringAsFixed(1))};
}

/// How much of a food, in which meal. Changes an entry already in the diary, or with [addOn] logs a
/// recent food again on that day. Returns what to tell the person, or null if nothing changed.
Future<String?> showFoodAmountSheet(BuildContext context, Map<String, dynamic> entry, {String? slot, String? addOn}) => showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _FoodAmountSheet(entry: entry, slot: slot ?? entry['meal_slot']?.toString() ?? 'snacks', addOn: addOn),
    );

class _FoodAmountSheet extends ConsumerStatefulWidget {
  const _FoodAmountSheet({required this.entry, required this.slot, this.addOn});
  final Map<String, dynamic> entry;
  final String slot;
  final String? addOn;

  @override
  ConsumerState<_FoodAmountSheet> createState() => _FoodAmountSheetState();
}

class _FoodAmountSheetState extends ConsumerState<_FoodAmountSheet> {
  late String _slot = widget.slot;
  late final _amount = TextEditingController(text: _fmt((_e['quantity'] as num?) ?? 1));
  late final _kcal = TextEditingController(text: _fmt((_e['calories'] as num?) ?? 0));
  late final _protein = TextEditingController(text: _fmt((_e['protein_g'] as num?) ?? 0));
  late final _ref = 'food-${DateTime.now().microsecondsSinceEpoch}';
  bool _busy = false;
  String? _error;

  Map<String, dynamic> get _e => widget.entry;
  bool get _adding => widget.addOn != null;

  /// Calories typed in without a food have no amount to change, only the numbers themselves.
  bool get _typed => _e['unit'] == quickAddUnit;
  String get _unit => _e['unit']?.toString() ?? 'serving';
  double get _step => _unit == 'g' || _unit == 'ml' ? 10 : 0.5;

  static String _fmt(num v) => amountText(v);
  static double? _num(TextEditingController c) => double.tryParse(c.text.trim().replaceAll(',', '.'));

  @override
  void dispose() {
    _amount.dispose();
    _kcal.dispose();
    _protein.dispose();
    super.dispose();
  }

  /// What would be saved, or null while the numbers make no sense.
  Map<String, dynamic>? get _values {
    if (_typed) {
      final kcal = _num(_kcal), protein = _num(_protein) ?? 0;
      return kcal == null || kcal <= 0 || kcal > 10000 || protein < 0 || protein > 1000 ? null : {'calories': kcal, 'protein_g': protein};
    }
    final q = _num(_amount);
    return q == null || q <= 0 || q > 1000 ? null : {'quantity': q, ...nutrientsFor(_e, q)};
  }

  Future<void> _run(Future<String> Function(PersonalRepository repo) work) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final said = await work(ref.read(personalRepositoryProvider));
      HapticFeedback.mediumImpact();
      if (mounted) Navigator.pop(context, said);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e is ApiError ? e.message : 'Could not save it. Try again.';
        });
      }
    }
  }

  Future<void> _save() => _run((repo) async {
        final values = {..._values!, 'meal_slot': _slot};
        final l = context.l10n;
        if (!_adding) {
          await repo.updateFoodLog(_e['id'].toString(), values);
          return '${_e['food_name']} updated';
        }
        await repo.logFood({
          for (final k in const ['food_item_id', 'food_name', 'unit', 'is_estimated']) k: _e[k],
          ...values,
          'logged_on': widget.addOn,
          'client_ref': _ref,
        });
        return l.foodAddedTo('${_e['food_name']}', slotLabel(_slot));
      });

  void _bump(double by) {
    final next = ((_num(_amount) ?? 0) + by).clamp(_step, 1000).toDouble();
    setState(() => _amount.text = _fmt(double.parse(next.toStringAsFixed(2))));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final values = _values;
    Widget field(TextEditingController c, String label, String suffix) => TextField(
          controller: c,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: label, suffixText: suffix, border: const OutlineInputBorder()),
          onChanged: (_) => setState(() {}),
        );
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 24),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          FoodThumb(emoji: _e['emoji']?.toString(), size: 48),
          const SizedBox(width: 12),
          Expanded(child: Text(_e['food_name']?.toString() ?? '', style: AppTypography.headingMedium.copyWith(color: p.text))),
        ]),
        const SizedBox(height: 16),
        if (_typed) ...[
          field(_kcal, 'Calories', 'kcal'),
          const SizedBox(height: 12),
          field(_protein, 'Protein', 'g'),
        ] else
          Row(children: [
            IconButton.outlined(tooltip: 'Less', onPressed: _busy ? null : () => _bump(-_step), icon: const Icon(LucideIcons.minus, size: 18)),
            const SizedBox(width: 10),
            Expanded(child: field(_amount, 'How much?', _unit)),
            const SizedBox(width: 10),
            IconButton.outlined(tooltip: 'More', onPressed: _busy ? null : () => _bump(_step), icon: const Icon(LucideIcons.plus, size: 18)),
          ]),
        const SizedBox(height: 14),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final s in mealSlots)
            ChoiceChip(label: Text('${s.$3} ${s.$2}'), selected: _slot == s.$1, onSelected: (_) => setState(() => _slot = s.$1)),
        ]),
        if (!_typed) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: p.primarySoft, borderRadius: BorderRadius.circular(AppSpacing.radiusLg)),
            child: Text(
              values == null
                  ? 'Enter an amount'
                  : '${(values['calories'] as num).round()} kcal · ${values['protein_g']}g protein · ${values['carbs_g']}g carbs · ${values['fat_g']}g fat',
              style: AppTypography.labelLarge.copyWith(color: p.text),
            ),
          ),
        ],
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_error!, style: AppTypography.bodySmall.copyWith(color: p.error))),
        const SizedBox(height: 16),
        RepsiButton(
          text: _adding ? 'Add to ${slotLabel(_slot)}' : 'Save',
          isFullWidth: true,
          isLoading: _busy,
          onPressed: _busy || values == null ? null : _save,
        ),
        if (!_adding)
          TextButton.icon(
            onPressed: _busy
                ? null
                : () => _run((repo) async {
                      await repo.deleteFoodLog(_e['id'].toString());
                      return '${_e['food_name']} removed';
                    }),
            icon: Icon(LucideIcons.trash2, size: 16, color: p.error),
            label: Text('Remove from diary', style: TextStyle(color: p.error)),
          ),
      ]),
    );
  }
}
