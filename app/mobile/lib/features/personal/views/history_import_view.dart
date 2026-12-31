import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/api/api_error.dart';
import '../../../shared/widgets/dash_widgets.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../data/history_import.dart';
import '../data/personal_repository.dart';
import '../providers/personal_provider.dart';

/// Picks an export file; null when closed. Overridden in tests.
final historyFilePickerProvider = Provider<Future<Uint8List?> Function()>((_) => () async {
      final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: const ['zip', 'csv', 'gpx']);
      return file?.readAsBytes();
    });

/// Bring old runs from Strava and old calories from MyFitnessPal.
class HistoryImportView extends ConsumerStatefulWidget {
  const HistoryImportView({super.key});

  @override
  ConsumerState<HistoryImportView> createState() => _HistoryImportViewState();
}

class _HistoryImportViewState extends ConsumerState<HistoryImportView> {
  HistoryImport? _found;
  bool _reading = false;
  int? _sent; // rows handled so far, while adding
  String? _error;
  String? _result;

  int get _total => (_found?.activities.length ?? 0) + (_found?.foodDays.length ?? 0);

  Future<void> _pick() async {
    setState(() {
      _error = null;
      _result = null;
    });
    try {
      final bytes = await ref.read(historyFilePickerProvider)();
      if (bytes == null || !mounted) return;
      setState(() => _reading = true);
      final found = await compute(parseHistoryFile, bytes);
      if (!mounted) return;
      setState(() {
        _found = found.isEmpty ? null : found;
        if (found.isEmpty) _error = 'There is nothing to add in this file.';
      });
    } on ImportFormatException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'This file could not be read. If it is very big, unzip it and choose activities.csv.');
    } finally {
      if (mounted) setState(() => _reading = false);
    }
  }

  Future<void> _add() async {
    final found = _found!;
    final repo = ref.read(personalRepositoryProvider);
    var added = 0, same = 0, refused = found.unreadable;
    setState(() {
      _sent = 0;
      _error = null;
    });

    Future<void> send(List<Map<String, dynamic>> rows, Future<(int, int)> Function(List<Map<String, dynamic>>) call) async {
      try {
        final (a, s) = await call(rows);
        added += a;
        same += s;
      } on ApiError catch (e) {
        if (e.statusCode != 422) rethrow;
        // One odd row must not cost the others: find it by halving.
        if (rows.length == 1) {
          refused++;
          return;
        }
        await send(rows.sublist(0, rows.length ~/ 2), call);
        await send(rows.sublist(rows.length ~/ 2), call);
      }
    }

    try {
      for (final batch in activityBatches(found.activities)) {
        await send(batch, repo.syncActivities);
        if (!mounted) return;
        setState(() => _sent = _sent! + batch.length);
      }
      for (var i = 0; i < found.foodDays.length; i += 200) {
        final batch = found.foodDays.sublist(i, (i + 200).clamp(0, found.foodDays.length));
        await send(batch, repo.importFoodDays);
        if (!mounted) return;
        setState(() => _sent = _sent! + batch.length);
      }
      ref.read(personalFitnessProvider.notifier).refreshAll();
      setState(() {
        _found = null;
        _result = [
          'Added $added.',
          if (same > 0) '$same were already here.',
          if (refused > 0) '$refused could not be read.',
        ].join(' ');
      });
    } catch (e) {
      if (mounted) {
        setState(() => _error =
            '${e is ApiError ? e.message : 'The connection dropped.'} ${added > 0 ? '$added were added. ' : ''}Tap Add again to finish; nothing is added twice.');
      }
    } finally {
      if (mounted) setState(() => _sent = null);
    }
  }

  static String _range(List<Map<String, dynamic>> rows, String key) {
    final days = [for (final r in rows) (r[key] as String).substring(0, 10)]..sort();
    String f(String d) => DateFormat('d MMM yyyy').format(DateTime.parse(d));
    return days.first == days.last ? f(days.first) : '${f(days.first)} to ${f(days.last)}';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final found = _found;
    final body = AppTypography.body.copyWith(color: p.textSecondary);
    final number = NumberFormat.decimalPattern();
    Widget how(String title, List<String> steps) => DashCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: AppTypography.labelLarge.copyWith(color: p.text)),
            for (final (i, s) in steps.indexed)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(width: 22, child: Text('${i + 1}.', style: body)),
                  Expanded(child: Text(s, style: body)),
                ]),
              ),
          ]),
        );
    return PopScope(
      canPop: _sent == null,
      child: Scaffold(
        backgroundColor: p.background,
        appBar: AppBar(backgroundColor: p.background, title: Text('Bring your history', style: AppTypography.heading.copyWith(color: p.text))),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(AppSpacing.pageHorizontalPadding, 4, AppSpacing.pageHorizontalPadding, 32),
              children: [
                if (_result != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: DashCard(
                      child: Row(children: [
                        Icon(LucideIcons.circleCheck, color: p.success),
                        const SizedBox(width: 10),
                        Expanded(child: Text(_result!, style: AppTypography.labelLarge.copyWith(color: p.text))),
                      ]),
                    ),
                  ),
                if (found != null) ...[
                  DashCard(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      if (found.activities.isNotEmpty) ...[
                        Text('${number.format(found.activities.length)} ${found.activities.length == 1 ? 'activity' : 'activities'}',
                            style: AppTypography.heading.copyWith(color: p.text)),
                        Text(_range(found.activities, 'started_at'), style: body),
                        () {
                          final maps = found.activities.where((a) => a['stream'] != null).length;
                          return Text(maps == 0 ? 'Times and distances, without maps.' : '$maps with a map. They stay private to you.', style: body);
                        }(),
                      ],
                      if (found.foodDays.isNotEmpty) ...[
                        Text('${number.format(found.foodDays.map((e) => e['logged_on']).toSet().length)} days of meals', style: AppTypography.heading.copyWith(color: p.text)),
                        Text(_range(found.foodDays, 'logged_on'), style: body),
                        Text('Days you already logged in Repsi are left as they are.', style: body),
                      ],
                      const SizedBox(height: 16),
                      if (_sent != null) ...[
                        DashBar(value: _total == 0 ? 0 : _sent! / _total, height: 8),
                        const SizedBox(height: 8),
                        Text('Adding ${number.format(_sent)} of ${number.format(_total)}. Keep this page open.', style: body),
                      ] else
                        RepsiButton(text: 'Add to Repsi', isFullWidth: true, onPressed: _add),
                    ]),
                  ),
                  const SizedBox(height: 12),
                ],
                if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(_error!, style: AppTypography.body.copyWith(color: p.error))),
                if (_sent == null)
                  found == null
                      ? RepsiButton(text: 'Choose file', isFullWidth: true, isLoading: _reading, onPressed: _reading ? null : _pick)
                      : TextButton(onPressed: _pick, child: const Text('Choose another file')),
                const SizedBox(height: 20),
                how('From Strava', const [
                  'On strava.com open Settings, then My Account.',
                  'Under "Download or Delete Your Account" choose Get Started, then Request Your Archive. You don\'t have to delete anything.',
                  'Strava emails you a zip file. Save it on this phone and choose it here.',
                ]),
                const SizedBox(height: 12),
                how('From MyFitnessPal', const [
                  'On myfitnesspal.com open Reports, then Export Data. MyFitnessPal only offers this to Premium members.',
                  'You get a zip file by email. Choose it here.',
                ]),
                const SizedBox(height: 14),
                Text('The file is read on your phone. Only your activities and meal totals are sent to Repsi. Weight is not in these files.', style: AppTypography.caption.copyWith(color: p.textMuted)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
