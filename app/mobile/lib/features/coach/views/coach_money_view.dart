import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/routes/route_names.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/widgets/dash_widgets.dart';
import '../../../shared/widgets/repsi_empty_state.dart';
import '../../../shared/widgets/repsi_error_state.dart';
import '../../../shared/widgets/repsi_skeleton.dart';
import '../../owner_tools/finance_tools/owner_finance_tools_view.dart';
import '../../owner_tools/finance_tools/owner_tools_common.dart' show errorText, formatMoney, parseDay;
import '../../owner_tools/offers/owner_offers_view.dart';
import '../../owner_tools/records/gym_records_views.dart' show MemberPaymentSettingsView;
import '../../tools_off/tools_off.dart';
import '../coach_api.dart';
import '../coach_widgets.dart';
import 'coach_client_view.dart';

/// What came in this month, who still owes, and how clients pay.
class CoachMoneyView extends ConsumerWidget {
  const CoachMoneyView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n, p = context.palette;
    final today = ref.watch(coachTodayProvider);
    return Scaffold(
      backgroundColor: p.background,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(coachTodayProvider);
            await ref.read(coachTodayProvider.future).then((_) {}, onError: (_) {});
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(AppSpacing.pageHorizontalPadding, 16, AppSpacing.pageHorizontalPadding, 32),
            children: [
              DashPageHeader(l.coachNavMoney),
              ...today.when(
                skipLoadingOnReload: true,
                loading: () => const [RepsiSkeleton(height: 150)],
                error: (e, _) => [RepsiErrorState(message: errorText(e, l.errorGeneric), onRetry: () => ref.invalidate(coachTodayProvider))],
                data: (t) => [
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(color: AppColors.ink, borderRadius: BorderRadius.circular(AppSpacing.radiusCard)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(l.coachEarned(DateFormat.MMMM(L10n.localeName).format(DateTime.now())),
                          style: AppTypography.bodySmall.copyWith(color: AppColors.tealSoft)),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: AnimatedCount(
                            value: t.collectedThisMonth.round(), format: formatMoney, style: AppTypography.display.copyWith(color: Colors.white, fontSize: 42)),
                      ),
                      const SizedBox(height: 10),
                      Text('${l.coachToCollect}: ${formatMoney(t.feesDueTotal)}',
                          style: AppTypography.bodySmall.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
                    ]),
                  ),
                  const SizedBox(height: 24),
                  DashSectionHeader(l.coachToCollect),
                  const SizedBox(height: 10),
                  if (t.feesDue.isEmpty)
                    RepsiEmptyState(icon: LucideIcons.circleCheck, title: l.coachNothingDue, message: l.coachNothingDueHint)
                  else
                    DashCard(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(children: [
                        for (final d in t.feesDue)
                          NeedsYouRow(
                            name: '${d['name']}',
                            reason: [
                              formatMoney(d['amount'] as num? ?? 0),
                              if (parseDay(d['due_date']) != null) l.coachDueOn(DateFormat.MMMd(L10n.localeName).format(parseDay(d['due_date'])!)),
                            ].join(', '),
                            action: l.coachRemind,
                            onAction: () => openWhatsApp(context, d['phone'] as String?,
                                l.coachFeeMessage('${d['name']}'.split(' ').first, formatMoney(d['amount'] as num? ?? 0))),
                            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                                builder: (_) => CoachClientView(memberId: '${d['member_id']}', name: '${d['name']}'))),
                          ),
                      ]),
                    ),
                ],
              ),
              const SizedBox(height: 24),
              DashCard(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(children: [
                  DashListRow(icon: LucideIcons.badgeCheck, title: l.coachApprovals, subtitle: l.coachApprovalsHint, onTap: () => context.push(RouteNames.paymentApprovals)),
                  DashListRow(icon: LucideIcons.wallet, title: l.coachHowPaid, subtitle: l.coachHowPaidHint,
                      onTap: () => openTool(context, 'payments', const MemberPaymentSettingsView())),
                  DashListRow(icon: LucideIcons.package, title: l.coachPackages, subtitle: l.coachPackagesHint, onTap: () => context.push(RouteNames.membershipPlans)),
                  DashListRow(icon: LucideIcons.receipt, title: l.coachReceipts, onTap: () => openTool(context, 'payments', const OwnerFinanceToolsView())),
                  DashListRow(icon: LucideIcons.ticketPercent, title: l.coachOffers, onTap: () => openTool(context, 'offers', const OwnerOffersView())),
                ]),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
