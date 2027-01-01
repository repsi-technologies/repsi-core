import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../engine/activity_kind.dart';
import '../engine/run_plan.dart';
import 'shoe_picker.dart';

String goalLabel(double meters) {
  final km = meters / 1000;
  return '${km == km.roundToDouble() ? km.round() : double.parse(km.toStringAsFixed(2))} km';
}

/// How far, what kind of run, which shoes. All optional: Start works without touching any of it.
class RunSetup extends StatelessWidget {
  const RunSetup({super.key, required this.kind, required this.plan, required this.onChanged});
  final ActivityKind kind;
  final RunPlan plan;
  final ValueChanged<RunPlan> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final presets = kind.isCycling ? const [10000.0, 20000.0, 40000.0] : const [3000.0, 5000.0, 10000.0];
    final goal = plan.goalMeters;
    final custom = goal != null && !presets.contains(goal);

    Widget title(String t) => Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(t, style: AppTypography.labelLarge.copyWith(color: p.text)),
        );
    Widget chip(String label, bool selected, VoidCallback onTap) => ChoiceChip(
          label: Text(label),
          selected: selected,
          showCheckmark: false,
          selectedColor: p.primarySoft,
          side: BorderSide(color: selected ? AppColors.primary : p.border),
          onSelected: (_) => onTap(),
        );

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (kind.usesGps) ...[
        title('How far today?'),
        Wrap(spacing: 8, runSpacing: 4, children: [
          chip('Just ${kind.label.toLowerCase()}', goal == null, () => onChanged(plan.withGoal(null))),
          for (final m in presets) chip(goalLabel(m), goal == m, () => onChanged(plan.withGoal(m))),
          chip(custom ? goalLabel(goal) : 'Other', custom, () async {
            final m = await showDialog<double>(context: context, builder: (_) => _GoalDialog(initial: custom ? goal : null));
            if (m != null) onChanged(plan.withGoal(m));
          }),
        ]),
        const SizedBox(height: 14),
      ],
      if (kind.isRun) ...[
        title('What kind of run? (optional)'),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final t in RunType.values)
            Tooltip(message: t.hint, child: chip(t.label, plan.type == t, () => onChanged(plan.withType(plan.type == t ? null : t)))),
        ]),
        const SizedBox(height: 14),
      ],
      if (kind.showsPace) ...[
        ShoeRow(shoeId: plan.shoeId, shoeName: plan.shoeName, onChanged: (id, name) => onChanged(plan.withShoe(id, name))),
        const SizedBox(height: 10),
      ],
    ]);
  }
}

class _GoalDialog extends StatefulWidget {
  const _GoalDialog({this.initial});
  final double? initial;

  @override
  State<_GoalDialog> createState() => _GoalDialogState();
}

class _GoalDialogState extends State<_GoalDialog> {
  late final _km = TextEditingController(text: widget.initial == null ? '' : goalLabel(widget.initial!).split(' ').first);

  @override
  void dispose() {
    _km.dispose();
    super.dispose();
  }

  double? get _meters {
    final km = double.tryParse(_km.text.trim().replaceAll(',', '.'));
    return km == null || km < 0.1 || km > 500 ? null : (km * 1000).roundToDouble();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('How far?'),
        content: TextField(
          controller: _km,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Kilometres', hintText: '7.5'),
          onChanged: (_) => setState(() {}),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: _meters == null ? null : () => Navigator.pop(context, _meters), child: const Text('Set')),
        ],
      );
}
