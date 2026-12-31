import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/api/api_error.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../data/personal_repository.dart';
import 'meal_plans_view.dart' show mealSlots;

/// The unit the API uses for calories typed in without a food. Such entries count for the day but
/// are never offered again as a food.
const quickAddUnit = 'quick add';

/// Type calories straight in: no search, protein optional. Returns the saved entry, or null.
Future<Map<String, dynamic>?> showQuickAddSheet(BuildContext context, {required String dateIso, required String slot}) {
  return showModalBottomSheet<Map<String, dynamic>>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => QuickAddSheet(dateIso: dateIso, initialSlot: slot),
  );
}

class QuickAddSheet extends ConsumerStatefulWidget {
  const QuickAddSheet({super.key, required this.dateIso, required this.initialSlot});
  final String dateIso;
  final String initialSlot;

  @override
  ConsumerState<QuickAddSheet> createState() => _QuickAddSheetState();
}

class _QuickAddSheetState extends ConsumerState<QuickAddSheet> {
  final _kcal = TextEditingController();
  final _protein = TextEditingController();
  final _name = TextEditingController();
  late String _slot = widget.initialSlot;
  bool _saving = false;
  String? _error;
  // One reference per sheet, so tapping Save again after a lost reply never adds it twice.
  final _ref = 'quick-${DateTime.now().microsecondsSinceEpoch}';

  @override
  void dispose() {
    _kcal.dispose();
    _protein.dispose();
    _name.dispose();
    super.dispose();
  }

  double? get _calories {
    final v = double.tryParse(_kcal.text.trim());
    return v != null && v > 0 && v <= 10000 ? v : null;
  }

  Future<void> _save() async {
    final kcal = _calories;
    if (kcal == null || _saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await ref.read(personalRepositoryProvider).logFood({
        'logged_on': widget.dateIso,
        'meal_slot': _slot,
        'food_name': _name.text.trim().isEmpty ? 'Quick add' : _name.text.trim(),
        'quantity': 1,
        'unit': quickAddUnit,
        'calories': kcal,
        'protein_g': (double.tryParse(_protein.text.trim()) ?? 0).clamp(0, 1000),
        'client_ref': _ref,
      });
      HapticFeedback.mediumImpact();
      if (mounted) Navigator.pop(context, saved);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e is ApiError ? e.message : 'Could not save it. Check your connection and try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final digits = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')), LengthLimitingTextInputFormatter(6)];
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Quick add', style: AppTypography.headingMedium.copyWith(color: p.text)),
          Text('Know the calories? Type them in.', style: AppTypography.caption.copyWith(color: p.textSecondary)),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              flex: 3,
              child: TextField(
                key: const Key('quick-kcal'),
                controller: _kcal,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: digits,
                style: AppTypography.heading.copyWith(color: p.text),
                decoration: const InputDecoration(labelText: 'Calories', suffixText: 'kcal', border: OutlineInputBorder()),
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _save(),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: TextField(
                key: const Key('quick-protein'),
                controller: _protein,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: digits,
                style: AppTypography.heading.copyWith(color: p.text),
                decoration: const InputDecoration(labelText: 'Protein', hintText: '0', suffixText: 'g', border: OutlineInputBorder()),
              ),
            ),
          ]),
          const SizedBox(height: 10),
          TextField(
            controller: _name,
            maxLength: 60,
            decoration: const InputDecoration(labelText: 'What was it? (optional)', counterText: '', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final s in mealSlots)
              ChoiceChip(label: Text('${s.$3} ${s.$2}'), selected: _slot == s.$1, onSelected: (_) => setState(() => _slot = s.$1)),
          ]),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(_error!, style: AppTypography.caption.copyWith(color: p.error)),
            ),
          const SizedBox(height: 14),
          RepsiButton(
            text: _calories == null ? 'Add calories' : 'Add ${_calories!.round()} kcal',
            isFullWidth: true,
            isLoading: _saving,
            onPressed: _calories == null || _saving ? null : _save,
          ),
        ]),
      ),
    );
  }
}
