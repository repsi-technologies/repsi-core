import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/providers/api_provider.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/widgets/dash_widgets.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../auth/providers/auth_provider.dart';
import '../../owner_tools/finance_tools/owner_tools_common.dart' show errorText, ownerPagePadding, showSnack;
import '../../owner_tools/records/records_kit.dart' show FieldKind, FieldSpec, RecordForm, jsonList, when;
import '../coach_api.dart';
import '../coach_widgets.dart';
import '../../../shared/widgets/repsi_empty_state.dart';
import '../../../shared/widgets/repsi_error_state.dart';
import '../../../shared/widgets/repsi_skeleton.dart';

final _formChecksProvider = FutureProvider.autoDispose.family<List<Json>, String?>((ref, memberId) async {
  final res = await ref
      .watch(apiClientProvider)
      .get<dynamic>('/coach/form-checks', queryParameters: {if (memberId != null) 'member_id': memberId});
  return jsonList(res.data);
});

/// Videos clients send of an exercise, and the trainer's feedback. A client sees only their own.
class FormChecksView extends ConsumerWidget {
  final String? memberId;
  const FormChecksView({super.key, this.memberId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n, p = context.palette;
    final trainer = ref.watch(authProvider.select((s) => s.user?.isOwner)) ?? false;
    final rows = ref.watch(_formChecksProvider(memberId));
    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(backgroundColor: p.background, title: Text(l.coachFormChecks, style: AppTypography.heading.copyWith(color: p.text))),
      floatingActionButton: trainer
          ? null
          : FloatingActionButton.extended(onPressed: () => _send(context, ref), icon: const Icon(LucideIcons.plus, size: 18), label: Text(l.coachSendVideo)),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(_formChecksProvider(memberId)),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: ownerPagePadding(context, bottom: 96),
          children: rows.when(
            skipLoadingOnReload: true,
            loading: () => const [RepsiSkeleton(height: 120)],
            error: (e, _) => [RepsiErrorState(message: errorText(e, l.errorGeneric), onRetry: () => ref.invalidate(_formChecksProvider(memberId)))],
            data: (list) => [
              if (list.isEmpty)
                RepsiEmptyState(icon: LucideIcons.video, title: l.coachNoVideos, message: trainer ? l.coachNoVideosTrainer : l.coachNoVideosClient),
              for (final f in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: DashCard(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Text(trainer ? '${f['member_name']}, ${f['exercise']}' : '${f['exercise']}',
                          style: AppTypography.sectionHeading.copyWith(color: p.text)),
                      Text(when(f['created_at']), style: AppTypography.caption.copyWith(color: p.textSecondary)),
                      if (f['note'] != null) ...[const SizedBox(height: 8), Text('${f['note']}', style: AppTypography.bodySmall.copyWith(color: p.text))],
                      const SizedBox(height: 12),
                      Row(children: [
                        Expanded(
                          child: RepsiButton(
                              text: l.coachWatch, variant: RepsiButtonVariant.secondary, isFullWidth: true,
                              leadingIcon: const Icon(LucideIcons.play, size: 16), onPressed: () => openLink(context, '${f['video_url']}')),
                        ),
                        if (trainer) ...[
                          const SizedBox(width: 10),
                          Expanded(
                            child: RepsiButton(
                                text: f['feedback'] == null ? l.coachGiveFeedback : l.coachEditFeedback, isFullWidth: true,
                                variant: f['feedback'] == null ? RepsiButtonVariant.primary : RepsiButtonVariant.secondary,
                                onPressed: () => _answer(context, ref, f)),
                          ),
                        ],
                      ]),
                      if (f['feedback'] != null) ...[
                        const SizedBox(height: 14),
                        Text(l.coachFeedback, style: AppTypography.caption.copyWith(color: p.textSecondary)),
                        const SizedBox(height: 2),
                        Text('${f['feedback']}', style: AppTypography.body.copyWith(color: p.text)),
                      ] else if (!trainer) ...[
                        const SizedBox(height: 12),
                        Text(l.coachWaitingFeedback, style: AppTypography.caption.copyWith(color: p.textSecondary)),
                      ],
                    ]),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _answer(BuildContext context, WidgetRef ref, Json f) async {
    final l = context.l10n, api = ref.read(apiClientProvider);
    if (await RecordForm.open(
        context,
        RecordForm(
          title: '${f['exercise']}',
          saveLabel: l.coachSendFeedback,
          initial: {'feedback': f['feedback']},
          fields: [FieldSpec('feedback', l.coachFeedback, kind: FieldKind.lines, required: true)],
          onSave: (v) => api.post<dynamic>('/coach/form-checks/${f['id']}/feedback', data: v),
        ))) {
      ref.invalidate(_formChecksProvider(memberId));
      ref.invalidate(coachTodayProvider);
    }
  }

  Future<void> _send(BuildContext context, WidgetRef ref) async {
    final l = context.l10n, api = ref.read(apiClientProvider);
    if (await RecordForm.open(
        context,
        RecordForm(
          title: l.coachSendVideo,
          note: l.coachSendVideoHint,
          saveLabel: l.coachSendVideo,
          fields: [
            FieldSpec('exercise', l.coachExercise, required: true),
            FieldSpec('video_url', l.coachVideoLink, required: true, hint: 'https://'),
            FieldSpec('note', l.coachVideoNote, kind: FieldKind.lines),
          ],
          onSave: (v) => api.post<dynamic>('/coach/form-checks', data: v),
        ))) {
      ref.invalidate(_formChecksProvider(memberId));
      if (context.mounted) showSnack(context, l.coachVideoSent);
    }
  }
}
