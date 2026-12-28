import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/providers/api_provider.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/widgets/dash_widgets.dart';
import '../../../shared/widgets/repsi_empty_state.dart';
import '../../../shared/widgets/repsi_error_state.dart';
import '../../../shared/widgets/repsi_skeleton.dart';
import '../../owner_tools/finance_tools/owner_tools_common.dart' show confirmOwnerAction, errorText, showSnack;
import '../coach_api.dart';
import '../coach_widgets.dart';
import 'book_session_view.dart';
import 'coach_client_view.dart';

/// A week at a time: pick a day, see its sessions, book, move, finish or cancel them.
class CoachCalendarView extends ConsumerStatefulWidget {
  const CoachCalendarView({super.key});

  @override
  ConsumerState<CoachCalendarView> createState() => _CoachCalendarViewState();
}

class _CoachCalendarViewState extends ConsumerState<CoachCalendarView> {
  static DateTime _dayOf(DateTime d) => DateTime(d.year, d.month, d.day);
  DateTime _day = _dayOf(DateTime.now());

  DateTime get _monday => DateTime(_day.year, _day.month, _day.day - (_day.weekday - 1));

  void _week(int by) => setState(() => _day = DateTime(_day.year, _day.month, _day.day + 7 * by));

  Future<void> _do(Future<void> Function() work, String done) async {
    try {
      await work();
      if (mounted) showSnack(context, done);
    } catch (e) {
      if (mounted) showSnack(context, errorText(e, context.l10n.errorGeneric), error: true);
    }
    ref.invalidate(coachSessionsProvider);
    ref.invalidate(coachTodayProvider);
  }

  Map<String, VoidCallback> _menu(CoachSession s) {
    final l = context.l10n, api = ref.read(apiClientProvider);
    if (!s.scheduled) return const {};
    return {
      if (s.startsAt.isBefore(DateTime.now())) ...{
        l.coachMarkDone: () => _do(() => api.post<dynamic>('/appointments/${s.id}/complete'), l.sessionCompleted),
        l.coachMarkNoShow: () => _do(() => api.post<dynamic>('/appointments/${s.id}/complete?no_show=true'), l.sessionNoShow),
      } else
        l.coachMove: () => bookSession(context, ref, session: s),
      l.coachCancelSession: () async {
        final ok = await confirmOwnerAction(context, title: l.coachCancelSession, content: Text(l.coachCancelAsk), confirmLabel: l.coachCancelSession, destructive: true);
        if (ok) await _do(() => api.post<dynamic>('/appointments/${s.id}/cancel', data: {'reason': l.coachCancelReason}), l.sessionCancelled);
      },
    };
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, p = context.palette, today = _dayOf(DateTime.now());
    final sessions = ref.watch(coachSessionsProvider);
    final all = sessions.valueOrNull ?? const <CoachSession>[];
    final shown = [for (final s in all) if (_dayOf(s.startsAt) == _day) s];
    return Scaffold(
      backgroundColor: p.background,
      floatingActionButton: FloatingActionButton.extended(
          heroTag: 'book', onPressed: () => bookSession(context, ref, day: _day), icon: const Icon(LucideIcons.plus, size: 18), label: Text(l.coachBook)),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(coachSessionsProvider);
            await ref.read(coachSessionsProvider.future).then((_) {}, onError: (_) {});
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(AppSpacing.pageHorizontalPadding, 16, AppSpacing.pageHorizontalPadding, 96),
            children: [
              DashPageHeader(DateFormat.yMMMM(L10n.localeName).format(_day), actions: [
                IconButton(tooltip: l.coachWeekBefore, onPressed: () => _week(-1), icon: const Icon(LucideIcons.chevronLeft)),
                IconButton(tooltip: l.coachWeekAfter, onPressed: () => _week(1), icon: const Icon(LucideIcons.chevronRight)),
              ]),
              Row(children: [
                for (var i = 0; i < 7; i++)
                  Expanded(child: _dayCell(DateTime(_monday.year, _monday.month, _monday.day + i), today, all)),
              ]),
              const SizedBox(height: 20),
              if (sessions.isLoading && !sessions.hasValue)
                const RepsiSkeleton(height: 96)
              else if (sessions.hasError && !sessions.hasValue)
                RepsiErrorState(message: errorText(sessions.error!, l.errorGeneric), onRetry: () => ref.invalidate(coachSessionsProvider))
              else if (shown.isEmpty)
                RepsiEmptyState(icon: LucideIcons.calendarDays, title: l.coachNothingBooked, message: l.coachNothingBookedHint)
              else
                for (final s in shown)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: CoachSessionCard(
                      session: s,
                      who: s.memberName ?? s.title,
                      menu: _menu(s),
                      onTap: s.memberId == null
                          ? null
                          : () => Navigator.of(context).push(
                              MaterialPageRoute<void>(builder: (_) => CoachClientView(memberId: s.memberId!, name: s.memberName ?? ''))),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dayCell(DateTime d, DateTime today, List<CoachSession> all) {
    final p = context.palette, on = d == _day;
    final count = all.where((s) => _dayOf(s.startsAt) == d && s.status != 'CANCELLED').length;
    return Semantics(
      button: true,
      selected: on,
      label: '${DateFormat.MMMMEEEEd(L10n.localeName).format(d)}, $count',
      excludeSemantics: true,
      child: InkWell(
        onTap: () => setState(() => _day = d),
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 180),
          margin: const EdgeInsets.symmetric(horizontal: 2),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(color: on ? AppColors.ink : Colors.transparent, borderRadius: BorderRadius.circular(AppSpacing.radiusCard)),
          child: Column(children: [
            Text(DateFormat.E(L10n.localeName).format(d), maxLines: 1, overflow: TextOverflow.clip,
                style: AppTypography.caption.copyWith(fontSize: 11, color: on ? AppColors.tealSoft : p.textSecondary)),
            const SizedBox(height: 4),
            Text('${d.day}',
                style: AppTypography.sectionHeading.copyWith(color: on ? Colors.white : (d == today ? p.primaryDark : p.text))),
            const SizedBox(height: 4),
            Container(
                width: 6, height: 6,
                decoration: BoxDecoration(shape: BoxShape.circle, color: count > 0 ? AppColors.primary : Colors.transparent)),
          ]),
        ),
      ),
    );
  }
}
