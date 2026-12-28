import '../../personal/views/mode_toggle.dart';
import '../../owner_tools/owner_tools.dart';
import '../../owner_tools/finance_tools/owner_finance_tools_api.dart';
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
import '../../../shared/widgets/repsi_avatar.dart';
import '../../../shared/widgets/repsi_error_state.dart';
import '../../../shared/widgets/repsi_skeleton.dart';
import '../../../shared/widgets/scan_art.dart';
import '../../auth/providers/auth_provider.dart';
import '../../notifications/providers/notification_provider.dart';
import '../../workspaces/providers/workspace_provider.dart';
import '../providers/dashboard_provider.dart';
import 'home_sections.dart';
import 'owner_search_modal.dart';
import '../../../core/providers/theme_provider.dart';
import '../../../l10n/l10n.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../shared/money.dart';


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
                    palette: c,
                  ),
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(gutter, AppSpacing.lg, gutter, AppSpacing.xxxl),
                sliver: SliverList.list(
                  children: [
                    if (!_staff) const _TrialBanner(),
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
                            ? _desktopGrid(metrics, c)
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: _phoneColumn(metrics, c),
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

  /// Front-desk staff don't get the owner's tools, approvals or plan reminder.
  bool get _staff => ref.read(authProvider).user?.isFrontDesk ?? false;

  /// Phones: one column, most important first.
  List<Widget> _phoneColumn(DashboardMetricsModel metrics, _Palette c) => [
        const ModeToggle(minSpaces: 2),
        HomeStats(metrics: metrics),
        ..._attention(metrics, c),
        const SizedBox(height: AppSpacing.xl),
        _QuickActions(palette: c, staff: _staff),
        const SizedBox(height: AppSpacing.lg),
        const PaymentsDueCard(),
        const SizedBox(height: AppSpacing.md),
        CheckinsByHourCard(metrics: metrics),
        const SizedBox(height: AppSpacing.md),
        PlansEndingCard(metrics: metrics),
        const SizedBox(height: AppSpacing.md),
        const JustCheckedInCard(),
        const SizedBox(height: AppSpacing.md),
        _StatGrid(metrics: metrics, palette: c),
        const SizedBox(height: AppSpacing.xxl),
        _SectionTitle(context.l10n.checkIns, trailing: metrics.checkinsThisWeek > 0 ? context.l10n.dashPeakHour(metrics.attendancePeakHour) : null, palette: c),
        _AttendanceChart(points: metrics.attendanceChart, palette: c),
        _BirthdaysSection(people: metrics.birthdaysToday, palette: c),
        _MembersSection(breakdown: metrics.breakdown, palette: c),
        if (!_staff) ...[
          const SizedBox(height: AppSpacing.xxl),
          _SectionTitle(context.l10n.gymManage, palette: c),
          _ManageGrid(palette: c),
        ],
      ];

  /// Computers and tablets on their side: the four figures across the top, then what needs doing on
  /// the left and today on the right, in rows that line up.
  Widget _desktopGrid(DashboardMetricsModel metrics, _Palette c) {
    Widget pair(Widget left, Widget right) => IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(flex: 3, child: left),
            const SizedBox(width: AppSpacing.lg),
            Expanded(flex: 2, child: right),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const ModeToggle(minSpaces: 2),
      HomeStats(metrics: metrics),
      ..._attention(metrics, c),
      const SizedBox(height: AppSpacing.lg),
      pair(const PaymentsDueCard(), CheckinsByHourCard(metrics: metrics)),
      const SizedBox(height: AppSpacing.lg),
      pair(PlansEndingCard(metrics: metrics), const JustCheckedInCard()),
      const SizedBox(height: AppSpacing.lg),
      _StatGrid(metrics: metrics, palette: c),
      const SizedBox(height: AppSpacing.xxl),
      _QuickActions(palette: c, staff: _staff),
      const SizedBox(height: AppSpacing.xxl),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          flex: 3,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _SectionTitle(context.l10n.checkIns,
                trailing: metrics.checkinsThisWeek > 0 ? context.l10n.dashPeakHour(metrics.attendancePeakHour) : null, palette: c),
            _AttendanceChart(points: metrics.attendanceChart, palette: c),
            _MembersSection(breakdown: metrics.breakdown, palette: c),
          ]),
        ),
        const SizedBox(width: AppSpacing.lg),
        Expanded(
          flex: 2,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (!_staff) ...[
              _SectionTitle(context.l10n.gymManage, palette: c),
              _ManageGrid(palette: c),
            ],
            _BirthdaysSection(people: metrics.birthdaysToday, palette: c),
          ]),
        ),
      ]),
    ]);
  }

  /// People waiting for an answer. Plans that are ending have their own card.
  List<Widget> _attention(DashboardMetricsModel metrics, _Palette c) => [
        if (metrics.pendingJoinRequests > 0 && !_staff) ...[
          const SizedBox(height: AppSpacing.lg),
          _AttentionRow(
            icon: Icons.how_to_reg_rounded,
            tone: c.accentText,
            title: context.l10n.homeWantToJoin(metrics.pendingJoinRequests),
            subtitle: context.l10n.uiReviewJoin,
            onTap: () => context.push(RouteNames.gymJoin),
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
        border: Border.all(color: palette.border),
      ),
      child: child,
    );
  }
}

class _Header extends ConsumerWidget {
  final String gymName;
  final String userName;
  final String? avatarUrl;
  final int unread;
  final VoidCallback onSearch;
  final _Palette palette;

  const _Header({
    required this.gymName,
    required this.userName,
    required this.avatarUrl,
    required this.unread,
    required this.onSearch,
    required this.palette,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final greeting = now.hour < 12 ? context.l10n.greetingMorning : (now.hour < 17 ? context.l10n.greetingAfternoon : context.l10n.greetingEvening);
    final first = userName.trim().split(' ').first;
    final desktop = MediaQuery.sizeOf(context).width >= 1024;
    final day = DateFormat(desktop ? 'EEEE d MMMM' : 'EEE d MMM', L10n.localeName).format(now);
    return Row(children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Semantics(
            header: true,
            child: Text(gymName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.heading.copyWith(color: palette.text, fontSize: desktop ? 30 : 23)),
          ),
          const SizedBox(height: 2),
          Text(first.isEmpty ? context.l10n.dashGreetingLine(greeting, day) : context.l10n.dashGreetingNameLine(greeting, first, day),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.caption.copyWith(color: palette.secondary, fontSize: desktop ? 15 : 13)),
        ]),
      ),
      // The side menu already has the light and dark switch on wider screens.
      if (MediaQuery.sizeOf(context).width < 768)
        IconButton(
          tooltip: palette.dark ? context.l10n.themeLight : context.l10n.themeDark,
          onPressed: () => ref.read(themeNotifierProvider.notifier).setTheme(palette.dark ? AppThemeMode.light : AppThemeMode.dark),
          icon: Icon(palette.dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined, color: palette.text),
        ),
      IconButton(
        tooltip: context.l10n.commonSearch,
        onPressed: onSearch,
        icon: Icon(Icons.search_rounded, color: palette.text),
      ),
      IconButton(
        tooltip: unread > 0 ? context.l10n.dashNotificationsUnread(unread) : context.l10n.commonNotifications,
        onPressed: () => context.push(RouteNames.notifications),
        icon: Badge(
          isLabelVisible: unread > 0,
          label: Text(unread > 9 ? '9+' : '$unread'),
          child: Icon(Icons.notifications_none_rounded, color: palette.text),
        ),
      ),
      if (desktop)
        Semantics(
          button: true,
          label: context.l10n.accountAndSettings,
          child: InkWell(
            onTap: () => context.go(RouteNames.more),
            customBorder: const CircleBorder(),
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: RepsiAvatar(name: userName, imageUrl: avatarUrl, size: 36),
            ),
          ),
        ),
    ]);
  }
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

/// Members and visits: three smaller figures under the main ones.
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
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
                side: BorderSide(color: palette.border),
              ),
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
                              Money.count(value),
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
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        cell(Icons.groups_rounded, metrics.activeMembers, context.l10n.activeMembers, RouteNames.members),
        gap,
        cell(Icons.person_add_alt_rounded, metrics.newMembersThisMonth, context.l10n.newThisMonth, RouteNames.members),
        gap,
        cell(
          Icons.calendar_view_week_rounded,
          metrics.checkinsThisWeek,
          context.l10n.uiCheckins7,
          RouteNames.operations,
          badge: trend == null
              ? null
              : Text('${up ? '+' : '-'}${trend.abs().round()}%',
                  style: AppTypography.caption
                      .copyWith(color: up ? palette.success : palette.error, fontWeight: FontWeight.w700)),
        ),
      ]),
    );
  }
}

class _QuickActions extends StatelessWidget {
  final _Palette palette;
  final bool staff;

  const _QuickActions({required this.palette, this.staff = false});

  static List<String> _labelLines(String label) {
    final cut = label.indexOf(' ');
    return cut < 0 ? [label] : [label.substring(0, cut), label.substring(cut + 1)];
  }

  @override
  Widget build(BuildContext context) {
    final actions = [
      (Icons.person_add_alt_1_rounded, context.l10n.addMember, () => context.push(RouteNames.addMember)),
      (Icons.how_to_reg_rounded, context.l10n.commonAttendance, () => context.go(RouteNames.operations)),
      if (!staff) (Icons.payments_rounded, context.l10n.commonPayments, () => context.go(RouteNames.finance)),
      (Icons.groups_rounded, context.l10n.commonMembers, () => context.go(RouteNames.members)),
      if (!staff) (Icons.qr_code_2_rounded, context.l10n.joinQrShort, () => context.push(RouteNames.gymJoin)),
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
                      border: Border.all(color: palette.border),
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

/// Members whose birthday is today. Repsi wishes them in the app; a call is the owner's.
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
        side: BorderSide(color: palette.border),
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

