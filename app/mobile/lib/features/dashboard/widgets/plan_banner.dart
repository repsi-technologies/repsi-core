import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_version.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../owner_tools/settings/plan_checkout.dart';
import '../providers/dashboard_provider.dart';

/// The business's own Repsi plan, when it needs a look: trial days left, payment due, or not active.
/// The owner can choose a plan from here; a longer trial is only ever given by the Repsi team.
class PlanBanner extends ConsumerStatefulWidget {
  const PlanBanner({super.key});

  @override
  ConsumerState<PlanBanner> createState() => _PlanBannerState();
}

class _PlanBannerState extends ConsumerState<PlanBanner> {
  bool _opening = false;

  Future<void> _choose() async {
    setState(() => _opening = true);
    await openPlanCheckout(context);
    if (mounted) setState(() => _opening = false);
  }

  @override
  Widget build(BuildContext context) {
    final plan = ref.watch(trialStatusProvider).valueOrNull;
    if (plan == null || !plan.showBanner) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final text = plan.isExpired && plan.needsAttention
        ? context.l10n.planNotActive
        : plan.needsAttention
            ? context.l10n.subscriptionNeedsAttention
            : plan.isExpired || plan.daysRemaining <= 0
                ? context.l10n.trialEnded
                : context.l10n.dashTrialDaysLeft(plan.daysRemaining);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkPrimarySoft : context.palette.primarySoft,
          borderRadius: BorderRadius.circular(AppSpacing.radiusDefault),
        ),
        child: LayoutBuilder(builder: (context, box) {
          final message = Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.hourglass_bottom_rounded,
                size: 18, color: isDark ? AppColors.darkPrimaryLight : context.palette.primaryDark),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(text,
                  style: AppTypography.bodySmall.copyWith(color: isDark ? AppColors.darkText : context.palette.text)),
            ),
          ]);
          if (isPlayStoreBuild || !plan.canPay) return message;
          final narrow = box.maxWidth < 520;
          final button = RepsiButton(
            text: context.l10n.choosePlan,
            size: RepsiButtonSize.small,
            isFullWidth: narrow,
            isLoading: _opening,
            onPressed: _opening ? null : _choose,
          );
          return narrow
              ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  message,
                  const SizedBox(height: AppSpacing.md),
                  button,
                ])
              : Row(children: [Expanded(child: message), const SizedBox(width: AppSpacing.lg), button]);
        }),
      ),
    );
  }
}
