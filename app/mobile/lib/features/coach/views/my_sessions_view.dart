import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/widgets/repsi_empty_state.dart';
import '../../../shared/widgets/repsi_error_state.dart';
import '../../../shared/widgets/repsi_skeleton.dart';
import '../../owner_tools/finance_tools/owner_tools_common.dart' show errorText, ownerPagePadding;
import '../coach_api.dart';
import '../coach_widgets.dart';

/// Coming personal-training sessions with the call button for online ones: a member's own, or
/// (from a reminder) the trainer's.
class MySessionsView extends ConsumerWidget {
  final bool asTrainer;
  const MySessionsView({super.key, this.asTrainer = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n, p = context.palette, now = DateTime.now();
    final sessions = ref.watch(coachSessionsProvider);
    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(backgroundColor: p.background, title: Text(l.coachMySessions, style: AppTypography.heading.copyWith(color: p.text))),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(coachSessionsProvider),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: ownerPagePadding(context),
          children: sessions.when(
            skipLoadingOnReload: true,
            loading: () => const [RepsiSkeleton(height: 96)],
            error: (e, _) => [RepsiErrorState(message: errorText(e, l.errorGeneric), onRetry: () => ref.invalidate(coachSessionsProvider))],
            data: (all) {
              final next = [for (final s in all) if (s.endsAt.isAfter(now)) s];
              if (next.isEmpty) {
                return [RepsiEmptyState(icon: LucideIcons.calendarDays, title: l.noUpcomingSessions, message: l.coachMySessionsHint)];
              }
              DateTime? day;
              return [
                for (final s in next) ...[
                  if (day == null || !DateUtils.isSameDay(day, s.startsAt))
                    Padding(
                      padding: const EdgeInsets.only(top: 12, bottom: 8),
                      child: Text(DateFormat.MMMMEEEEd(L10n.localeName).format(day = s.startsAt),
                          style: AppTypography.sectionHeading.copyWith(color: p.text)),
                    ),
                  Padding(padding: const EdgeInsets.only(bottom: 10), child: CoachSessionCard(session: s, who: (asTrainer ? s.memberName : s.trainerName) ?? s.title)),
                ],
              ];
            },
          ),
        ),
      ),
    );
  }
}
