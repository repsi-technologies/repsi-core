import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../shared/widgets/repsi_bottom_sheet.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../../shared/widgets/repsi_empty_state.dart';
import '../../../shared/widgets/repsi_error_state.dart';
import '../../../shared/widgets/repsi_skeleton.dart';
import '../../../shared/widgets/repsi_text_field.dart';
import '../finance_tools/owner_tools_common.dart';
import 'owner_reports_api.dart';

const _reports = <(String, String, IconData)>[
  ('revenue', 'Revenue', LucideIcons.indianRupee),
  ('memberships', 'Memberships', LucideIcons.users),
  ('attendance', 'Attendance', LucideIcons.clock),
  ('dues', 'Dues', LucideIcons.handCoins),
  ('trainers', 'Trainers', LucideIcons.dumbbell),
  ('classes', 'Classes', LucideIcons.calendarRange),
];

const _ranges = <(int, String)>[
  (7, 'Last 7 days'),
  (30, 'Last 30 days'),
  (90, 'Last 90 days'),
  (365, 'Last 12 months'),
];

const _groups = <(String, String)>[('day', 'Day'), ('week', 'Week'), ('month', 'Month')];

const _exportFormats = <(String, String, String, IconData)>[
  ('csv', 'CSV', 'text/csv', LucideIcons.fileText),
  ('xlsx', 'Excel', 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', LucideIcons.fileSpreadsheet),
  ('pdf', 'PDF', 'application/pdf', LucideIcons.fileDown),
];

String _reportLabel(String type) => _reports.firstWhere((r) => r.$1 == type, orElse: () => (type, type, LucideIcons.chartBar)).$2;

String _rangeLabel(int days) =>
    _ranges.firstWhere((r) => r.$1 == days, orElse: () => (days, 'Last $days days')).$2;

final _moneyKey = RegExp(r'collected|refunds|net|expenses|profit|outstanding|average_payment|revenue|balance|amount');

String _humanKey(String k) {
  final s = k.replaceAll('_', ' ');
  return s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

String _cell(Object? value, String kind) {
  if (value == null || value == '') return '—';
  if (kind == 'money' && value is num) return formatInr(value);
  if (kind == 'number' && value is num) return formatCount(value);
  if (kind == 'date') {
    final d = DateTime.tryParse(value.toString());
    if (d != null && value.toString().length <= 10) return prettyDay(d);
  }
  return value.toString();
}

/// Business reports for owners (mirrors the web dashboard's reports centre): pick a report,
/// period and grouping, read the headline numbers and rows, export CSV/Excel/PDF, save views.
class OwnerReportsView extends ConsumerStatefulWidget {
  const OwnerReportsView({super.key});

  @override
  ConsumerState<OwnerReportsView> createState() => _OwnerReportsViewState();
}

class _OwnerReportsViewState extends ConsumerState<OwnerReportsView> {
  String _type = 'revenue';
  int _days = 30;
  String _groupBy = 'day';
  String? _exporting;

  ReportQuery get _query => (type: _type, days: _days, groupBy: _groupBy);

  Future<void> _refresh() async {
    ref.invalidate(ownerSavedReportsProvider);
    await ref.refresh(ownerReportProvider(_query).future).then((_) {}, onError: (_) {});
  }

  Future<void> _export((String, String, String, IconData) f) async {
    final (format, label, mime, _) = f;
    setState(() => _exporting = format);
    try {
      final filters = ReportQueryFilters(days: _days, groupBy: _groupBy);
      final bytes = await ref.read(ownerReportsApiProvider).export(_type, format, filters);
      if (!mounted) return;
      await saveAndAnnounce(context, bytes,
          fileName: '$_type-${isoDay(filters.start)}-to-${isoDay(filters.end)}.$format', mimeType: mime);
    } catch (e) {
      if (mounted) showSnack(context, errorText(e, 'Could not export the $label file.'), error: true);
    } finally {
      if (mounted) setState(() => _exporting = null);
    }
  }

  Future<void> _saveView() async {
    final saved = await RepsiBottomSheet.show<SavedReportView>(
      context: context,
      title: 'Save this view',
      child: _SaveViewForm(type: _type, days: _days, groupBy: _groupBy),
    );
    if (saved != null && mounted) {
      ref.invalidate(ownerSavedReportsProvider);
      showSnack(context, '“${saved.name}” saved.');
    }
  }

  void _open(SavedReportView s) {
    setState(() {
      if (_reports.any((r) => r.$1 == s.reportType)) _type = s.reportType;
      if (s.relativeDays != null) _days = s.relativeDays!;
      if (s.groupBy != null && _groups.any((g) => g.$1 == s.groupBy)) _groupBy = s.groupBy!;
    });
  }

  Future<void> _removeSaved(SavedReportView s) async {
    final ok = await confirmOwnerAction(
      context,
      title: 'Delete “${s.name}”?',
      confirmLabel: 'Delete',
      destructive: true,
      content: Text('Only the saved shortcut is removed. Your reports and data are not affected.',
          style: AppTypography.body.copyWith(color: context.palette.textSecondary)),
    );
    if (!ok || !mounted) return;
    try {
      await ref.read(ownerReportsApiProvider).removeSaved(s.id);
    } catch (e) {
      if (mounted) showSnack(context, errorText(e, 'Could not delete the saved view.'), error: true);
    }
    ref.invalidate(ownerSavedReportsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final report = ref.watch(ownerReportProvider(_query));
    final saved = ref.watch(ownerSavedReportsProvider).valueOrNull ?? const [];

    return OwnerToolScaffold(
      title: 'Reports',
      onRefresh: _refresh,
      actions: [
        IconButton(
          tooltip: 'Save this view',
          icon: const Icon(LucideIcons.bookmarkPlus, size: 20),
          onPressed: _saveView,
        ),
        _exporting != null
            ? const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)))
            : PopupMenuButton<(String, String, String, IconData)>(
                tooltip: 'Export',
                icon: const Icon(LucideIcons.download, size: 20),
                onSelected: _export,
                itemBuilder: (_) => [
                  for (final f in _exportFormats)
                    PopupMenuItem(
                      value: f,
                      child: Row(children: [
                        Icon(f.$4, size: 18, color: p.textSecondary),
                        const SizedBox(width: AppSpacing.md),
                        Text('Export ${f.$2}'),
                      ]),
                    ),
                ],
              ),
        const SizedBox(width: AppSpacing.xs),
      ],
      children: [
        Text('Built from your gym\'s own records.', style: AppTypography.bodySmall.copyWith(color: p.textMuted)),
        const SizedBox(height: AppSpacing.md),
        _ChipStrip(children: [
          for (final r in _reports)
            ChoiceChip(
              avatar: Icon(r.$3, size: 16, color: _type == r.$1 ? p.primaryDark : p.textSecondary),
              label: Text(r.$2),
              selected: _type == r.$1,
              showCheckmark: false,
              selectedColor: p.primarySoft,
              labelStyle: AppTypography.labelMedium.copyWith(
                  fontWeight: FontWeight.w600, color: _type == r.$1 ? p.primaryDark : p.textSecondary),
              onSelected: (_) => setState(() => _type = r.$1),
            ),
        ]),
        const SizedBox(height: AppSpacing.md),
        LayoutBuilder(builder: (context, c) {
          final period = _PeriodPicker(value: _days, onChanged: (d) => setState(() => _days = d));
          final group = SegmentedButton<String>(
            showSelectedIcon: false,
            segments: [for (final g in _groups) ButtonSegment(value: g.$1, label: Text(g.$2))],
            selected: {_groupBy},
            onSelectionChanged: (s) => setState(() => _groupBy = s.first),
          );
          if (c.maxWidth < 520) {
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              period,
              const SizedBox(height: AppSpacing.sm),
              group,
            ]);
          }
          return Row(children: [Expanded(child: period), const SizedBox(width: AppSpacing.md), group]);
        }),
        if (saved.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          Text('Saved views', style: AppTypography.caption.copyWith(color: p.textMuted, fontWeight: FontWeight.w600)),
          const SizedBox(height: AppSpacing.xs),
          _ChipStrip(children: [
            for (final s in saved)
              InputChip(
                avatar: Icon(LucideIcons.bookmark, size: 14, color: p.textSecondary),
                label: Text(s.name),
                onPressed: () => _open(s),
                deleteIcon: const Icon(LucideIcons.x, size: 14),
                deleteButtonTooltipMessage: 'Delete saved view ${s.name}',
                onDeleted: () => _removeSaved(s),
              ),
          ]),
        ],
        const SizedBox(height: AppSpacing.lg),
        report.when(
          skipLoadingOnRefresh: false,
          loading: () => const _ReportSkeleton(),
          error: (e, _) => RepsiErrorState(
            title: 'Could not run the report',
            message: errorText(e),
            onRetry: () => ref.invalidate(ownerReportProvider(_query)),
          ),
          data: (r) => _ReportBody(
            report: r,
            onLonger: _days < 365 ? () => setState(() => _days = _ranges.firstWhere((x) => x.$1 > _days).$1) : null,
          ),
        ),
      ],
    );
  }
}

class _ChipStrip extends StatelessWidget {
  const _ChipStrip({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(width: AppSpacing.sm),
            children[i],
          ],
        ]),
      );
}

class _PeriodPicker extends StatelessWidget {
  const _PeriodPicker({required this.value, required this.onChanged});
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PopupMenuButton<int>(
      tooltip: 'Period',
      initialValue: value,
      onSelected: onChanged,
      itemBuilder: (_) => [for (final r in _ranges) PopupMenuItem(value: r.$1, child: Text(r.$2))],
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
          border: Border.all(color: p.border),
        ),
        child: Row(children: [
          Icon(LucideIcons.calendarRange, size: 16, color: p.textSecondary),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(_rangeLabel(value),
                style: AppTypography.labelMedium.copyWith(fontWeight: FontWeight.w600, color: p.text)),
          ),
          Icon(LucideIcons.chevronDown, size: 16, color: p.textMuted),
        ]),
      ),
    );
  }
}

class _ReportSkeleton extends StatelessWidget {
  const _ReportSkeleton();

  @override
  Widget build(BuildContext context) => Column(children: [
        Row(children: [
          for (var i = 0; i < 2; i++) ...[
            if (i > 0) const SizedBox(width: AppSpacing.md),
            const Expanded(
                child: RepsiSkeleton(height: 72, borderRadius: BorderRadius.all(Radius.circular(AppSpacing.radiusCard)))),
          ],
        ]),
        const SizedBox(height: AppSpacing.md),
        const OwnerListSkeleton(rows: 4, rowHeight: 84),
      ]);
}

class _ReportBody extends StatefulWidget {
  const _ReportBody({required this.report, this.onLonger});
  final ReportResult report;
  final VoidCallback? onLonger;

  @override
  State<_ReportBody> createState() => _ReportBodyState();
}

class _ReportBodyState extends State<_ReportBody> {
  static const _pageSize = 30;
  int _visible = _pageSize;

  @override
  void didUpdateWidget(covariant _ReportBody old) {
    super.didUpdateWidget(old);
    if (!identical(old.report, widget.report)) _visible = _pageSize;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final r = widget.report;
    final tiles = r.summary.entries.where((e) => e.value is num || e.value is String).take(8).toList();
    final rows = r.rows.take(_visible).toList();

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (r.title.isNotEmpty)
        OwnerSectionHeader(r.title,
            subtitle: r.start.isEmpty ? null : '${_cell(r.start, 'date')} to ${_cell(r.end, 'date')}'),
      if (tiles.isNotEmpty) ...[
        LayoutBuilder(builder: (context, c) {
          final cols = c.maxWidth >= 640 ? 4 : 2;
          final w = (c.maxWidth - AppSpacing.md * (cols - 1)) / cols;
          return Wrap(spacing: AppSpacing.md, runSpacing: AppSpacing.md, children: [
            for (final e in tiles)
              SizedBox(
                width: w,
                child: OwnerPanel(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: OwnerStat(
                    label: _humanKey(e.key),
                    value: e.value is num
                        ? (_moneyKey.hasMatch(e.key) ? formatInr(e.value as num) : formatCount(e.value as num))
                        : e.value.toString(),
                  ),
                ),
              ),
          ]);
        }),
        const SizedBox(height: AppSpacing.lg),
      ],
      if (r.rows.isEmpty)
        RepsiEmptyState(
          icon: LucideIcons.chartColumn,
          title: 'Nothing in this period',
          message: 'Try a longer period or a different report.',
          actionLabel: widget.onLonger == null ? null : 'Try a longer period',
          onAction: widget.onLonger,
        )
      else ...[
        Row(children: [
          Expanded(
            child: Text('${formatCount(r.rows.length)} rows',
                style: AppTypography.caption.copyWith(color: p.textMuted, fontWeight: FontWeight.w600)),
          ),
        ]),
        const SizedBox(height: AppSpacing.sm),
        LayoutBuilder(builder: (context, c) {
          final wide = c.maxWidth >= 640 && r.columns.length <= 8;
          return wide ? _ReportTable(columns: r.columns, rows: rows) : _ReportCards(columns: r.columns, rows: rows);
        }),
        if (r.rows.length > _visible) ...[
          const SizedBox(height: AppSpacing.md),
          RepsiButton(
            text: 'Show ${formatCount((r.rows.length - _visible).clamp(0, _pageSize))} more',
            variant: RepsiButtonVariant.outline,
            isFullWidth: true,
            onPressed: () => setState(() => _visible += _pageSize),
          ),
        ],
      ],
    ]);
  }
}

/// Phone layout: each row is a card; the first text/date column is the title.
class _ReportCards extends StatelessWidget {
  const _ReportCards({required this.columns, required this.rows});
  final List<ReportColumn> columns;
  final List<Map<String, dynamic>> rows;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (columns.isEmpty) return const SizedBox.shrink();
    final titleCol = columns.firstWhere((c) => !c.isNumeric, orElse: () => columns.first);
    final rest = columns.where((c) => c != titleCol).toList();

    return OwnerListPanel(children: [
      for (final row in rows)
        Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_cell(row[titleCol.key], titleCol.kind),
                style: AppTypography.body.copyWith(fontWeight: FontWeight.w700, color: p.text)),
            if (rest.isNotEmpty) const SizedBox(height: AppSpacing.sm),
            LayoutBuilder(builder: (context, c) {
              final w = (c.maxWidth - AppSpacing.md) / 2;
              return Wrap(spacing: AppSpacing.md, runSpacing: AppSpacing.sm, children: [
                for (final col in rest)
                  SizedBox(
                    width: w,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(col.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.caption.copyWith(color: p.textMuted)),
                      Text(
                        _cell(row[col.key], col.kind),
                        style: col.isNumeric
                            ? AppTypography.tabularNumber(fontSize: 14, color: p.text)
                            : AppTypography.bodySmall.copyWith(color: p.text),
                      ),
                    ]),
                  ),
              ]);
            }),
          ]),
        ),
    ]);
  }
}

/// Wide layout: a real table, horizontally scrollable if the columns don't fit.
class _ReportTable extends StatelessWidget {
  const _ReportTable({required this.columns, required this.rows});
  final List<ReportColumn> columns;
  final List<Map<String, dynamic>> rows;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return OwnerPanel(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        child: LayoutBuilder(builder: (context, c) {
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: c.maxWidth),
              child: DataTable(
                headingRowColor: WidgetStatePropertyAll(p.surfaceSecondary),
                headingTextStyle: AppTypography.caption.copyWith(color: p.textSecondary, fontWeight: FontWeight.w700),
                dataTextStyle: AppTypography.bodySmall.copyWith(color: p.text),
                dividerThickness: 0.6,
                horizontalMargin: AppSpacing.lg,
                columnSpacing: AppSpacing.xl,
                headingRowHeight: 40,
                columns: [
                  for (final col in columns) DataColumn(label: Text(col.label), numeric: col.isNumeric),
                ],
                rows: [
                  for (final row in rows)
                    DataRow(cells: [
                      for (final col in columns)
                        DataCell(Text(
                          _cell(row[col.key], col.kind),
                          style: col.isNumeric ? AppTypography.tabularNumber(fontSize: 13, color: p.text) : null,
                        )),
                    ]),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _SaveViewForm extends ConsumerStatefulWidget {
  const _SaveViewForm({required this.type, required this.days, required this.groupBy});
  final String type;
  final int days;
  final String groupBy;

  @override
  ConsumerState<_SaveViewForm> createState() => _SaveViewFormState();
}

class _SaveViewFormState extends ConsumerState<_SaveViewForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: '${_reportLabel(widget.type)} – ${_rangeLabel(widget.days).toLowerCase()}');
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await ref
          .read(ownerReportsApiProvider)
          .save(_name.text.trim(), widget.type, relativeDays: widget.days, groupBy: widget.groupBy);
      if (mounted) Navigator.pop(context, saved);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = errorText(e, 'Could not save the view.');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Form(
      key: _form,
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (_error != null) SheetError(_error!),
        Text(
          '${_reportLabel(widget.type)} · ${_rangeLabel(widget.days)} · by ${widget.groupBy}. '
          'The period moves with the calendar, so it always shows the latest days.',
          style: AppTypography.bodySmall.copyWith(color: p.textSecondary),
        ),
        const SizedBox(height: AppSpacing.md),
        RepsiTextField(
          label: 'Name',
          controller: _name,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _save(),
          validator: (v) {
            final t = (v ?? '').trim();
            if (t.length < 2) return 'Give it a name (2+ characters)';
            if (t.length > 150) return 'Keep it under 150 characters';
            return null;
          },
        ),
        const SizedBox(height: AppSpacing.lg),
        RepsiButton(
          text: 'Save view',
          leadingIcon: const Icon(LucideIcons.bookmark, size: 18, color: Colors.white),
          isFullWidth: true,
          isLoading: _saving,
          onPressed: _saving ? null : _save,
        ),
      ]),
    );
  }
}
