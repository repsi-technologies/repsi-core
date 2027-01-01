import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../shared/widgets/dash_widgets.dart';
import '../../activity/engine/activity_kind.dart';
import '../../activity/views/record_view.dart';
import '../../workouts/start_workout.dart';
import '../providers/physique_provider.dart';
import 'physique_view.dart';

/// Today's run and lift from the weekly plan, on the Activity tab. Without a goal it offers one.
class PhysiqueTodayCard extends ConsumerWidget {
  const PhysiqueTodayCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(physiqueProvider).valueOrNull;
    if (data == null || data['eligibility'] == 'under_18') return const SizedBox.shrink();
    void open(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w)).then((_) => ref.invalidate(physiqueProvider));

    if (data['goal'] == null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: DashCard(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: DashListRow(
            icon: LucideIcons.target,
            title: 'Set a six-pack goal',
            subtitle: 'A weekly run and lift plan, and a check that it is working',
            onTap: () => open(const PhysiqueView()),
          ),
        ),
      );
    }

    final p = context.palette;
    final today = Map<String, dynamic>.from(data['today'] as Map);
    final run = today['run'] as String?, lift = today['lift'] as String?;
    final runDone = today['run_done'] == true, liftDone = today['lift_done'] == true;
    Widget task(String label, bool done, String action, VoidCallback start) => Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Row(children: [
            Icon(done ? LucideIcons.circleCheck : LucideIcons.circle, size: 20, color: done ? p.success : p.textMuted, semanticLabel: done ? 'Done' : 'To do'),
            const SizedBox(width: 10),
            Expanded(child: Text(label, style: AppTypography.body.copyWith(color: done ? p.textSecondary : p.text))),
            if (!done) TextButton(onPressed: start, child: Text(action)),
          ]),
        );
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DashCard(
        onTap: () => open(const PhysiqueView()),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(describeDay(today) == 'Rest day' ? 'Rest day today' : 'Today\'s plan', style: AppTypography.labelLarge.copyWith(color: p.text))),
            Text((data['verdict'] as Map)['title'] as String, style: AppTypography.caption.copyWith(color: p.textSecondary)),
            const SizedBox(width: 4),
            Icon(LucideIcons.chevronRight, size: 16, color: p.textMuted),
          ]),
          if (run != null) task(runLabels[run]!, runDone, 'Start run', () => open(const RecordView(initialKind: ActivityKind.run))),
          if (lift != null) task(liftLabels[lift]!, liftDone, 'Start workout', () => startWorkout(context, ref).then((_) => ref.invalidate(physiqueProvider))),
          if (today['core'] == true)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text('Finish with 10 minutes of core.', style: AppTypography.bodySmall.copyWith(color: p.textSecondary)),
            ),
        ]),
      ),
    );
  }
}
