import '../../personal/views/mode_toggle.dart';
import '../../owner_tools/owner_tools.dart';
import '../../owner_tools/finance_tools/owner_finance_tools_api.dart';
import '../../owner_tools/finance_tools/owner_finance_tools_view.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../app/routes/route_names.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../shared/models/dashboard_metrics_model.dart';
import '../../../shared/widgets/photo_banner.dart';
import '../../../shared/widgets/dash_widgets.dart';
import '../../../shared/widgets/live_dot.dart';
import '../../../shared/widgets/repsi_avatar.dart';
import '../../../shared/widgets/repsi_error_state.dart';
import '../../../shared/widgets/repsi_payment_badge.dart';
import '../../../shared/widgets/repsi_skeleton.dart';
import '../../../shared/widgets/scan_art.dart';
import '../../auth/providers/auth_provider.dart';
import '../../notifications/providers/notification_provider.dart';
import '../../workspaces/providers/workspace_provider.dart';
import '../providers/dashboard_provider.dart';
import 'owner_search_modal.dart';
import '../../../l10n/l10n.dart';
import '../../../app/theme/repsi_palette.dart';

final _inr = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);

/// Owner home: today's numbers from /dashboard/metrics, who is in the gym from
/// /attendance/currently-inside, and alerts built only from those real figures.
class DashboardView extends ConsumerStatefulWidget {
  const DashboardView({super.key});

  @override
  ConsumerState<DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends ConsumerState<DashboardView> {
  Future<void> _refresh() async {
    ref.invalidate(ownerDuesProvider);
    ref.invalidate(currentlyInsideProvider);
    ref.invalidate(trialStatusProvider);
    await ref.read(dashboardProvider.notifier).fetchMetrics();
  }

  void _openSearch() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const OwnerSearchModal(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final c = _Palette(isDark);
    final auth = ref.watch(authProvider);
    final gymName = ref.watch(workspaceProvider).activeWorkspace?.name ?? auth.user?.gymName ?? context.l10n.yourGym;
    final dash = ref.watch(dashboardProvider);
    final metrics = dash.metrics;
    final desktop = MediaQuery.sizeOf(context).width >= 1024;
    final gutter = desktop ? AppSpacing.xxxl : AppSpacing.xl;

    return Scaffold(
      backgroundColor: c.canvas,
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: _refresh,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(gutter, desktop ? AppSpacing.xxl : AppSpacing.md, gutter, 0),
                sliver: SliverToBoxAdapter(
                  child: _Header(
                    gymName: gymName,
                    userName: auth.user?.fullName ?? '',
                    avatarUrl: auth.user?.avatarUrl,
                    unread: ref.watch(notificationProvider).unreadCount,
                    onSearch: _openSearch,
                    metrics: metrics,
                    palette: c,
                  ),
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(gutter, AppSpacing.lg, gutter, AppSpacing.xxxl),
                sliver: SliverList.list(
                  children: [
                    const _TrialBanner(),
                    if (metrics == null && dash.isLoading)
                      ..._loading()
                    else if (metrics == null)
                      RepsiErrorState(
                        title: context.l10n.errorLoadDashboardTitle,
                        message: dash.errorMessage ?? context.l10n.commonCheckConnection,
                        onRetry: _refresh,
                      )
                    else
                      LayoutBuilder(
                        builder: (context, box) => box.maxWidth >= 880
                            ? _desktopGrid(metrics, c, isDark)
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: _phoneColumn(metrics, c, isDark),
                              ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Phones: one column, most important first.
  List<Widget> _phoneColumn(DashboardMetricsModel metrics, _Palette c, bool isDark) => [
        const ModeToggle(minSpaces: 2),
        _RevenueCard(metrics: metrics, palette: c),
        const SizedBox(height: AppSpacing.md),
        _DuesCard(palette: c),
        ..._attention(metrics, c, isDark),
        const SizedBox(height: AppSpacing.xl),
        _QuickActions(palette: c),
        const SizedBox(height: AppSpacing.xl),
        _InsideNowSection(palette: c),
        const SizedBox(height: AppSpacing.xl),
        _StatGrid(metrics: metrics, palette: c),
        const SizedBox(height: AppSpacing.xxl),
        _SectionTitle(context.l10n.checkIns, trailing: metrics.checkinsThisWeek > 0 ? context.l10n.dashPeakHour(metrics.attendancePeakHour) : null, palette: c),
        _AttendanceChart(points: metrics.attendanceChart, palette: c),
        _BirthdaysSection(people: metrics.birthdaysToday, palette: c),
        _MembersSection(breakdown: metrics.breakdown, palette: c),
        const SizedBox(height: AppSpacing.xxl),
        _SectionTitle(context.l10n.gymManage, palette: c),
        _ManageGrid(palette: c),
      ];

  /// Desktop: money and trends on the left, today and actions on the right, so the whole day
  /// fits on one screen instead of a phone column stretched across a monitor.
  Widget _desktopGrid(DashboardMetricsModel metrics, _Palette c, bool isDark) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const ModeToggle(minSpaces: 2),
                _RevenueCard(metrics: metrics, palette: c),
                const SizedBox(height: AppSpacing.xxl),
                _SectionTitle(context.l10n.checkIns,
                    trailing: metrics.checkinsThisWeek > 0 ? context.l10n.dashPeakHour(metrics.attendancePeakHour) : null, palette: c),
                _AttendanceChart(points: metrics.attendanceChart, palette: c),
                _MembersSection(breakdown: metrics.breakdown, palette: c),
                const SizedBox(height: AppSpacing.xxl),
                _InsideNowSection(palette: c),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xxl),
          Expanded(
            flex: 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _DuesCard(palette: c),
                const SizedBox(height: AppSpacing.md),
                _StatGrid(metrics: metrics, palette: c),
                ..._attention(metrics, c, isDark),
                const SizedBox(height: AppSpacing.xxl),
                _QuickActions(palette: c),
                _BirthdaysSection(people: metrics.birthdaysToday, palette: c),
                const SizedBox(height: AppSpacing.xxl),
                _SectionTitle(context.l10n.gymManage, palette: c),
                _ManageGrid(palette: c),
              ],
            ),
          ),
        ],
      );

  List<Widget> _attention(DashboardMetricsModel metrics, _Palette c, bool isDark) => [
        if (metrics.expiringMemberships > 0 || metrics.pendingJoinRequests > 0) ...[
          const SizedBox(height: AppSpacing.xxl),
          _SectionTitle(context.l10n.needsAttention, palette: c),
        ],
        if (metrics.pendingJoinRequests > 0) ...[
          _AttentionRow(
            icon: Icons.how_to_reg_rounded,
            tone: AppColors.primary,
            title: metrics.pendingJoinRequests == 1
                ? '1 person wants to join'
                : '${metrics.pendingJoinRequests} people want to join',
            subtitle: context.l10n.uiReviewJoin,
            onTap: () => context.push(RouteNames.gymJoin),
            palette: c,
          ),
          if (metrics.expiringMemberships > 0) const SizedBox(height: AppSpacing.sm),
        ],
        if (metrics.expiringMemberships > 0) ...[
          _AttentionRow(
            icon: Icons.event_busy_rounded,
            tone: isDark ? AppColors.darkWarning : context.palette.warning,
            title: context.l10n.dashExpiringSoon(metrics.expiringMemberships),
            subtitle: context.l10n.remindToRenew,
            onTap: () => context.go(RouteNames.members),
            palette: c,
          ),
        ],
      ];

  List<Widget> _loading() => [
        const RepsiSkeleton(width: double.infinity, height: 148, borderRadius: BorderRadius.all(Radius.circular(AppSpacing.radiusCard))),
        const SizedBox(height: AppSpacing.md),
        const RepsiSkeleton(width: double.infinity, height: 84, borderRadius: BorderRadius.all(Radius.circular(AppSpacing.radiusCard))),
        const SizedBox(height: AppSpacing.xxl),
        RepsiSkeleton.chartSkeleton(),
      ];
}

/// Theme-aware colours used throughout the dashboard.
class _Palette {
  final bool dark;
  const _Palette(this.dark);

  Color get canvas => dark ? AppColors.darkBackground : AppColors.background;
  Color get surface => dark ? AppColors.darkSurface : AppColors.surface;
  Color get border => dark ? AppColors.darkBorder : AppColors.border;
  Color get text => dark ? AppColors.darkText : AppColors.text;
  Color get secondary => dark ? AppColors.darkTextSecondary : AppColors.textSecondary;
  Color get success => dark ? AppColors.darkSuccess : AppColors.success;
  Color get error => dark ? AppColors.darkError : AppColors.error;
  Color get accentText => dark ? AppColors.darkPrimaryLight : AppColors.primaryDark;
}

class _Surface extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final _Palette palette;

  const _Surface({required this.child, required this.palette, this.padding = const EdgeInsets.all(AppSpacing.lg)});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        border: palette.dark ? Border.all(color: palette.border) : null,
      ),
      child: child,
    );
  }
}

class _Header extends StatelessWidget {
  final String gymName;
  final String userName;
  final String? avatarUrl;
  final int unread;
  final VoidCallback onSearch;
  final DashboardMetricsModel? metrics;
  final _Palette palette;

  const _Header({
    this.metrics,
    required this.gymName,
    required this.userName,
    required this.avatarUrl,
    required this.unread,
    required this.onSearch,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final greeting = now.hour < 12 ? context.l10n.greetingMorning : (now.hour < 17 ? context.l10n.greetingAfternoon : context.l10n.greetingEvening);
    final first = userName.trim().split(' ').first;
    const onPhoto = Colors.white;
    return PhotoBanner(
      photo: 'assets/images/banner_owner.webp',
      alignment: const Alignment(0, -0.1),
      minHeight: MediaQuery.sizeOf(context).width >= 1024 ? 132 : 104,
      padding: const EdgeInsets.fromLTRB(20, 16, 8, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                first.isEmpty
                    ? context.l10n.dashGreetingLine(greeting, DateFormat('EEE d MMM', L10n.localeName).format(now))
                    : context.l10n.dashGreetingNameLine(greeting, first, DateFormat('EEE d MMM', L10n.localeName).format(now)),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.caption.copyWith(color: AppColors.inkTextSecondary),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: context.l10n.commonSearch,
          onPressed: onSearch,
          icon: const Icon(Icons.search_rounded, color: onPhoto),
        ),
        IconButton(
          tooltip: unread > 0 ? context.l10n.dashNotificationsUnread(unread) : context.l10n.commonNotifications,
          onPressed: () => context.push(RouteNames.notifications),
          icon: Badge(
            isLabelVisible: unread > 0,
            label: Text(unread > 9 ? '9+' : '$unread'),
            child: const Icon(Icons.notifications_none_rounded, color: onPhoto),
          ),
        ),
        Semantics(
          button: true,
          label: context.l10n.accountAndSettings,
          child: InkWell(
            onTap: () => context.go(RouteNames.more),
            customBorder: const CircleBorder(),
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: RepsiAvatar(name: userName, imageUrl: avatarUrl, size: 34),
            ),
          ),
        ),
        ]),
        const SizedBox(height: 2),
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: Semantics(
            header: true,
            child: Text(
              gymName,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.heading.copyWith(color: onPhoto, fontSize: 24, height: 1.15, fontWeight: FontWeight.w700),
            ),
          ),
        ),
        if (metrics != null) ...[
          const SizedBox(height: 22),
          _LiveCount(metrics!),
        ],
      ]),
    );
  }
}

/// "34 in the gym now", on the photo at the top. The dot breathes while people are inside.
class _LiveCount extends StatelessWidget {
  final DashboardMetricsModel metrics;
  const _LiveCount(this.metrics);

  @override
  Widget build(BuildContext context) => Semantics(
        label: '${context.l10n.commonInTheGymNow}: ${metrics.insideNow}. ${context.l10n.checkInsToday}: ${metrics.todayAttendance}',
        excludeSemantics: true,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          AnimatedCount(
            value: metrics.insideNow,
            style: AppTypography.display.copyWith(
                fontSize: 52, height: 1, color: Colors.white, fontFeatures: const [FontFeature.tabularFigures()]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  LiveDot(on: metrics.insideNow > 0),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(context.l10n.commonInTheGymNow,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodySmall.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
                  ),
                ]),
                Text('${context.l10n.checkInsToday}: ${metrics.todayAttendance}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.caption.copyWith(color: AppColors.inkTextSecondary)),
              ]),
            ),
          ),
        ]),
      );
}

class _TrialBanner extends ConsumerWidget {
  const _TrialBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trial = ref.watch(trialStatusProvider).valueOrNull;
    if (trial == null || !trial.showBanner) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final days = trial.daysRemaining;
    final text = trial.needsAttention
        ? context.l10n.subscriptionNeedsAttention
        : trial.isExpired || days <= 0
            ? context.l10n.trialEnded
            : context.l10n.dashTrialDaysLeft(days);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkPrimarySoft : context.palette.primarySoft,
          borderRadius: BorderRadius.circular(AppSpacing.radiusDefault),
        ),
        child: Row(
          children: [
            Icon(Icons.hourglass_bottom_rounded, size: 18, color: isDark ? AppColors.darkPrimaryLight : context.palette.primaryDark),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(text, style: AppTypography.bodySmall.copyWith(color: isDark ? AppColors.darkText : context.palette.text)),
            ),
          ],
        ),
      ),
    );
  }
}

/// What members owe the gym right now (open invoices plus unbilled membership fees), from
/// `/payments/dues/outstanding`. Tapping opens the dues list, where reminders are one tap away.
class _DuesCard extends ConsumerWidget {
  final _Palette palette;
  const _DuesCard({required this.palette});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dues = ref.watch(ownerDuesProvider);
    // Staff without payments access get a 403: show nothing rather than an error card.
    final summary = dues.valueOrNull;
    if (summary == null) return const SizedBox.shrink();
    final members = summary.items.map((d) => d.memberId).toSet().length;
    final overdue = summary.byAge.entries.where((e) => e.key != 'current').fold<double>(0, (s, e) => s + e.value);
    final clear = summary.total <= 0;
    final accent = clear ? palette.success : (palette.dark ? AppColors.darkWarning : AppColors.warning);
    return Semantics(
      button: true,
      label: clear ? context.l10n.uiNoFeesDue : context.l10n.uiFeesDueFrom(_inr.format(summary.total), '$members'),
      child: _Surface(
        palette: palette,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppSpacing.radiusTile),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const OwnerFinanceToolsView(openDues: true)),
          ),
          child: ExcludeSemantics(
            child: Row(children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: accent.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(AppSpacing.radiusTile)),
                child: Icon(clear ? Icons.check_circle_outline_rounded : Icons.account_balance_wallet_outlined,
                    color: accent, size: 20),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(context.l10n.feesOwed, style: AppTypography.caption.copyWith(color: palette.secondary)),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      _inr.format(summary.total),
                      style: AppTypography.tabularNumber(fontSize: 22, fontWeight: FontWeight.w700, color: palette.text),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    clear
                        ? context.l10n.uiEveryonePaid
                        : '$members ${members == 1 ? 'member' : 'members'}'
                            '${overdue > 0 ? ' · ${_inr.format(overdue)} overdue' : ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.caption.copyWith(color: overdue > 0 ? palette.error : palette.secondary),
                  ),
                ]),
              ),
              Icon(Icons.chevron_right_rounded, color: palette.secondary),
            ]),
          ),
        ),
      ),
    );
  }
}

class _RevenueCard extends StatelessWidget {
  final DashboardMetricsModel metrics;
  final _Palette palette;

  const _RevenueCard({required this.metrics, required this.palette});

  @override
  Widget build(BuildContext context) {
    final growth = metrics.revenueGrowthPct;
    final up = growth >= 0;
    final bars = metrics.revenueChart.length > 12
        ? metrics.revenueChart.sublist(metrics.revenueChart.length - 12)
        : metrics.revenueChart;
    final maxV = bars.fold<double>(0, (m, p) => p.value > m ? p.value : m);
    // Nothing earned last month: a percentage would be meaningless (it read "0.0%").
    final compare = bars.length < 2 || bars[bars.length - 2].value > 0;
    return Semantics(
      label: !compare
          ? '${context.l10n.revenueThisMonth}: ${_inr.format(metrics.monthlyRevenue)}'
          : up
          ? context.l10n.dashRevenueSemantics(_inr.format(metrics.monthlyRevenue), growth.abs().toStringAsFixed(1))
          : context.l10n.dashRevenueSemanticsDown(_inr.format(metrics.monthlyRevenue), growth.abs().toStringAsFixed(1)),
      child: _Surface(
        palette: palette,
        child: ExcludeSemantics(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.l10n.revenueThisMonth, style: AppTypography.caption.copyWith(color: palette.secondary)),
                    const SizedBox(height: AppSpacing.xs),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: CountUp(
                        metrics.monthlyRevenue,
                        format: _inr.format,
                        style: AppTypography.tabularNumber(fontSize: 32, fontWeight: FontWeight.w700, color: palette.text)
                            .copyWith(letterSpacing: -0.8),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    if (!compare)
                      Text(context.l10n.uiNothingLastMonth, style: AppTypography.caption.copyWith(color: palette.secondary))
                    else Row(
                      children: [
                        Icon(up ? Icons.trending_up_rounded : Icons.trending_down_rounded,
                            size: 16, color: up ? palette.success : palette.error),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            context.l10n.dashVsLastMonth(growth.abs().toStringAsFixed(1)),
                            style: AppTypography.caption.copyWith(
                              color: up ? palette.success : palette.error,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (bars.length >= 2 && maxV > 0)
                SizedBox(
                  width: 96,
                  height: 52,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (var i = 0; i < bars.length; i++) ...[
                        if (i > 0) const SizedBox(width: 3),
                        Expanded(
                          child: Container(
                            height: 6 + 46 * (bars[i].value / maxV),
                            decoration: BoxDecoration(
                              color: i == bars.length - 1 ? AppColors.primary : AppColors.primary.withValues(alpha: 0.28),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Four numbers an owner checks daily, two per row.
class _StatGrid extends StatelessWidget {
  final DashboardMetricsModel metrics;
  final _Palette palette;

  const _StatGrid({required this.metrics, required this.palette});

  @override
  Widget build(BuildContext context) {
    final trend = metrics.checkinsTrendPct;
    final up = (trend ?? 0) >= 0;
    Widget cell(IconData icon, int value, String label, String route, {Widget? badge}) => Expanded(
          child: Semantics(
            button: true,
            label: '$label: $value',
            child: Material(
              color: palette.surface,
              borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => context.go(route),
                child: ExcludeSemantics(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Icon(icon, size: 18, color: palette.accentText),
                      const SizedBox(height: AppSpacing.sm),
                      Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              NumberFormat.decimalPattern('en_IN').format(value),
                              maxLines: 1,
                              style: AppTypography.tabularNumber(fontSize: 24, fontWeight: FontWeight.w700, color: palette.text),
                            ),
                          ),
                        ),
                        if (badge != null) ...[const SizedBox(width: 6), badge],
                      ]),
                      Text(label, maxLines: 2, style: AppTypography.caption.copyWith(color: palette.secondary)),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        );
    const gap = SizedBox(width: AppSpacing.md);
    return Column(children: [
      IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          cell(Icons.groups_rounded, metrics.activeMembers, context.l10n.activeMembers, RouteNames.members),
          gap,
          cell(Icons.event_repeat_rounded, metrics.expiringMemberships, context.l10n.renewalsDue, RouteNames.members),
        ]),
      ),
      const SizedBox(height: AppSpacing.md),
      IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          cell(Icons.person_add_alt_rounded, metrics.newMembersThisMonth, context.l10n.newThisMonth, RouteNames.members),
          gap,
          cell(
            Icons.calendar_view_week_rounded,
            metrics.checkinsThisWeek,
            context.l10n.uiCheckins7,
            RouteNames.operations,
            badge: trend == null
                ? null
                : Text('${up ? '↑' : '↓'}${trend.abs().round()}%',
                    style: AppTypography.caption
                        .copyWith(color: up ? palette.success : palette.error, fontWeight: FontWeight.w700)),
          ),
        ]),
      ),
    ]);
  }
}

class _QuickActions extends StatelessWidget {
  final _Palette palette;

  const _QuickActions({required this.palette});

  static List<String> _labelLines(String label) {
    final cut = label.indexOf(' ');
    return cut < 0 ? [label] : [label.substring(0, cut), label.substring(cut + 1)];
  }

  @override
  Widget build(BuildContext context) {
    final actions = [
      (Icons.person_add_alt_1_rounded, context.l10n.addMember, () => context.push(RouteNames.addMember)),
      (Icons.how_to_reg_rounded, context.l10n.commonAttendance, () => context.go(RouteNames.operations)),
      (Icons.payments_rounded, context.l10n.commonPayments, () => context.go(RouteNames.finance)),
      (Icons.groups_rounded, context.l10n.commonMembers, () => context.go(RouteNames.members)),
      (Icons.qr_code_2_rounded, context.l10n.joinQrShort, () => context.push(RouteNames.gymJoin)),
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (icon, label, onTap) in actions)
          Expanded(
            child: Semantics(
              button: true,
              label: label,
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(AppSpacing.radiusDefault),
                child: ExcludeSemantics(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                    child: Column(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: palette.dark ? AppColors.darkSurfaceElevated : AppColors.tealSoft,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(icon, size: 22, color: palette.text),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        // One line per word (two at most). A long word shrinks a little instead of breaking.
                        for (final line in _labelLines(label))
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(line,
                                  maxLines: 1,
                                  style: AppTypography.caption.copyWith(
                                      color: palette.text, fontSize: 11.5, height: 1.25, letterSpacing: 0, fontWeight: FontWeight.w500)),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Every owner tool as a tile: two per row, icon, name and what it's for.
class _ManageGrid extends StatelessWidget {
  final _Palette palette;
  const _ManageGrid({required this.palette});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        const gap = AppSpacing.sm;
        final w = (c.maxWidth - gap) / 2;
        return Wrap(spacing: gap, runSpacing: gap, children: [
          for (final t in ownerTools)
            SizedBox(
              width: w,
              child: Material(
                color: palette.surface,
                borderRadius: BorderRadius.circular(AppSpacing.radiusDefault),
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusDefault),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => t.page)),
                  child: Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusDefault),
                      border: palette.dark ? Border.all(color: palette.border) : null,
                    ),
                    child: Row(children: [
                      Icon(t.icon, size: 20, color: palette.accentText),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(t.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.caption.copyWith(color: palette.text, fontWeight: FontWeight.w700, fontSize: 13)),
                          Text(t.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.caption.copyWith(color: palette.secondary, fontSize: 11)),
                        ]),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
        ]);
      });
}

/// Members whose birthday is today. REPSI wishes them in the app; a call is the owner's.
class _BirthdaysSection extends StatelessWidget {
  final List<BirthdayPerson> people;
  final _Palette palette;

  const _BirthdaysSection({required this.people, required this.palette});

  @override
  Widget build(BuildContext context) {
    if (people.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xxl),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _SectionTitle(context.l10n.uiBirthdays, palette: palette),
        _Surface(
          palette: palette,
          padding: EdgeInsets.zero,
          child: Material(
            type: MaterialType.transparency,
            child: Column(children: [
              for (final b in people)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                  leading: RepsiAvatar(name: b.name, imageUrl: b.avatarUrl, size: 44),
                  title: Text(b.name,
                      style: AppTypography.bodySmall.copyWith(color: palette.text, fontWeight: FontWeight.w600)),
                  subtitle: b.phone == null
                      ? null
                      : Text(b.phone!, style: AppTypography.caption.copyWith(color: palette.secondary)),
                  trailing: Icon(Icons.cake_outlined, color: palette.accentText),
                  onTap: () => context.push('/members/${b.memberId}'),
                ),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// Active members by gender, age and plan.
class _MembersSection extends StatelessWidget {
  final MemberBreakdown breakdown;
  final _Palette palette;

  const _MembersSection({required this.breakdown, required this.palette});

  @override
  Widget build(BuildContext context) {
    final b = breakdown;
    if (b.total == 0) return const SizedBox.shrink();
    Widget figure(String label, int value) => SizedBox(
          width: 88,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('$value',
                style: AppTypography.tabularNumber(fontSize: 26, fontWeight: FontWeight.w700, color: palette.text)),
            Text(label, style: AppTypography.caption.copyWith(color: palette.secondary)),
          ]),
        );
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xxl),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _SectionTitle(context.l10n.membersYours, trailing: '${b.total} active', palette: palette),
        _Surface(
          palette: palette,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Wrap(spacing: AppSpacing.lg, runSpacing: AppSpacing.lg, children: [
              if (b.male > 0) figure(context.l10n.uiMen, b.male),
              if (b.female > 0) figure(context.l10n.uiWomen, b.female),
              if (b.other > 0) figure(context.l10n.uiOther, b.other),
              if (b.senior > 0) figure(context.l10n.uiAged60, b.senior),
              if (b.personalTraining > 0) figure(context.l10n.uiWithTrainer, b.personalTraining),
              if (b.notSet > 0) figure(context.l10n.uiGenderNotSet, b.notSet),
            ]),
            if (b.byPlan.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.lg),
              Divider(height: 1, color: palette.border),
              const SizedBox(height: AppSpacing.md),
              for (final plan in b.byPlan.take(6))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(children: [
                    Row(children: [
                      Expanded(
                        child: Text(plan.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.bodySmall.copyWith(color: palette.text)),
                      ),
                      Text('${plan.value.toInt()}',
                          style:
                              AppTypography.tabularNumber(fontSize: 14, fontWeight: FontWeight.w700, color: palette.text)),
                    ]),
                    const SizedBox(height: 4),
                    LinearProgressIndicator(
                      value: (plan.value / b.total).clamp(0.0, 1.0),
                      minHeight: 4,
                      color: AppColors.primary,
                      backgroundColor: palette.border,
                    ),
                  ]),
                ),
            ],
          ]),
        ),
      ]),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final String? trailing;
  final _Palette palette;

  const _SectionTitle(this.title, {this.trailing, required this.palette});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(title, style: AppTypography.headingMedium.copyWith(color: palette.text, fontSize: 20)),
            ),
          ),
          if (trailing != null) Text(trailing!, style: AppTypography.caption.copyWith(color: palette.secondary)),
        ],
      ),
    );
  }
}

class _AttentionRow extends StatelessWidget {
  final IconData icon;
  final Color tone;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final _Palette palette;

  const _AttentionRow({
    required this.icon,
    required this.tone,
    required this.title,
    required this.subtitle,
    required this.onTap,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        side: palette.dark ? BorderSide(color: palette.border) : BorderSide.none,
      ),
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: tone.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppSpacing.radiusSm)),
          child: Icon(icon, size: 20, color: tone),
        ),
        title: Text(title, style: AppTypography.bodySmall.copyWith(color: palette.text, fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle, style: AppTypography.caption.copyWith(color: palette.secondary)),
        trailing: Icon(Icons.chevron_right_rounded, color: palette.secondary),
      ),
    );
  }
}

class _AttendanceChart extends StatelessWidget {
  final List<ChartDataPointModel> points;
  final _Palette palette;

  const _AttendanceChart({required this.points, required this.palette});

  @override
  Widget build(BuildContext context) {
    final data = points.length > 7 ? points.sublist(points.length - 7) : points;
    final total = data.fold<double>(0, (s, p) => s + p.value);
    if (data.isEmpty || total == 0) {
      return _Surface(
        palette: palette,
        child: Row(children: [
          const ScanArt(),
          const SizedBox(width: AppSpacing.xl),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.l10n.noCheckinsThisWeek,
                  style: AppTypography.bodySmall.copyWith(color: palette.text, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(context.l10n.uiFrontDeskHint,
                  style: AppTypography.caption.copyWith(color: palette.secondary)),
              TextButton(
                onPressed: () => context.go(RouteNames.operations),
                style: TextButton.styleFrom(padding: EdgeInsets.zero, foregroundColor: palette.accentText),
                child: Text(context.l10n.uiOpenFrontDesk),
              ),
            ]),
          ),
        ]),
      );
    }
    final maxV = data.fold<double>(0, (m, p) => p.value > m ? p.value : m);
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Semantics(
      label: context.l10n.dashCheckinsChartSemantics(data.length, data.map((p) => '${p.label} ${p.value.toInt()}').join(', ')),
      child: _Surface(
        palette: palette,
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xl, AppSpacing.md, AppSpacing.md),
        child: SizedBox(
          height: 168,
          child: ExcludeSemantics(
            child: BarChart(
              BarChartData(
                maxY: maxV * 1.15,
                alignment: BarChartAlignment.spaceAround,
                borderData: FlBorderData(show: false),
                gridData: FlGridData(
                  drawVerticalLine: false,
                  horizontalInterval: maxV > 0 ? (maxV / 3).ceilToDouble().clamp(1, double.infinity) : 1,
                  getDrawingHorizontalLine: (_) => FlLine(color: palette.border, strokeWidth: 1),
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(),
                  rightTitles: const AxisTitles(),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 32,
                      interval: maxV > 0 ? (maxV / 3).ceilToDouble().clamp(1, double.infinity) : 1,
                      // fl_chart also labels the axis maximum; skip it so it never collides with a gridline label.
                      getTitlesWidget: (v, meta) => v == meta.max
                          ? const SizedBox.shrink()
                          : Text(v.toInt().toString(), style: AppTypography.caption.copyWith(color: palette.secondary, fontSize: 11)),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 24,
                      getTitlesWidget: (v, _) {
                        final i = v.toInt();
                        if (i < 0 || i >= data.length) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(data[i].label,
                              style: AppTypography.caption.copyWith(color: palette.secondary, fontSize: 11)),
                        );
                      },
                    ),
                  ),
                ),
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => palette.dark ? AppColors.darkSurfaceElevated : context.palette.text,
                    getTooltipItem: (group, _, rod, __) => BarTooltipItem(
                      context.l10n.dashCheckinsCount(rod.toY.toInt()),
                      AppTypography.caption.copyWith(color: Colors.white, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                barGroups: [
                  for (var i = 0; i < data.length; i++)
                    BarChartGroupData(x: i, barRods: [
                      BarChartRodData(
                        toY: data[i].value,
                        width: 18,
                        color: i == data.length - 1 ? AppColors.primary : AppColors.primary.withValues(alpha: 0.35),
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                      ),
                    ]),
                ],
              ),
              duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 300),
            ),
          ),
        ),
      ),
    );
  }
}

class _InsideNowSection extends ConsumerWidget {
  final _Palette palette;

  const _InsideNowSection({required this.palette});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inside = ref.watch(currentlyInsideProvider);
    final count = inside.valueOrNull?.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionTitle(context.l10n.commonInTheGymNow, trailing: count == null ? null : context.l10n.dashCheckedInCount(count), palette: palette),
        inside.when(
          loading: () => Column(children: [for (var i = 0; i < 3; i++) RepsiSkeleton.memberListItem()]),
          error: (_, __) => _Surface(
            palette: palette,
            child: Row(
              children: [
                Expanded(
                  child: Text(context.l10n.errorLoadCheckedIn,
                      style: AppTypography.bodySmall.copyWith(color: palette.secondary)),
                ),
                TextButton(onPressed: () => ref.invalidate(currentlyInsideProvider), child: Text(context.l10n.commonRetry)),
              ],
            ),
          ),
          data: (people) {
            if (people.isEmpty) {
              return _Surface(
                palette: palette,
                child: Row(
                  children: [
                    Icon(Icons.door_front_door_outlined, color: palette.secondary),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Text(context.l10n.commonNoOneCheckedIn,
                          style: AppTypography.bodySmall.copyWith(color: palette.secondary)),
                    ),
                  ],
                ),
              );
            }
            final shown = people.take(5).toList();
            return _Surface(
              palette: palette,
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < shown.length; i++) ...[
                    if (i > 0) Divider(height: 1, indent: 64, color: palette.border),
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                      leading: RepsiAvatar(name: shown[i].name, imageUrl: shown[i].avatarUrl, size: 44),
                      title: Text(shown[i].name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodySmall.copyWith(color: palette.text, fontWeight: FontWeight.w600)),
                      subtitle: Text(
                        [
                          if (shown[i].personType != 'member') context.l10n.commonStaff else if (shown[i].planName != null) shown[i].planName!,
                          context.l10n.dashInSince(DateFormat.jm().format(shown[i].checkInTime)),
                        ].join(' · '),
                        style: AppTypography.caption.copyWith(color: palette.secondary),
                      ),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          if (shown[i].payment != null) RepsiPaymentBadge(shown[i].payment),
                          Text(shown[i].duration,
                              style: AppTypography.tabularNumber(
                                  fontSize: 13, fontWeight: FontWeight.w500, color: palette.secondary)),
                        ],
                      ),
                    ),
                  ],
                  if (people.length > shown.length) ...[
                    Divider(height: 1, color: palette.border),
                    TextButton(
                      onPressed: () => context.go(RouteNames.operations),
                      style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                      child: Text(context.l10n.dashSeeAll(people.length), style: AppTypography.button.copyWith(color: palette.accentText)),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
