import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/api/api_error.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/widgets/photo_banner.dart';
import '../../../shared/widgets/repsi_error_state.dart';
import '../../../shared/widgets/repsi_skeleton.dart';
import '../data/admin_api.dart';
import '../../../app/theme/app_spacing.dart';

/// Platform overview for super admins, from `/superadmin/overview` and `/superadmin/system-health`.
/// Phones: two-column stat grid and stacked panels. Desktop: four-column KPIs, then growth and
/// health side by side.
class AdminDashboardView extends ConsumerWidget {
  const AdminDashboardView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final overview = ref.watch(adminOverviewProvider);
    final health = ref.watch(adminHealthProvider);

    Future<void> refresh() async {
      ref.invalidate(adminOverviewProvider);
      ref.invalidate(adminHealthProvider);
      await ref.read(adminOverviewProvider.future);
    }

    return Scaffold(
      backgroundColor: p.background,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: refresh,
          child: LayoutBuilder(builder: (context, box) {
            final desktop = box.maxWidth >= 900;
            final gutter = desktop ? 32.0 : 16.0;
            return ListView(
              padding: EdgeInsets.fromLTRB(gutter, desktop ? 28 : 16, gutter, 32),
              children: [
                _Header(onRefresh: refresh),
                const SizedBox(height: 24),
                overview.when(
                  loading: () => _loadingGrid(desktop),
                  error: (e, _) => RepsiErrorState(
                    title: 'Couldn\'t load platform metrics',
                    message: e is ApiError ? e.message : context.l10n.commonCheckConnection,
                    onRetry: refresh,
                  ),
                  data: (o) => _Body(overview: o, health: health, desktop: desktop),
                ),
              ],
            );
          }),
        ),
      ),
    );
  }

  Widget _loadingGrid(bool desktop) => Wrap(
        spacing: 12,
        runSpacing: 12,
        children: List.generate(
          desktop ? 8 : 4,
          (_) => const RepsiSkeleton(width: 220, height: 104, borderRadius: BorderRadius.all(Radius.circular(AppSpacing.radiusLg))),
        ),
      );
}

class _Header extends StatelessWidget {
  final VoidCallback onRefresh;
  const _Header({required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    return PhotoBanner(
      photo: 'assets/images/banner_admin.webp',
      wideAlignment: const Alignment(0, 0.4),
      minHeight: 120,
      child: Row(
      children: [
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.l10n.systemAdmin,
                  style: AppTypography.heading.copyWith(fontSize: 30, fontWeight: FontWeight.w700, color: Colors.white)),
              const SizedBox(height: 2),
              Text(context.l10n.platformMetrics, style: AppTypography.bodySmall.copyWith(color: const Color(0xDEFFFFFF))),
            ],
          ),
        ),
        IconButton(tooltip: 'Refresh', onPressed: onRefresh, icon: const Icon(LucideIcons.refreshCw, size: 18, color: Colors.white)),
      ],
    ));
  }
}

class _Body extends StatelessWidget {
  final Map<String, dynamic> overview;
  final AsyncValue<Map<String, dynamic>> health;
  final bool desktop;
  const _Body({required this.overview, required this.health, required this.desktop});

  int _i(String k) => (overview[k] as num?)?.toInt() ?? 0;
  double _d(String k) => (overview[k] as num?)?.toDouble() ?? 0;

  @override
  Widget build(BuildContext context) {
    final money = NumberFormat.compactCurrency(locale: 'en_IN', symbol: '₹', decimalDigits: 1);
    String rupees(double v) => v == 0 ? '₹0' : money.format(v);
    final count = NumberFormat.decimalPattern('en_IN');
    final growth = _d('mrr_growth_pct');
    final stats = [
      _Stat('Gyms', count.format(_i('total_gyms')), '${_i('active_gyms')} active · ${_i('suspended_gyms')} suspended',
          LucideIcons.building2),
      _Stat('Paying gyms', count.format(_i('paid_gyms')), '${_i('trial_gyms')} on trial', LucideIcons.badgeCheck),
      _Stat('Members', count.format(_i('total_members')), '+${_i('new_users_this_month')} new users this month', LucideIcons.users),
      _Stat('Trainers', count.format(_i('total_trainers')), 'Across all gyms', LucideIcons.dumbbell),
      _Stat('Platform revenue', rupees(_d('monthly_revenue')),
          growth == 0 ? 'Same as last month' : '${growth > 0 ? '+' : ''}${growth.toStringAsFixed(1)}% vs last month', LucideIcons.wallet,
          accent: true),
      _Stat('New gyms', count.format(_i('new_gyms_this_month')), 'This month', LucideIcons.trendingUp),
      _Stat('Failed payments', count.format(_i('failed_payments_count')), rupees(_d('failed_payments_amount')),
          LucideIcons.circleAlert,
          warn: _i('failed_payments_count') > 0),
      _Stat('Alerts', count.format(_i('system_alerts')), 'System alerts', LucideIcons.bellRing, warn: _i('system_alerts') > 0),
    ];

    final grid = LayoutBuilder(builder: (context, box) {
      final cols = box.maxWidth >= 1100 ? 4 : (box.maxWidth >= 640 ? 3 : 2);
      const gap = 12.0;
      final w = (box.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [for (final s in stats) SizedBox(width: w, child: _StatCard(stat: s))],
      );
    });

    final growthPanel = _Panel(
      title: 'Gym growth',
      child: _Bars(points: [
        for (final e in (overview['gym_growth_chart'] as List? ?? const []))
          (e['label']?.toString() ?? '', (e['value'] as num?)?.toInt() ?? 0),
      ]),
    );
    final activity = _Panel(
      title: 'Recent activity',
      child: _Activity(items: [for (final e in (overview['recent_activities'] as List? ?? const [])) Map<String, dynamic>.from(e as Map)]),
    );
    final healthPanel = _Panel(title: 'System health', child: _Health(health: health));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        grid,
        const SizedBox(height: 20),
        if (desktop)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 3, child: Column(children: [growthPanel, const SizedBox(height: 16), activity])),
              const SizedBox(width: 16),
              Expanded(flex: 2, child: healthPanel),
            ],
          )
        else ...[
          healthPanel,
          const SizedBox(height: 16),
          growthPanel,
          const SizedBox(height: 16),
          activity,
        ],
      ],
    );
  }
}

class _Stat {
  final String label, value, sub;
  final IconData icon;
  final bool accent, warn;
  const _Stat(this.label, this.value, this.sub, this.icon, {this.accent = false, this.warn = false});
}

class _StatCard extends StatelessWidget {
  final _Stat stat;
  const _StatCard({required this.stat});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final valueColor = stat.warn ? p.warning : (stat.accent ? (context.isDarkMode ? AppColors.primaryBright : p.primaryDark) : p.text);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(AppSpacing.radiusCard), border: p.cardBorder),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(child: Text(stat.label, style: AppTypography.caption.copyWith(color: p.textSecondary, fontSize: 12.5))),
            Icon(stat.icon, size: 16, color: p.textMuted),
          ]),
          const SizedBox(height: 10),
          Text(stat.value,
              style: AppTypography.heading.copyWith(
                  fontSize: 24, fontWeight: FontWeight.w700, color: valueColor, fontFeatures: const [FontFeature.tabularFigures()])),
          const SizedBox(height: 4),
          Text(stat.sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.caption.copyWith(color: p.textMuted, fontSize: 12)),
        ],
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  final String title;
  final Widget child;
  const _Panel({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(AppSpacing.radiusCard), border: p.cardBorder),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTypography.body.copyWith(fontWeight: FontWeight.w700, color: p.text)),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _Bars extends StatelessWidget {
  final List<(String, int)> points;
  const _Bars({required this.points});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (points.isEmpty) return Text('No data yet.', style: AppTypography.bodySmall.copyWith(color: p.textMuted));
    final max = points.map((e) => e.$2).fold<int>(1, (a, b) => b > a ? b : a);
    return SizedBox(
      height: 160,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final (label, value) in points)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text('$value', style: AppTypography.caption.copyWith(fontSize: 11, color: p.textSecondary)),
                    const SizedBox(height: 4),
                    Container(
                      height: 110 * (value / max) + 2,
                      decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.85), borderRadius: BorderRadius.circular(AppSpacing.radiusLg)),
                    ),
                    const SizedBox(height: 6),
                    Text(label, maxLines: 1, overflow: TextOverflow.clip, style: AppTypography.caption.copyWith(fontSize: 11, color: p.textMuted)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Audit details are stored as JSON; an admin only needs who did it.
String _activityDetail(Object? raw) {
  final text = '${raw ?? ''}'.trim();
  if (!text.startsWith('{')) return text;
  return RegExp(r'"email"\s*:\s*"([^"]+)"').firstMatch(text)?.group(1) ?? '';
}

String _activityTime(Object? raw) {
  final at = DateTime.tryParse('${raw ?? ''}')?.toLocal();
  return at == null ? '${raw ?? ''}' : DateFormat('d MMM, h:mm a').format(at);
}

class _Activity extends StatelessWidget {
  final List<Map<String, dynamic>> items;
  const _Activity({required this.items});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (items.isEmpty) return Text('Nothing recent.', style: AppTypography.bodySmall.copyWith(color: p.textMuted));
    return Column(
      children: [
        for (final e in items.take(8))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(margin: const EdgeInsets.only(top: 6), width: 6, height: 6, decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${e['title'] ?? ''}', style: AppTypography.bodySmall.copyWith(color: p.text, fontWeight: FontWeight.w600)),
                      if (_activityDetail(e['subtitle']) case final detail when detail.isNotEmpty)
                        Text(detail, style: AppTypography.caption.copyWith(color: p.textSecondary)),
                    ],
                  ),
                ),
                Text(_activityTime(e['timestamp']), style: AppTypography.caption.copyWith(color: p.textMuted, fontSize: 11)),
              ],
            ),
          ),
      ],
    );
  }
}

class _Health extends StatelessWidget {
  final AsyncValue<Map<String, dynamic>> health;
  const _Health({required this.health});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return health.when(
      loading: () => const RepsiSkeleton(width: double.infinity, height: 120, borderRadius: BorderRadius.all(Radius.circular(AppSpacing.radiusLg))),
      error: (e, _) => Text(e is ApiError ? e.message : 'Health checks unavailable.', style: AppTypography.bodySmall.copyWith(color: p.textSecondary)),
      data: (h) {
        final metrics = [for (final m in (h['metrics'] as List? ?? const [])) Map<String, dynamic>.from(m as Map)];
        Color tone(String s) => switch (s) {
              'HEALTHY' || 'CONFIGURED' => p.success,
              'DEGRADED' || 'NOT_CONFIGURED' => p.warning,
              'DOWN' => p.error,
              _ => p.textMuted,
            };
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(Icons.circle, size: 10, color: tone('${h['overall_status']}'.toUpperCase())),
              const SizedBox(width: 8),
              Text('Overall: ${h['overall_status'] ?? 'unknown'}', style: AppTypography.bodySmall.copyWith(color: p.text, fontWeight: FontWeight.w600)),
            ]),
            const SizedBox(height: 10),
            for (final m in metrics)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(padding: const EdgeInsets.only(top: 4), child: Icon(Icons.circle, size: 8, color: tone('${m['status']}'))),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${m['component']}', style: AppTypography.bodySmall.copyWith(color: p.text, fontWeight: FontWeight.w600)),
                          Text('${m['details']}', style: AppTypography.caption.copyWith(color: p.textSecondary)),
                        ],
                      ),
                    ),
                    Text('${m['status']}'.replaceAll('_', ' ').toLowerCase(),
                        style: AppTypography.caption.copyWith(color: tone('${m['status']}'), fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
