import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/routes/route_names.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/widgets/dash_widgets.dart';
import '../../../shared/widgets/photo_banner.dart';
import '../../owner_tools/records/gym_records_views.dart' show DietPlansView;
import '../../owner_tools/workouts/owner_workouts_view.dart';
import '../../tools_off/tools_off.dart';

/// What the trainer writes once and gives to many clients: workout programs, diet plans, packages.
class CoachPlansView extends StatelessWidget {
  const CoachPlansView({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, p = context.palette;
    return Scaffold(
      backgroundColor: p.background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.pageHorizontalPadding, 16, AppSpacing.pageHorizontalPadding, 32),
          children: [
            DashPageHeader(l.coachNavPlans, subtitle: l.coachPlansHint),
            for (final (photo, title, text, open) in [
              ('assets/images/goals/strength.jpg', l.coachWorkouts, l.coachWorkoutsHint, () => openTool(context, 'workouts', const OwnerWorkoutsView())),
              ('assets/images/goals/fat_loss.jpg', l.coachDiets, l.coachDietsHint, () => openTool(context, 'diet_plans', const DietPlansView())),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Semantics(
                  button: true,
                  child: GestureDetector(
                    onTap: open,
                    child: PhotoBanner(
                      photo: photo,
                      minHeight: 150,
                      padding: const EdgeInsets.all(18),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.end, children: [
                        Text(title, style: AppTypography.headingMedium.copyWith(color: Colors.white)),
                        Text(text, style: AppTypography.bodySmall.copyWith(color: Colors.white)),
                      ]),
                    ),
                  ),
                ),
              ),
            DashCard(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: DashListRow(icon: LucideIcons.package, title: l.coachPackages, subtitle: l.coachPackagesHint,
                  onTap: () => context.push(RouteNames.membershipPlans)),
            ),
          ],
        ),
      ),
    );
  }
}
