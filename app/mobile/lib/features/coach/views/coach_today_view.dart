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
import '../../../shared/widgets/photo_banner.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../../shared/widgets/repsi_empty_state.dart';
import '../../../shared/widgets/repsi_error_state.dart';
import '../../../shared/widgets/repsi_skeleton.dart';
import '../../auth/providers/auth_provider.dart';
import '../../auth/widgets/my_profile_photo.dart';
import '../../notifications/views/notification_bell.dart';
import '../../personal/views/mode_toggle.dart';
import '../../owner_tools/finance_tools/owner_tools_common.dart' show errorText, formatInr, parseDay;
import '../coach_api.dart';
import '../coach_widgets.dart';
import 'book_session_view.dart';
import 'coach_client_view.dart';
import 'coach_clients_view.dart' show showAddClient;
import 'coach_menu_view.dart';
import 'form_checks_view.dart';

/// The solo trainer's day: the next session with its call button, then who needs something.
class CoachTodayView extends ConsumerWidget {
  final ValueChanged<int>? onSelectTab;
  const CoachTodayView({super.key, this.onSelectTab});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n, p = context.palette;
    final today = ref.watch(coachTodayProvider);
    final first = (ref.watch(authProvider.select((s) => s.user?.fullName)) ?? '').trim().split(' ').first;
    void push(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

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
            padding: const EdgeInsets.fromLTRB(AppSpacing.pageHorizontalPadding, 12, AppSpacing.pageHorizontalPadding, 32),
            children: [
              Row(children: [
                Tooltip(
                  message: l.commonMore,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => push(const CoachMenuView()),
                    child: const IgnorePointer(child: MyProfilePhoto(size: 46)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(l.coachHello(first), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.heading.copyWith(color: p.text)),
                    if (today.hasValue)
                      Text(l.coachDayLine('${today.value!.activeClients}', '${today.value!.sessions.length}'),
                          style: AppTypography.caption.copyWith(color: p.textSecondary)),
                  ]),
                ),
                const NotificationBell(),
              ]),
              const SizedBox(height: 14),
              const ModeToggle(),
              ...today.when(
                skipLoadingOnReload: true,
                loading: () => const [RepsiSkeleton(height: 210), SizedBox(height: 16), RepsiSkeleton(height: 160)],
                error: (e, _) => [RepsiErrorState(message: errorText(e, l.errorGeneric), onRetry: () => ref.invalidate(coachTodayProvider))],
                data: (t) => _day(context, ref, t, push),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _day(BuildContext context, WidgetRef ref, CoachToday t, void Function(Widget) push) {
    final l = context.l10n, p = context.palette, now = DateTime.now();
    final left = t.sessions.where((s) => s.scheduled && s.endsAt.isAfter(now)).toList();
    final next = left.firstOrNull;
    if (t.activeClients == 0 && t.sessions.isEmpty) {
      return [
        PhotoBanner(
          photo: 'assets/images/goals/trainer.jpg',
          minHeight: 220,
          padding: const EdgeInsets.all(20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.end, children: [
            Text(l.coachFirstClient, style: AppTypography.heading.copyWith(color: Colors.white)),
            const SizedBox(height: 6),
            Text(l.coachFirstClientHint, style: AppTypography.bodySmall.copyWith(color: Colors.white)),
            const SizedBox(height: 16),
            RepsiButton(text: l.coachAddClient, leadingIcon: const Icon(LucideIcons.userPlus, size: 18), onPressed: () => showAddClient(context, ref)),
          ]),
        ),
      ];
    }
    return [
      if (next != null)
        _NextSession(session: next, onOpen: next.memberId == null ? null : () => push(CoachClientView(memberId: next.memberId!, name: next.memberName ?? '')))
      else
        DashCard(
          child: Row(children: [
            const DashIconBox(icon: LucideIcons.calendarCheck),
            const SizedBox(width: 14),
            Expanded(child: Text(l.coachNoMoreToday, style: AppTypography.body.copyWith(color: p.text))),
            TextButton(onPressed: () => bookSession(context, ref), child: Text(l.coachBook)),
          ]),
        ),
      const SizedBox(height: 14),
      Row(children: [
        Expanded(
          child: RepsiButton(
              text: l.coachAddClient, variant: RepsiButtonVariant.secondary, isFullWidth: true,
              leadingIcon: const Icon(LucideIcons.userPlus, size: 18), onPressed: () => showAddClient(context, ref)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: RepsiButton(
              text: l.coachBook, variant: RepsiButtonVariant.secondary, isFullWidth: true,
              leadingIcon: const Icon(LucideIcons.calendarPlus, size: 18), onPressed: () => bookSession(context, ref)),
        ),
      ]),
      const SizedBox(height: 26),
      DashSectionHeader(l.coachNeedsYou),
      const SizedBox(height: 10),
      if (t.nothingWaiting)
        RepsiEmptyState(icon: LucideIcons.circleCheck, title: l.coachAllDone, message: l.coachAllDoneHint)
      else
        DashCard(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(children: [
            if (t.joinRequests > 0)
              NeedsYouRow(
                  icon: LucideIcons.userPlus, name: l.coachJoinRequests('${t.joinRequests}'), reason: l.coachJoinRequestsHint,
                  action: l.coachReview, onAction: () => context.push(RouteNames.gymJoin)),
            if (t.formChecks > 0)
              NeedsYouRow(
                  icon: LucideIcons.video, name: l.coachFormChecksWaiting('${t.formChecks}'), reason: l.coachFormChecksHint,
                  action: l.coachReview, onAction: () => push(const FormChecksView())),
            for (final d in t.feesDue.take(5))
              NeedsYouRow(
                name: '${d['name']}',
                reason: l.coachFeeDue(formatInr(d['amount'] as num? ?? 0)),
                action: l.coachRemind,
                onAction: () => openWhatsApp(context, d['phone'] as String?, l.coachFeeMessage('${d['name']}'.split(' ').first, formatInr(d['amount'] as num? ?? 0))),
                onTap: () => push(CoachClientView(memberId: '${d['member_id']}', name: '${d['name']}')),
              ),
            for (final e in t.plansEnding.take(5))
              NeedsYouRow(
                name: '${e['name']}',
                reason: l.coachPlanEnds('${e['plan_name']}', _day2(e['end_date'])),
                action: l.coachRemind,
                onAction: () => openWhatsApp(context, e['phone'] as String?,
                    l.coachPlanMessage('${e['name']}'.split(' ').first, '${e['plan_name']}', _day2(e['end_date']))),
                onTap: () => push(CoachClientView(memberId: '${e['member_id']}', name: '${e['name']}')),
              ),
          ]),
        ),
      if (left.length > 1) ...[
        const SizedBox(height: 26),
        DashSectionHeader(l.coachLaterToday, action: l.coachNavCalendar, onAction: () => onSelectTab?.call(3)),
        const SizedBox(height: 10),
        for (final s in left.skip(1))
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: CoachSessionCard(session: s, who: s.memberName ?? s.title),
          ),
      ],
      const SizedBox(height: 26),
      DashCard(
        onTap: () => onSelectTab?.call(4),
        child: Row(children: [
          _Money(label: l.coachEarned(DateFormat.MMMM(L10n.localeName).format(now)), value: t.collectedThisMonth),
          const SizedBox(width: 16),
          _Money(label: l.coachToCollect, value: t.feesDueTotal),
        ]),
      ),
    ];
  }

  static String _day2(Object? v) {
    final d = parseDay(v);
    return d == null ? '' : DateFormat.MMMEd(L10n.localeName).format(d);
  }
}

class _Money extends StatelessWidget {
  final String label;
  final num value;
  const _Money({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: AppTypography.caption.copyWith(color: context.palette.textSecondary)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: AnimatedCount(value: value.round(), format: formatInr, style: AppTypography.heading.copyWith(color: context.palette.text)),
          ),
        ]),
      );
}

/// The next session, in the deep teal of the running track, counting down to its start.
class _NextSession extends StatelessWidget {
  final CoachSession session;
  final VoidCallback? onOpen;
  const _NextSession({required this.session, this.onOpen});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, s = session, now = DateTime.now();
    final minutes = s.startsAt.difference(now).inMinutes + 1;
    final when = now.isAfter(s.startsAt)
        ? l.coachOnNow
        : minutes <= 60
            ? l.coachStartsIn('$minutes')
            : l.coachStartsAt(sessionTime(s));
    return Material(
      color: AppColors.ink,
      borderRadius: BorderRadius.circular(28),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(LucideIcons.clock3, size: 16, color: AppColors.primary),
              const SizedBox(width: 6),
              Expanded(child: Text(when, style: AppTypography.bodySmall.copyWith(color: Colors.white, fontWeight: FontWeight.w700))),
            ]),
            const SizedBox(height: 14),
            Text(s.memberName ?? s.title, style: AppTypography.display.copyWith(color: Colors.white, fontSize: 30)),
            const SizedBox(height: 4),
            Text([s.title, s.online ? l.coachOnline : (s.location ?? l.coachInPerson)].join(', '),
                style: AppTypography.bodySmall.copyWith(color: AppColors.tealSoft)),
            if (s.canJoin(now)) ...[
              const SizedBox(height: 18),
              JoinCallButton(session: s),
            ] else if (s.online) ...[
              const SizedBox(height: 14),
              Text(l.coachJoinOpens, style: AppTypography.caption.copyWith(color: AppColors.tealSoft)),
            ],
          ]),
        ),
      ),
    );
  }
}
