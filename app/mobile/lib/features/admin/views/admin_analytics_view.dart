import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/api/api_error.dart';
import '../../../shared/widgets/repsi_data_table.dart';
import '../../../shared/widgets/repsi_error_state.dart';
import '../../../shared/widgets/repsi_skeleton.dart';
import '../data/admin_api.dart';
import '../../../app/theme/app_spacing.dart';

/// Platform (SaaS) revenue from `/superadmin/revenue`: collected per month and MRR by plan.
class AdminAnalyticsView extends ConsumerWidget {
  const AdminAnalyticsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final revenue = ref.watch(adminRevenueProvider);
    final money = NumberFormat.compactCurrency(locale: 'en_IN', symbol: '₹', decimalDigits: 1);

    return Scaffold(
      backgroundColor: p.background,
      body: SafeArea(
        child: LayoutBuilder(builder: (context, box) {
          final desktop = box.maxWidth >= 900;
          final gutter = desktop ? 32.0 : 16.0;
          return ListView(
            padding: EdgeInsets.fromLTRB(gutter, desktop ? 28 : 16, gutter, 32),
            children: [
              Text('Revenue', style: AppTypography.heading.copyWith(fontSize: 26, fontWeight: FontWeight.w700, color: p.text)),
              const SizedBox(height: 2),
              Text('Subscription revenue collected by REPSI, last 12 months.',
                  style: AppTypography.bodySmall.copyWith(color: p.textSecondary)),
              const SizedBox(height: 20),
              revenue.when(
                loading: () => const RepsiSkeleton(width: double.infinity, height: 240, borderRadius: BorderRadius.all(Radius.circular(AppSpacing.radiusLg))),
                error: (e, _) => RepsiErrorState(
                  title: 'Couldn\'t load revenue',
                  message: e is ApiError ? e.message : 'Check your connection and try again.',
                  onRetry: () => ref.invalidate(adminRevenueProvider),
                ),
                data: (r) {
                  final months = [for (final m in (r['months'] as List? ?? const [])) Map<String, dynamic>.from(m as Map)];
                  final plans = [for (final m in (r['by_plan'] as List? ?? const [])) Map<String, dynamic>.from(m as Map)];
                  final kpis = Wrap(spacing: 12, runSpacing: 12, children: [
                    _Kpi('MRR', money.format((r['mrr'] as num?) ?? 0)),
                    _Kpi('Collected (12 mo)', money.format((r['total_collected'] as num?) ?? 0)),
                    _Kpi('Paying gyms', '${plans.fold<int>(0, (a, b) => a + ((b['paying'] as num?)?.toInt() ?? 0))}'),
                  ]);
                  final chart = _Card(title: 'Collected per month', child: _MonthBars(months: months, money: money));
                  final table = RepsiDataTable<Map<String, dynamic>>(
                    rows: plans,
                    rowId: (m) => '${m['plan']}',
                    columns: [
                      RepsiColumn(label: 'Plan', flex: 2, cell: (c, m) => Text('${m['plan']}')),
                      RepsiColumn(label: 'Gyms', numeric: true, cell: (c, m) => Text('${m['workspaces']}')),
                      RepsiColumn(label: 'Paying', numeric: true, cell: (c, m) => Text('${m['paying']}')),
                      RepsiColumn(label: 'MRR', numeric: true, cell: (c, m) => Text(money.format((m['mrr'] as num?) ?? 0))),
                    ],
                  );
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      kpis,
                      const SizedBox(height: 16),
                      if (desktop)
                        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Expanded(flex: 3, child: chart),
                          const SizedBox(width: 16),
                          Expanded(flex: 2, child: table),
                        ])
                      else ...[chart, const SizedBox(height: 16), table],
                    ],
                  );
                },
              ),
            ],
          );
        }),
      ),
    );
  }
}

class _Kpi extends StatelessWidget {
  final String label, value;
  const _Kpi(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      constraints: const BoxConstraints(minWidth: 180),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(AppSpacing.radiusCard), border: p.cardBorder),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: AppTypography.caption.copyWith(color: p.textSecondary)),
        const SizedBox(height: 8),
        Text(value, style: AppTypography.heading.copyWith(fontSize: 24, fontWeight: FontWeight.w700, color: p.text)),
      ]),
    );
  }
}

class _Card extends StatelessWidget {
  final String title;
  final Widget child;
  const _Card({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(AppSpacing.radiusCard), border: p.cardBorder),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: AppTypography.body.copyWith(fontWeight: FontWeight.w700, color: p.text)),
        const SizedBox(height: 14),
        child,
      ]),
    );
  }
}

class _MonthBars extends StatelessWidget {
  final List<Map<String, dynamic>> months;
  final NumberFormat money;
  const _MonthBars({required this.months, required this.money});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (months.isEmpty) return Text('No payments yet.', style: AppTypography.bodySmall.copyWith(color: p.textMuted));
    final max = months.map((m) => (m['collected'] as num?)?.toDouble() ?? 0).fold<double>(1, (a, b) => b > a ? b : a);
    return SizedBox(
      height: 200,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final m in months)
            Expanded(
              child: Tooltip(
                message: '${m['label']}: ${money.format((m['collected'] as num?) ?? 0)}',
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                    Container(
                      height: 150 * (((m['collected'] as num?)?.toDouble() ?? 0) / max) + 2,
                      decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.85), borderRadius: BorderRadius.circular(AppSpacing.radiusLg)),
                    ),
                    const SizedBox(height: 6),
                    Text('${m['label']}'.split(' ').first,
                        maxLines: 1, overflow: TextOverflow.clip, style: AppTypography.caption.copyWith(fontSize: 10.5, color: p.textMuted)),
                  ]),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
