import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_typography.dart';
import '../../app/theme/repsi_palette.dart';
import '../navigation/repsi_adaptive_scaffold.dart';
import '../../app/theme/app_spacing.dart';

/// One column of a [RepsiDataTable].
class RepsiColumn<T> {
  final String label;
  final Widget Function(BuildContext context, T row) cell;

  /// Server-side sort key; null means the column is not sortable.
  final String? sortKey;

  /// Relative width; [fixedWidth] wins when set.
  final int flex;
  final double? fixedWidth;
  final bool numeric;

  const RepsiColumn({
    required this.label,
    required this.cell,
    this.sortKey,
    this.flex = 1,
    this.fixedWidth,
    this.numeric = false,
  });
}

/// The admin list used by every dashboard screen (members, payments, attendance, reports…).
///
/// Data stays on the server: the table only reports what the user asked for ([onSort],
/// [onPageChanged], [onSelectionChanged]) and renders the page it is given. On phones it
/// switches to [mobileRowBuilder] cards when one is supplied. Cell text is selectable so staff can
/// copy a phone number or invoice id, which plain Flutter web does not allow.
class RepsiDataTable<T> extends StatelessWidget {
  final List<RepsiColumn<T>> columns;
  final List<T> rows;
  final String Function(T row) rowId;

  final bool loading;
  final Widget? empty;

  final String? sortKey;
  final bool sortAscending;
  final void Function(String key, bool ascending)? onSort;

  /// 1-based page; pagination shows when [total] and [onPageChanged] are set.
  final int page;
  final int pageSize;
  final int? total;
  final ValueChanged<int>? onPageChanged;

  /// Selection appears when [onSelectionChanged] is set.
  final Set<String> selected;
  final ValueChanged<Set<String>>? onSelectionChanged;

  final ValueChanged<T>? onRowTap;
  final Widget Function(BuildContext context, T row)? mobileRowBuilder;

  const RepsiDataTable({
    super.key,
    required this.columns,
    required this.rows,
    required this.rowId,
    this.loading = false,
    this.empty,
    this.sortKey,
    this.sortAscending = true,
    this.onSort,
    this.page = 1,
    this.pageSize = 25,
    this.total,
    this.onPageChanged,
    this.selected = const {},
    this.onSelectionChanged,
    this.onRowTap,
    this.mobileRowBuilder,
  });

  bool get _selectable => onSelectionChanged != null;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final narrow = !RepsiBreakpoints.isWide(context) && mobileRowBuilder != null;

    final Widget content;
    if (rows.isEmpty && !loading) {
      content = Padding(
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: Center(
          child: empty ??
              Text('Nothing here yet',
                  style: AppTypography.body.copyWith(color: palette.textMuted)),
        ),
      );
    } else if (narrow) {
      content = Column(
        children: [
          for (final row in rows)
            InkWell(
              onTap: onRowTap == null ? null : () => onRowTap!(row),
              child: mobileRowBuilder!(context, row),
            ),
        ],
      );
    } else {
      content = Column(
        children: [
          _header(context),
          for (final row in rows) _row(context, row),
        ],
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surface,
        border: palette.cardBorder,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (loading) const LinearProgressIndicator(minHeight: 2),
            SelectionArea(child: content),
            if (total != null && onPageChanged != null) _pager(context),
          ],
        ),
      ),
    );
  }

  Widget _cellBox(RepsiColumn<T> column, Widget child) {
    final aligned = Align(
      alignment: column.numeric ? Alignment.centerRight : Alignment.centerLeft,
      // Right-aligned numbers would otherwise touch a left-aligned column after them ("PER MONTHSTATUS").
      child: column.numeric ? Padding(padding: const EdgeInsets.only(right: 24), child: child) : child,
    );
    return column.fixedWidth != null
        ? SizedBox(width: column.fixedWidth, child: aligned)
        : Expanded(flex: column.flex, child: aligned);
  }

  Widget _checkbox(bool? value, ValueChanged<bool?> onChanged) => SizedBox(
        width: 40,
        child: Checkbox(
          value: value,
          tristate: value == null,
          onChanged: onChanged,
          activeColor: AppColors.primary,
        ),
      );

  Widget _header(BuildContext context) {
    final palette = context.palette;
    final ids = rows.map(rowId).toSet();
    final selectedHere = ids.where(selected.contains).length;
    final allState = selectedHere == 0
        ? false
        : selectedHere == ids.length
            ? true
            : null;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: palette.surfaceSecondary,
        border: Border(bottom: BorderSide(color: palette.border)),
      ),
      child: Row(
        children: [
          if (_selectable)
            _checkbox(allState, (_) {
              final next = {...selected};
              if (allState == true) {
                next.removeAll(ids);
              } else {
                next.addAll(ids);
              }
              onSelectionChanged!(next);
            }),
          for (final column in columns)
            _cellBox(column, _headerLabel(context, column)),
        ],
      ),
    );
  }

  Widget _headerLabel(BuildContext context, RepsiColumn<T> column) {
    final palette = context.palette;
    final active = column.sortKey != null && column.sortKey == sortKey;
    final style = AppTypography.caption.copyWith(
      fontWeight: FontWeight.w700,
      letterSpacing: 0.3,
      color: active ? palette.text : palette.textSecondary,
    );
    final label = Text(column.label.toUpperCase(), style: style);
    if (column.sortKey == null || onSort == null) return label;

    return InkWell(
      borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      onTap: () => onSort!(column.sortKey!, active ? !sortAscending : true),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            label,
            const SizedBox(width: 4),
            Icon(
              !active
                  ? LucideIcons.chevronsUpDown
                  : sortAscending
                      ? LucideIcons.chevronUp
                      : LucideIcons.chevronDown,
              size: 14,
              color: active ? palette.text : palette.textMuted,
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, T row) {
    final palette = context.palette;
    final id = rowId(row);
    final isSelected = selected.contains(id);

    return Material(
      color: isSelected ? palette.primarySoft : Colors.transparent,
      child: InkWell(
        onTap: onRowTap == null ? null : () => onRowTap!(row),
        hoverColor: palette.surfaceHover,
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: palette.borderLight)),
          ),
          child: Row(
            children: [
              if (_selectable)
                _checkbox(isSelected, (value) {
                  final next = {...selected};
                  value == true ? next.add(id) : next.remove(id);
                  onSelectionChanged!(next);
                }),
              for (final column in columns)
                _cellBox(
                  column,
                  DefaultTextStyle.merge(
                    style: AppTypography.body.copyWith(fontSize: 14, color: palette.text),
                    child: column.cell(context, row),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pager(BuildContext context) {
    final palette = context.palette;
    final count = total!;
    final pages = count == 0 ? 1 : (count / pageSize).ceil();
    final first = count == 0 ? 0 : (page - 1) * pageSize + 1;
    final last = (page * pageSize).clamp(0, count);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: palette.border))),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '$first–$last of $count',
              style: AppTypography.caption.copyWith(color: palette.textSecondary),
            ),
          ),
          IconButton(
            tooltip: 'Previous page',
            onPressed: page > 1 ? () => onPageChanged!(page - 1) : null,
            icon: const Icon(LucideIcons.chevronLeft, size: 18),
          ),
          Text('$page / $pages', style: AppTypography.caption),
          IconButton(
            tooltip: 'Next page',
            onPressed: page < pages ? () => onPageChanged!(page + 1) : null,
            icon: const Icon(LucideIcons.chevronRight, size: 18),
          ),
        ],
      ),
    );
  }
}
