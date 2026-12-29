import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/providers/api_provider.dart';
import '../../../core/api/api_endpoints.dart';
import '../../../core/api/api_error.dart';
import '../../../l10n/l10n.dart';

/// "Report this answer", shown under everything the AI writes. The report goes to the Repsi team,
/// never to the person's gym. Google Play expects this inside any app with AI-written answers.
class AiReportButton extends StatelessWidget {
  /// Which tool wrote it: coach | workout | diet | meal_photo | insights | report_summary.
  final String feature;

  /// The answer as the person sees it; sent with the report so the team can read it.
  final String answer;

  const AiReportButton({super.key, required this.feature, required this.answer});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton.icon(
        onPressed: answer.trim().isEmpty ? null : () => _open(context),
        style: TextButton.styleFrom(
          foregroundColor: palette.textSecondary,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          minimumSize: const Size(48, 48),
          textStyle: AppTypography.caption.copyWith(fontWeight: FontWeight.w600),
        ),
        icon: const Icon(LucideIcons.flag, size: 14),
        label: Text(context.l10n.aiReport),
      ),
    );
  }

  Future<void> _open(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final sentText = context.l10n.aiReportSent;
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => _AiReportSheet(feature: feature, answer: answer),
    );
    if (sent == true) messenger.showSnackBar(SnackBar(content: Text(sentText)));
  }
}

class _AiReportSheet extends ConsumerStatefulWidget {
  final String feature;
  final String answer;
  const _AiReportSheet({required this.feature, required this.answer});

  @override
  ConsumerState<_AiReportSheet> createState() => _AiReportSheetState();
}

class _AiReportSheetState extends ConsumerState<_AiReportSheet> {
  static const _maxAnswer = 6000; // the server's limit

  final _details = TextEditingController();
  String? _reason;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_reason == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final answer = widget.answer.trim();
    final details = _details.text.trim();
    try {
      await ref.read(apiClientProvider).post(ApiEndpoints.aiAnswerReports, data: {
        'feature': widget.feature,
        'reason': _reason,
        'answer': answer.length > _maxAnswer ? answer.substring(0, _maxAnswer) : answer,
        if (details.isNotEmpty) 'details': details,
      });
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e is ApiError ? e.message : context.l10n.errorGeneric;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final palette = context.palette;
    final reasons = <(String, String)>[
      ('wrong', l.aiReportWrong),
      ('unsafe', l.aiReportUnsafe),
      ('offensive', l.aiReportOffensive),
      ('other', l.chatReasonOther),
    ];
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.pageHorizontalPadding, 0, AppSpacing.pageHorizontalPadding, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l.aiReportTitle, style: AppTypography.sectionHeading.copyWith(color: palette.text)),
            const SizedBox(height: 4),
            Text(l.aiReportDesc, style: AppTypography.bodySecondary.copyWith(color: palette.textSecondary)),
            const SizedBox(height: 8),
            RadioGroup<String>(
              groupValue: _reason,
              onChanged: (v) => setState(() => _reason = v),
              child: Column(children: [
                for (final (id, label) in reasons)
                  RadioListTile<String>(value: id, title: Text(label), dense: true, contentPadding: EdgeInsets.zero),
              ]),
            ),
            TextField(
              controller: _details,
              maxLength: 1000,
              maxLines: 3,
              minLines: 2,
              decoration: InputDecoration(labelText: l.chatReportDetails),
            ),
            const SizedBox(height: 8),
            if (_error != null) ...[
              Text(_error!, style: AppTypography.bodySmall.copyWith(color: palette.errorDark)),
              const SizedBox(height: 8),
            ],
            FilledButton(
              onPressed: _reason == null || _busy ? null : _send,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              child: _busy
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(l.chatReportSend),
            ),
          ],
        ),
      ),
    );
  }
}

/// A meal plan from the API (`{name, meals: [{title, items: [{food, portion, calories}]}]}`) as plain text.
String dietPlanText(Map<dynamic, dynamic> plan) => [
      '${plan['name'] ?? ''}',
      for (final m in (plan['meals'] as List? ?? const []).whereType<Map>()) ...[
        '${m['title'] ?? m['slot'] ?? ''}',
        for (final it in (m['items'] as List? ?? const []).whereType<Map>())
          '- ${[it['food'], it['portion'], if (it['calories'] != null) '${it['calories']} kcal'].nonNulls.join(', ')}',
      ],
      if (plan['notes'] != null) '${plan['notes']}',
    ].where((s) => s.trim().isNotEmpty).join('\n');
