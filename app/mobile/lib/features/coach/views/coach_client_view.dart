import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/providers/api_provider.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/widgets/dash_widgets.dart';
import '../../../shared/widgets/repsi_avatar.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../coaching/coaching_labels.dart';
import '../../coaching/data/coaching_api.dart';
import '../../member/presentation/views/trainer_chat_view.dart';
import '../../owner_tools/records/member_records_views.dart' show MemberMeasurementsView;
import '../../owner_tools/records/records_kit.dart' show FieldKind, FieldSpec, RecordForm;
import '../../trainer/views/assign_plans_view.dart';
import '../../trainer/views/trainer_diet_plan_view.dart';
import '../../trainer/views/trainer_records_views.dart' show ClientNotesView;
import '../coach_api.dart';
import '../coach_widgets.dart';
import 'book_session_view.dart';
import 'form_checks_view.dart';

/// Everything the trainer keeps about one client: goal and injuries first, then plans, progress,
/// sessions and fees. A client's gym and private records are never part of this.
class CoachClientView extends ConsumerWidget {
  final String memberId;
  final String name;
  final String? phone;
  const CoachClientView({super.key, required this.memberId, required this.name, this.phone});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n, p = context.palette;
    final goal = ref.watch(memberGoalProvider(memberId));
    final injuries = ref.watch(injuriesProvider(memberId));
    final now = DateTime.now();
    final sessions = [
      for (final s in ref.watch(coachSessionsProvider).valueOrNull ?? const <CoachSession>[])
        if (s.memberId == memberId && s.scheduled && s.endsAt.isAfter(now)) s,
    ];
    void push(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(backgroundColor: p.background, actions: [
        if (phone != null)
          IconButton(
              tooltip: l.coachWhatsApp,
              icon: const Icon(LucideIcons.messageCircle),
              onPressed: () => openWhatsApp(context, phone, l.coachHi(name.split(' ').first))),
      ]),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 32), children: [
        Row(children: [
          RepsiAvatar(name: name, size: 64),
          const SizedBox(width: 16),
          Expanded(child: Text(name, style: AppTypography.heading.copyWith(color: p.text))),
        ]),
        const SizedBox(height: 18),
        Row(children: [
          Expanded(
            child: RepsiButton(
                text: l.message, isFullWidth: true, leadingIcon: const Icon(LucideIcons.messageSquare, size: 18),
                onPressed: () => push(TrainerChatView(memberId: memberId, asTrainer: true))),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: RepsiButton(
                text: l.coachBook, variant: RepsiButtonVariant.secondary, isFullWidth: true,
                leadingIcon: const Icon(LucideIcons.calendarPlus, size: 18), onPressed: () => bookSession(context, ref, memberId: memberId)),
          ),
        ]),
        const SizedBox(height: 18),
        DashCard(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(children: [
            DashListRow(
              icon: LucideIcons.flag,
              title: goal.valueOrNull?.goal.label(l) ?? l.coachNoGoal,
              subtitle: goal.valueOrNull == null
                  ? null
                  : [goal.value!.level.label(l), l.daysPerWeekValue(goal.value!.daysPerWeek), l.unitMinutes(goal.value!.sessionMinutes)].join(', '),
            ),
            DashListRow(
              icon: LucideIcons.heartPulse,
              title: l.coachInjuries,
              subtitle: injuries.isLoading ? null : (injuries.valueOrNull ?? l.coachNoInjuries),
              onTap: () => editInjuries(context, ref, memberId, injuries.valueOrNull),
            ),
          ]),
        ),
        if (sessions.isNotEmpty) ...[
          const SizedBox(height: 24),
          DashSectionHeader(l.coachNextSession),
          const SizedBox(height: 10),
          CoachSessionCard(session: sessions.first, who: L10n.date(sessions.first.startsAt)),
        ],
        const SizedBox(height: 24),
        DashSectionHeader(l.coachNavPlans),
        const SizedBox(height: 10),
        DashCard(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(children: [
            DashListRow(icon: LucideIcons.dumbbell, title: l.assignPlans, subtitle: l.coachAssignHint,
                onTap: () => push(AssignPlansView(memberId: memberId, memberName: name))),
            DashListRow(icon: LucideIcons.salad, title: l.dietPlan, onTap: () => push(TrainerDietPlanView(memberId: memberId, memberName: name))),
          ]),
        ),
        const SizedBox(height: 24),
        DashSectionHeader(l.coachProgress),
        const SizedBox(height: 10),
        DashCard(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(children: [
            DashListRow(icon: LucideIcons.ruler, title: l.coachMeasurements, onTap: () => push(MemberMeasurementsView(memberId: memberId))),
            DashListRow(icon: LucideIcons.video, title: l.coachFormChecks, onTap: () => push(FormChecksView(memberId: memberId))),
            DashListRow(icon: LucideIcons.stickyNote, title: l.coachPrivateNotes, subtitle: l.coachPrivateNotesHint,
                onTap: () => push(ClientNotesView(memberId: memberId, memberName: name))),
          ]),
        ),
        const SizedBox(height: 24),
        DashSectionHeader(l.coachFees),
        const SizedBox(height: 10),
        DashCard(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: DashListRow(icon: LucideIcons.indianRupee, title: l.coachFeesAndPayments, subtitle: l.coachFeesHint,
              onTap: () => context.push('/members/$memberId')),
        ),
      ]),
    );
  }
}

/// The trainer and the client can both keep injuries up to date.
Future<void> editInjuries(BuildContext context, WidgetRef ref, String memberId, String? now) async {
  final l = context.l10n;
  final api = ref.read(apiClientProvider);
  final saved = await RecordForm.open(
      context,
      RecordForm(
        title: l.coachInjuries,
        note: l.coachInjuriesHint,
        saveLabel: l.commonSave,
        initial: {'injuries': now},
        fields: [FieldSpec('injuries', l.coachInjuries, kind: FieldKind.lines)],
        onSave: (v) => api.put<dynamic>('/coach/clients/$memberId/injuries', data: {'injuries': v['injuries'] ?? ''}),
      ));
  if (saved) ref.invalidate(injuriesProvider(memberId));
}
