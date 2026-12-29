import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/api/api_endpoints.dart';
import '../../../core/api/api_error.dart';
import '../../../core/providers/api_provider.dart';
import '../../../l10n/l10n.dart';

/// AI is for people aged 18 and over (the AI services require it), while Repsi is for 13 and over.
/// The server enforces this on every request; the app only asks the question it needs.
enum AiAccess {
  /// Known to be 18 or over, or an older server that doesn't ask: go ahead.
  allowed,

  /// Under 18: the server answers with Repsi's built-in suggestions.
  under18,

  /// The question was closed without an answer.
  unanswered,
}

/// The server's `age_status`: adult | minor | unknown, or null when it couldn't be read.
final aiAgeProvider = FutureProvider<String?>((ref) async {
  try {
    final res = await ref.watch(apiClientProvider).get<Map<String, dynamic>>(ApiEndpoints.aiAge);
    return res.data?['age_status']?.toString();
  } catch (_) {
    return null;
  }
});

/// Call before anything that uses AI. Asks for the birth month the first time.
Future<AiAccess> askAiAge(BuildContext context, WidgetRef ref) async {
  var status = await ref.read(aiAgeProvider.future);
  // Only "adult" is final: the rest can change on the server (a birthday, a corrected record).
  if (status != 'adult') status = await ref.refresh(aiAgeProvider.future);
  if (status == 'unknown') {
    if (!context.mounted) return AiAccess.unanswered;
    status = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => const _BirthMonthSheet(),
    );
    if (status == null) return AiAccess.unanswered;
  }
  return status == 'minor' ? AiAccess.under18 : AiAccess.allowed;
}

/// Says why AI wasn't used, where the screen has no place for the server's own notice.
void showAiAdultsOnly(BuildContext context) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.aiAdultsOnly)));

class _BirthMonthSheet extends ConsumerStatefulWidget {
  const _BirthMonthSheet();

  @override
  ConsumerState<_BirthMonthSheet> createState() => _BirthMonthSheetState();
}

class _BirthMonthSheetState extends ConsumerState<_BirthMonthSheet> {
  int? _month;
  int? _year;
  bool _busy = false;
  String? _error;

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final res = await ref
          .read(apiClientProvider)
          .put<Map<String, dynamic>>(ApiEndpoints.aiAge, data: {'year': _year, 'month': _month});
      ref.invalidate(aiAgeProvider);
      if (mounted) Navigator.of(context).pop(res.data?['age_status']?.toString() ?? 'unknown');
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
    final now = DateTime.now();
    final monthName = DateFormat.MMMM(Localizations.localeOf(context).toString());
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.pageHorizontalPadding, 0, AppSpacing.pageHorizontalPadding, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l.aiAgeTitle, style: AppTypography.sectionHeading.copyWith(color: palette.text)),
          const SizedBox(height: 4),
          // Doesn't say which ages can use AI, so nobody is led to a different answer.
          Text(l.aiAgeText, style: AppTypography.bodySecondary.copyWith(color: palette.textSecondary)),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              flex: 3,
              child: DropdownButtonFormField<int>(
                key: const Key('ai-age-month'),
                isExpanded: true,
                decoration: InputDecoration(labelText: l.aiAgeMonth),
                items: [
                  for (var m = 1; m <= 12; m++)
                    DropdownMenuItem(value: m, child: Text(monthName.format(DateTime(2000, m)), overflow: TextOverflow.ellipsis)),
                ],
                onChanged: _busy ? null : (v) => setState(() => _month = v),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: DropdownButtonFormField<int>(
                key: const Key('ai-age-year'),
                isExpanded: true,
                decoration: InputDecoration(labelText: l.aiAgeYear),
                items: [
                  for (var y = now.year; y >= now.year - 110; y--) DropdownMenuItem(value: y, child: Text('$y')),
                ],
                onChanged: _busy ? null : (v) => setState(() => _year = v),
              ),
            ),
          ]),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: AppTypography.bodySmall.copyWith(color: palette.errorDark)),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _month == null || _year == null || _busy ? null : _save,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            child: _busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(l.commonContinue),
          ),
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            child: Text(l.commonCancel),
          ),
        ],
      ),
    );
  }
}
