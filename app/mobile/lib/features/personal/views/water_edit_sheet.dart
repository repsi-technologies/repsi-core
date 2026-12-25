import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/api/api_time.dart';
import '../data/personal_repository.dart';
import '../providers/personal_provider.dart';
import '../../../app/theme/app_spacing.dart';

/// Today's water: every glass logged (remove a wrong one), quick and custom amounts, and the goal.
Future<void> showWaterEditSheet(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.palette.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppSpacing.radiusSheet))),
      builder: (_) => const _WaterEditSheet(),
    );

class _WaterEditSheet extends ConsumerStatefulWidget {
  const _WaterEditSheet();

  @override
  ConsumerState<_WaterEditSheet> createState() => _WaterEditSheetState();
}

class _WaterEditSheetState extends ConsumerState<_WaterEditSheet> {
  List<Map<String, dynamic>> _entries = const [];
  int _goal = 2500;
  bool _loading = true;
  bool _busy = false;
  String? _error;
  final _custom = TextEditingController();

  int get _total => _entries.fold(0, (s, e) => s + ((e['amount_ml'] as num?)?.toInt() ?? 0));

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final day = await ref.read(personalRepositoryProvider).fetchNutritionDay();
      final water = Map<String, dynamic>.from((day['water'] as Map?) ?? const {});
      if (!mounted) return;
      setState(() {
        _entries = [for (final e in (water['entries'] as List? ?? const [])) Map<String, dynamic>.from(e as Map)];
        _goal = (water['goal_ml'] as num?)?.toInt() ?? 2500;
        _loading = false;
        _error = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = "Couldn't load today's water. Check your connection.";
        });
      }
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      await _load();
      await ref.read(personalFitnessProvider.notifier).refreshAll();
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Couldn't save. Try again.")));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _add(int ml) => _run(() async {
        HapticFeedback.lightImpact();
        await ref.read(personalRepositoryProvider).logWater({
          'amount_ml': ml,
          'client_ref': 'water-${DateTime.now().microsecondsSinceEpoch}',
        });
      });

  Future<void> _remove(String id) => _run(() => ref.read(personalRepositoryProvider).deleteWaterLog(id));

  Future<void> _editGoal() async {
    final ctl = TextEditingController(text: '$_goal');
    final goal = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Daily water goal'),
        content: TextField(
          controller: ctl,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(suffixText: 'ml', helperText: 'Most adults: 2000–3500 ml'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              final v = int.tryParse(ctl.text);
              if (v != null && v >= 500 && v <= 8000) Navigator.pop(ctx, v);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (goal == null) return;
    await _run(() => ref.read(personalRepositoryProvider).updateProfile({'daily_water_goal_ml': goal}));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final nf = NumberFormat.decimalPattern('en_IN');
    final time = DateFormat.jm();
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(
          child: Container(width: 40, height: 4, decoration: BoxDecoration(color: p.border, borderRadius: BorderRadius.circular(2))),
        ),
        const SizedBox(height: 16),
        Row(children: [
          const Icon(LucideIcons.glassWater, color: AppColors.water),
          const SizedBox(width: 8),
          Expanded(child: Text("Today's water", style: AppTypography.headingSmall.copyWith(color: p.text))),
          TextButton.icon(
            onPressed: _busy ? null : _editGoal,
            icon: const Icon(LucideIcons.target, size: 16),
            label: Text('Goal ${nf.format(_goal)} ml'),
          ),
        ]),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
          child: LinearProgressIndicator(
            value: _goal > 0 ? (_total / _goal).clamp(0.0, 1.0) : 0,
            minHeight: 10,
            color: AppColors.water,
            backgroundColor: p.surfaceSubtle,
          ),
        ),
        const SizedBox(height: 6),
        Text('${nf.format(_total)} of ${nf.format(_goal)} ml', style: AppTypography.caption.copyWith(color: p.textSecondary)),
        const SizedBox(height: 16),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final ml in const [100, 250, 500, 750, 1000])
            ActionChip(
              avatar: const Icon(LucideIcons.plus, size: 14, color: AppColors.water),
              label: Text(ml >= 1000 ? '1 L' : '$ml ml'),
              onPressed: _busy ? null : () => _add(ml),
            ),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: TextField(
              controller: _custom,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(labelText: 'Other amount', suffixText: 'ml', isDense: true, border: OutlineInputBorder()),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: _busy
                ? null
                : () {
                    final v = int.tryParse(_custom.text);
                    if (v == null || v <= 0 || v > 5000) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter 1 to 5000 ml.')));
                      return;
                    }
                    _custom.clear();
                    _add(v);
                  },
            child: const Text('Add'),
          ),
        ]),
        const SizedBox(height: 16),
        Text('Logged today', style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        if (_loading)
          const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()))
        else if (_error != null)
          Padding(padding: const EdgeInsets.all(12), child: Text(_error!, style: TextStyle(color: p.error)))
        else if (_entries.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text('Nothing yet. Add your first glass above.', style: AppTypography.body.copyWith(color: p.textSecondary)),
          )
        else
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 260),
            child: ListView(shrinkWrap: true, children: [
              for (final e in _entries.reversed)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  leading: const Icon(LucideIcons.droplet, color: AppColors.water, size: 18),
                  title: Text('${nf.format((e['amount_ml'] as num?)?.toInt() ?? 0)} ml', style: TextStyle(color: p.text, fontWeight: FontWeight.w600)),
                  subtitle: parseApiDateTime(e['created_at']) == null
                      ? null
                      : Text(time.format(parseApiDateTime(e['created_at'])!.toLocal()), style: TextStyle(color: p.textMuted)),
                  trailing: IconButton(
                    tooltip: 'Remove',
                    icon: Icon(LucideIcons.trash2, size: 18, color: p.error),
                    onPressed: _busy ? null : () => _remove(e['id'].toString()),
                  ),
                ),
            ]),
          ),
      ]),
    );
  }
}
