import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/routes/route_names.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/api/api_error.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/models/dashboard_metrics_model.dart';
import '../../../shared/money.dart';
import '../../../shared/widgets/dash_widgets.dart';
import '../../../shared/widgets/live_dot.dart';
import '../../../shared/widgets/repsi_avatar.dart';
import '../../../shared/widgets/repsi_payment_badge.dart';
import '../../../shared/widgets/repsi_skeleton.dart';
import '../../auth/providers/auth_provider.dart';
import '../../owner_tools/finance_tools/owner_finance_tools_api.dart';
import '../../owner_tools/finance_tools/owner_finance_tools_view.dart';
import '../providers/dashboard_provider.dart';
import '../../../shared/widgets/fade_in_photo.dart';

/// The owner home's main blocks: four figures, who owes money, today's check-ins by hour, plans that
/// are ending and who just came in. Every number comes from the API.

void _openDues(BuildContext context) => Navigator.of(context)
    .push(MaterialPageRoute<void>(builder: (_) => const OwnerFinanceToolsView(openDues: true)));

/// A card with a title row and an optional action on the right.
class HomeCard extends StatelessWidget {
  final String title;
  final Widget? action;
  final Widget child;
  const HomeCard({super.key, required this.title, this.action, required this.child});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        border: Border.all(color: p.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 40),
              child: Row(children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.headingMedium.copyWith(color: p.text, fontSize: 19)),
                  ),
                ),
                if (action != null) action!,
              ]),
            ),
          ),
          child,
        ]),
      ),
    );
  }
}

class _More extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _More(this.label, this.onTap);

  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(foregroundColor: context.palette.primaryDark, minimumSize: const Size(44, 44)),
        child: Text(label, style: AppTypography.button.copyWith(color: context.palette.primaryDark)),
      );
}

/// One line saying there is nothing to do here.
class _Quiet extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Quiet(this.icon, this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Row(children: [
          Icon(icon, size: 20, color: context.palette.textSecondary),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: Text(text, style: AppTypography.body.copyWith(color: context.palette.textSecondary))),
        ]),
      );
}

/// A person, a detail under the name, and something on the right.
class _PersonRow extends StatelessWidget {
  final String name;
  final String? avatarUrl;
  final String detail;
  final Color? detailColor;
  final Widget trailing;
  final VoidCallback? onTap;
  const _PersonRow({required this.name, this.avatarUrl, required this.detail, this.detailColor, required this.trailing, this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 20),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(border: Border(top: BorderSide(color: p.border))),
        child: Row(children: [
          RepsiAvatar(name: name, imageUrl: avatarUrl, size: 40),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.body.copyWith(color: p.text, fontWeight: FontWeight.w600, height: 1.3)),
              Text(detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.caption.copyWith(color: detailColor ?? p.textSecondary)),
            ]),
          ),
          const SizedBox(width: AppSpacing.md),
          trailing,
        ]),
      ),
    );
  }
}

/// The four figures an owner opens the app for. One row on a computer, two by two on a tablet; on a
/// phone the first two take the full width.
class HomeStats extends ConsumerWidget {
  final DashboardMetricsModel metrics;
  const HomeStats({super.key, required this.metrics});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final p = context.palette;
    final staff = ref.watch(authProvider.select((s) => s.user?.isFrontDesk ?? false));
    // Staff without payment access get a 403: the money that is still to come in is left out.
    final dues = ref.watch(ownerDuesProvider).valueOrNull;
    final owing = dues?.items.map((d) => d.memberId).toSet().length ?? 0;
    final expected = metrics.monthlyRevenue + (dues?.total ?? 0);
    final share = expected <= 0 ? 0.0 : (metrics.monthlyRevenue / expected).clamp(0.0, 1.0);

    return LayoutBuilder(builder: (context, box) {
      final phone = box.maxWidth < 600;
      final here = _Figure(
        label: l.commonInTheGymNow,
        count: metrics.insideNow,
        detail: l.homeVisitsToday(metrics.todayAttendance),
        size: phone ? 60 : 38,
        height: phone ? 168 : 148,
        background: AppColors.ink,
        foreground: Colors.white,
        quiet: const Color(0xFFE0E0E0),
        live: metrics.insideNow > 0,
        photo: 'assets/images/banner_owner.webp',
        onTap: () => context.go(RouteNames.operations),
      );
      final collected = _Figure(
        label: l.homeCollected,
        money: metrics.monthlyRevenue,
        detail: dues == null || dues.total <= 0
            ? (metrics.revenueGrowthPct == 0 ? l.uiEveryonePaid : l.dashVsLastMonth('${metrics.revenueGrowthPct > 0 ? '+' : ''}${metrics.revenueGrowthPct.toStringAsFixed(1)}'))
            : l.homeCollectedOf('${(share * 100).round()}%', Money.whole(expected)),
        size: phone ? 44 : 34,
        height: 148,
        background: AppColors.primary,
        foreground: AppColors.onPrimary,
        quiet: AppColors.onPrimary,
        progress: dues == null ? null : share,
        onTap: staff ? null : () => context.go(RouteNames.finance),
      );
      final toCollect = _Figure(
        label: l.homeStillToCollect,
        money: dues?.total ?? 0,
        detail: owing == 0 ? l.uiEveryonePaid : l.homeFromMembers(owing),
        size: phone ? 28 : 34,
        height: phone ? 136 : 148,
        background: p.surface,
        foreground: p.text,
        quiet: p.textSecondary,
        border: p.border,
        onTap: staff ? null : () => _openDues(context),
      );
      final ending = _Figure(
        label: l.homePlansEnding,
        count: metrics.expiringMemberships,
        detail: l.homeNext7Days,
        size: phone ? 28 : 34,
        height: phone ? 136 : 148,
        background: p.surface,
        foreground: p.text,
        quiet: p.textSecondary,
        border: p.border,
        onTap: () => context.go(RouteNames.members),
      );
      final small = [if (dues != null) toCollect, ending];
      Widget row(List<Widget> tiles, double gap) => Row(children: [
            for (var i = 0; i < tiles.length; i++) ...[
              if (i > 0) SizedBox(width: gap),
              Expanded(child: tiles[i]),
            ],
          ]);
      if (phone) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          here,
          const SizedBox(height: 12),
          collected,
          const SizedBox(height: 12),
          row(small, 12),
        ]);
      }
      if (box.maxWidth < 960) {
        return Column(children: [row([here, collected], 16), const SizedBox(height: 16), row(small, 16)]);
      }
      return row([here, collected, ...small], 16);
    });
  }
}

class _Figure extends StatelessWidget {
  final String label, detail;
  final int? count;
  final double? money;
  final double size, height;
  final Color background, foreground, quiet;
  final Color? border;
  final double? progress;
  final String? photo;
  final bool live;
  final VoidCallback? onTap;

  const _Figure({
    required this.label,
    required this.detail,
    this.count,
    this.money,
    required this.size,
    required this.height,
    required this.background,
    required this.foreground,
    required this.quiet,
    this.border,
    this.progress,
    this.photo,
    this.live = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final number = AppTypography.display.copyWith(
        fontSize: size, height: 1, color: foreground, fontFeatures: const [FontFeature.tabularFigures()]);
    final still = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: onTap != null,
      label: '$label: ${money != null ? Money.format(money!) : count}. $detail',
      excludeSemantics: true,
      child: Material(
        color: background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
          side: border == null ? BorderSide.none : BorderSide(color: border!),
        ),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          // Taller when the phone's text size is turned up, so nothing is cut off.
          height: height * MediaQuery.textScalerOf(context).scale(10).clamp(10, 16) / 10,
          child: Stack(fit: StackFit.expand, children: [
            if (photo != null) ...[
              Align(
                alignment: Alignment.centerRight,
                child: FractionallySizedBox(
                  widthFactor: 0.68,
                  heightFactor: 1,
                  child: Image.asset(photo!,
                      fit: BoxFit.cover,
                      alignment: const Alignment(0.1, -0.35),
                      excludeFromSemantics: true,
                      frameBuilder: fadeInPhoto,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                ),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                      colors: [AppColors.ink, Color(0xE60A0A0A), Color(0x260A0A0A)], stops: [0.32, 0.5, 1]),
                ),
              ),
            ],
            InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    if (live) ...[const LiveDot(), const SizedBox(width: 8)],
                    Flexible(
                      child: Text(label,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.body.copyWith(color: quiet, fontWeight: FontWeight.w500, height: 1.25)),
                    ),
                  ]),
                  const Spacer(),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: AnimatedCount(
                      value: money?.round() ?? count ?? 0,
                      style: number,
                      format: money == null ? Money.count : Money.whole,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.caption.copyWith(color: quiet, fontSize: 14, height: 1.25)),
                ]),
              ),
            ),
            if (progress != null)
              Align(
                alignment: Alignment.bottomLeft,
                child: Container(
                  height: 6,
                  width: double.infinity,
                  color: const Color(0x2E0A0A0A),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: progress!),
                    duration: still ? Duration.zero : const Duration(milliseconds: 1000),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, __) => FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: v,
                      child: const ColoredBox(color: AppColors.onPrimary),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

/// Who owes the most overdue money, each with a one-tap reminder. The server sends at most one
/// reminder a day to a member.
class PaymentsDueCard extends ConsumerStatefulWidget {
  const PaymentsDueCard({super.key});

  @override
  ConsumerState<PaymentsDueCard> createState() => _PaymentsDueCardState();
}

class _PaymentsDueCardState extends ConsumerState<PaymentsDueCard> {
  final _sent = <String>{};
  String? _sending;

  Future<void> _remind(DueRow d) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _sending = d.memberId);
    try {
      final r = await ref.read(ownerFinanceToolsApiProvider).remindDues(memberIds: [d.memberId]);
      if (!mounted) return;
      setState(() => _sent.add(d.memberId));
      messenger.showSnackBar(SnackBar(content: Text(r.notes.isEmpty ? r.summary : r.notes.join('\n'))));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e is ApiError ? e.message : L10n.current.commonCheckConnection)));
    } finally {
      if (mounted) setState(() => _sending = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final p = context.palette;
    final async = ref.watch(ownerDuesProvider);
    final staff = ref.watch(authProvider.select((s) => s.user?.isFrontDesk ?? false));
    if (async.hasError && !async.hasValue) return const SizedBox.shrink();
    final rows = <String, DueRow>{};
    for (final d in [...?async.valueOrNull?.items]..sort((a, b) => b.daysOverdue.compareTo(a.daysOverdue))) {
      rows.putIfAbsent(d.memberId, () => d);
    }
    String when(DueRow d) => d.daysOverdue > 0
        ? l.homeDaysLate(d.daysOverdue)
        : d.dueDate == null || DateUtils.isSameDay(d.dueDate, DateTime.now())
            ? l.homeDueToday
            : l.homeDueOn(DateFormat('d MMM', L10n.localeName).format(d.dueDate!));
    return HomeCard(
      title: l.homePaymentsDue,
      action: rows.isEmpty || staff ? null : _More(l.homeSeeAll, () => _openDues(context)),
      child: !async.hasValue
          ? Column(children: [for (var i = 0; i < 3; i++) RepsiSkeleton.memberListItem()])
          : rows.isEmpty
              ? _Quiet(Icons.check_circle_outline_rounded, l.uiEveryonePaid)
              : Column(children: [
                  for (final d in rows.values.take(4))
                    _PersonRow(
                      name: d.memberName,
                      detail: '${Money.format(d.balance)}, ${when(d)}',
                      detailColor: d.daysOverdue > 0 ? p.error : null,
                      onTap: d.memberId.isEmpty ? null : () => context.push('/members/${d.memberId}'),
                      trailing: staff
                          ? const SizedBox.shrink()
                          : _sent.contains(d.memberId)
                          ? SizedBox(
                              width: 96,
                              height: 44,
                              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                                Icon(Icons.check_rounded, size: 18, color: p.success),
                                const SizedBox(width: 6),
                                Flexible(
                                    child: Text(l.homeReminded,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.button.copyWith(color: p.success))),
                              ]),
                            )
                          : _RowButton(
                              label: l.homeRemind,
                              semantics: '${l.homeRemind}: ${d.memberName}',
                              busy: _sending == d.memberId,
                              onTap: _sending != null || d.memberId.isEmpty ? null : () => _remind(d),
                            ),
                    ),
                  const SizedBox(height: 8),
                ]),
    );
  }
}

class _RowButton extends StatelessWidget {
  final String label, semantics;
  final bool busy;
  final VoidCallback? onTap;
  const _RowButton({required this.label, required this.semantics, this.busy = false, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      label: semantics,
      excludeSemantics: true,
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(96, 44), // the theme's is as wide as the screen
          maximumSize: const Size(96, 44),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          foregroundColor: p.text,
          side: BorderSide(color: p.borderStrong),
          shape: AppSpacing.buttonShape,
        ),
        child: busy
            ? SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2, color: p.text))
            : FittedBox(fit: BoxFit.scaleDown, child: Text(label, style: AppTypography.button.copyWith(color: p.text))),
      ),
    );
  }
}

/// Check-ins today, one bar per hour. The busiest hour is orange.
class CheckinsByHourCard extends StatelessWidget {
  final DashboardMetricsModel metrics;
  const CheckinsByHourCard({super.key, required this.metrics});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final p = context.palette;
    var hours = metrics.checkinsByHour;
    final most = hours.fold<double>(0, (m, h) => h.value > m ? h.value : m);
    // A long day on a narrow card: keep the open hours that had anyone.
    if (hours.length > 12) hours = hours.where((h) => h.value > 0).toList();
    final still = MediaQuery.disableAnimationsOf(context);
    String hour(ChartDataPointModel h, {bool full = false}) =>
        DateFormat(full ? 'h a' : 'h', L10n.localeName).format(DateTime(2026, 1, 1, int.tryParse(h.label) ?? 0));
    return HomeCard(
      title: l.homeCheckinsByHour,
      action: Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Text(l.homeToday, style: AppTypography.caption.copyWith(color: p.textSecondary, fontSize: 14)),
      ),
      child: hours.isEmpty || most == 0
          ? _Quiet(Icons.schedule_rounded, l.homeNoVisitsYet)
          : Semantics(
              label: hours.map((h) => '${hour(h, full: true)}: ${h.value.toInt()}').join(', '),
              excludeSemantics: true,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: Column(children: [
                  SizedBox(
                    height: 196,
                    child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      for (var i = 0; i < hours.length; i++) ...[
                        if (i > 0) const SizedBox(width: 6),
                        Expanded(
                          child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                            FittedBox(
                              child: Text('${hours[i].value.toInt()}',
                                  style: AppTypography.tabularNumber(fontSize: 14, color: p.text)),
                            ),
                            const SizedBox(height: 4),
                            TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0, end: hours[i].value / most),
                              duration: still ? Duration.zero : Duration(milliseconds: 500 + i * 40),
                              curve: Curves.easeOutCubic,
                              builder: (_, v, __) => Container(
                                height: 2 + 164 * v,
                                constraints: const BoxConstraints(maxWidth: 48),
                                decoration: BoxDecoration(
                                  color: hours[i].value == most ? AppColors.primary : p.borderStrong,
                                  borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                                ),
                              ),
                            ),
                          ]),
                        ),
                      ],
                    ]),
                  ),
                  Divider(height: 1, color: p.textMuted),
                  const SizedBox(height: 8),
                  Row(children: [
                    for (var i = 0; i < hours.length; i++) ...[
                      if (i > 0) const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          hour(hours[i], full: hours.length <= 6 || i == 0 || hours[i].label == '12'),
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.visible,
                          textAlign: TextAlign.center,
                          style: AppTypography.caption.copyWith(color: p.textSecondary, fontSize: 12.5),
                        ),
                      ),
                    ],
                  ]),
                ]),
              ),
            ),
    );
  }
}

/// Members whose plan ends in the next seven days, soonest first. Renewing opens the member.
class PlansEndingCard extends StatelessWidget {
  final DashboardMetricsModel metrics;
  const PlansEndingCard({super.key, required this.metrics});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final list = metrics.plansEnding;
    String ends(DateTime d) => DateUtils.isSameDay(d, DateTime.now())
        ? l.homeEndsToday
        : l.homeEndsOn(DateFormat('EEEE', L10n.localeName).format(d));
    return HomeCard(
      title: l.homePlansEndingWeek,
      action: metrics.expiringMemberships > list.length ? _More(l.homeSeeAll, () => context.go(RouteNames.members)) : null,
      child: list.isEmpty
          ? _Quiet(Icons.event_available_rounded, l.homeNoPlansEnding)
          : Column(children: [
              for (final m in list.take(4))
                _PersonRow(
                  name: m.name,
                  avatarUrl: m.avatarUrl,
                  detail: [ends(m.endDate), if (m.planName != null) m.planName!].join(', '),
                  onTap: () => context.push('/members/${m.memberId}'),
                  trailing: _RowButton(
                    label: l.renew,
                    semantics: '${l.renew}: ${m.name}',
                    onTap: () => context.push('/members/${m.memberId}'),
                  ),
                ),
              const SizedBox(height: 8),
            ]),
    );
  }
}

/// The last people to come in who are still here.
class JustCheckedInCard extends ConsumerWidget {
  const JustCheckedInCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final p = context.palette;
    final inside = ref.watch(currentlyInsideProvider);
    final people = [...?inside.valueOrNull]..sort((a, b) => b.checkInTime.compareTo(a.checkInTime));
    return HomeCard(
      title: l.homeJustCheckedIn,
      action: people.length > 4 ? _More(l.homeSeeAll, () => context.go(RouteNames.operations)) : null,
      child: inside.when(
        skipLoadingOnReload: true,
        loading: () => Column(children: [for (var i = 0; i < 3; i++) RepsiSkeleton.memberListItem()]),
        error: (_, __) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 12, 16),
          child: Row(children: [
            Expanded(child: Text(l.errorLoadCheckedIn, style: AppTypography.body.copyWith(color: p.textSecondary))),
            TextButton(onPressed: () => ref.invalidate(currentlyInsideProvider), child: Text(l.commonRetry)),
          ]),
        ),
        data: (_) => people.isEmpty
            ? _Quiet(Icons.door_front_door_outlined, l.commonNoOneCheckedIn)
            : Column(children: [
                for (final x in people.take(4))
                  _PersonRow(
                    name: x.name,
                    avatarUrl: x.avatarUrl,
                    detail: x.personType != 'member' ? l.commonStaff : (x.planName ?? x.duration),
                    trailing: Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
                      Text(DateFormat.jm(L10n.localeName).format(x.checkInTime),
                          style: AppTypography.tabularNumber(fontSize: 14, fontWeight: FontWeight.w500, color: p.textSecondary)),
                      if (x.payment != null && x.payment!.status != 'paid') RepsiPaymentBadge(x.payment),
                    ]),
                  ),
                const SizedBox(height: 8),
              ]),
      ),
    );
  }
}
