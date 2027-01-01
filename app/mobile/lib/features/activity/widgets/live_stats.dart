import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../engine/run_plan.dart';
import '../recording/activity_recorder.dart';
import 'activity_format.dart';
import 'run_setup.dart';

/// The whole screen while moving: numbers big enough to read mid-stride, no map.
class LiveStats extends StatelessWidget {
  const LiveStats({super.key, required this.state, required this.plan, this.steps});
  final RecorderState state;
  final RunPlan plan;
  final int? steps;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = state;
    final gps = s.kind.usesGps;
    final pace = s.kind.showsPace;
    final goal = plan.goalMeters;
    final clock = formatClock(s.elapsedSeconds);

    final cells = <(String, String, String)>[
      if (gps) ('Time', clock, ''),
      if (gps && pace) ...[
        ('Average', formatPace(s.avgPace), '/km'),
        ('This km', formatPace(s.kmPace), '/km'),
        ('Last km', formatPace(s.lastKmPace), '/km'),
      ] else if (gps) ...[
        ('Speed', formatKmh(s.currentSpeed), 'km/h'),
        ('Average', formatKmh(s.avgSpeed), 'km/h'),
      ],
      // Steps come from the phone's own counter. No reading, no number.
      if (steps != null && pace) ('Steps', '$steps', ''),
      if (gps) ('Climb', '${s.elevationGain.round()}', 'm'),
    ];

    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (plan.type != null)
        Text('${plan.type!.label} ${s.kind.label.toLowerCase()}',
            textAlign: TextAlign.center, style: AppTypography.labelLarge.copyWith(color: p.textSecondary)),
      Semantics(
        label: gps ? 'Distance ${formatKm(s.distance)} kilometres' : 'Time ${spokenDuration(s.elapsedSeconds)}',
        excludeSemantics: true,
        child: Column(children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(gps ? formatKm(s.distance) : clock,
                style: AppTypography.display
                    .copyWith(fontSize: 112, height: 1.1, fontFeatures: const [FontFeature.tabularFigures()], color: p.text)),
          ),
          Text(gps ? 'kilometres' : 'time', style: AppTypography.body.copyWith(fontSize: 18, color: p.textSecondary)),
        ]),
      ),
      if (goal != null && gps) ...[
        const SizedBox(height: 16),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: (s.distance / goal).clamp(0.0, 1.0),
            minHeight: 8,
            color: AppColors.primary,
            backgroundColor: p.surfaceSubtle,
          ),
        ),
        const SizedBox(height: 6),
        Text(s.distance >= goal ? 'Goal reached: ${goalLabel(goal)}' : '${formatKm(goal - s.distance)} km left of ${goalLabel(goal)}',
            textAlign: TextAlign.center, style: AppTypography.labelLarge.copyWith(fontSize: 16, color: p.text)),
      ],
      const SizedBox(height: 20),
      for (var i = 0; i < cells.length; i += 2)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(children: [
            _Cell(cells[i]),
            if (i + 1 < cells.length) ...[const SizedBox(width: 12), _Cell(cells[i + 1])],
          ]),
        ),
    ]);
  }
}

class _Cell extends StatelessWidget {
  const _Cell(this.cell);
  final (String, String, String) cell;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (label, value, unit) = cell;
    return Expanded(
      child: Semantics(
        label: '$label $value $unit',
        excludeSemantics: true,
        child: Column(children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value,
                style: AppTypography.heading.copyWith(
                    fontSize: 40, height: 1.1, fontWeight: FontWeight.w700, fontFeatures: const [FontFeature.tabularFigures()], color: p.text)),
          ),
          Text(unit.isEmpty ? label : '$label $unit',
              maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.body.copyWith(fontSize: 15, color: p.textSecondary)),
        ]),
      ),
    );
  }
}
