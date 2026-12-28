import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/api/api_client.dart';
import '../../../core/api/api_error.dart';
import '../../../core/files/file_export.dart';
import '../../../shared/widgets/repsi_skeleton.dart';

/// Shared building blocks for the owner tools screens (finance tools, offers, reports):
/// money formatting, page padding, panels, pills, confirmations and authorised file downloads.

final _inr0 = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
final _inr2 = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 2);
final _count = NumberFormat.decimalPattern('en_IN');

/// ₹ with Indian grouping (₹1,25,000); paise only when there are any.
String formatInr(num value) {
  final v = value.toDouble();
  return (v - v.roundToDouble()).abs() < 0.005 ? _inr0.format(v) : _inr2.format(v);
}

String formatCount(num value) => _count.format(value);

String isoDay(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime? parseDay(Object? v) => v == null ? null : DateTime.tryParse(v.toString());

String prettyDay(DateTime d) => DateFormat('d MMM yyyy').format(d);

String prettyDateTime(DateTime d) => DateFormat('d MMM, h:mm a').format(d.toLocal());

double asDouble(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;
int asInt(Object? v) => asDouble(v).round();

String errorText(Object e, [String fallback = 'Something went wrong. Check your connection and try again.']) =>
    e is ApiError ? e.message : fallback;

/// Fetches a file (receipt PDF, report export) with the auth header. Errors keep the server's
/// own message: a bytes response would otherwise lose FastAPI's `detail`.
Future<Uint8List> fetchBytes(ApiClient api, String path, {Map<String, dynamic>? query}) async {
  try {
    final res = await api.dio.get<List<int>>(path,
        queryParameters: query, options: Options(responseType: ResponseType.bytes));
    return Uint8List.fromList(res.data ?? const []);
  } on DioException catch (e) {
    final raw = e.response?.data;
    if (raw is List<int>) {
      try {
        final decoded = jsonDecode(utf8.decode(raw));
        final detail = decoded is Map ? decoded['detail'] : null;
        if (detail is String) throw ApiError(message: detail, statusCode: e.response?.statusCode);
        if (detail is Map && detail['message'] != null) {
          throw ApiError(message: detail['message'].toString(), statusCode: e.response?.statusCode);
        }
      } on FormatException {
        // Not JSON: fall through to the generic mapping.
      }
    }
    throw ApiError.fromDio(e);
  }
}

/// Saves a downloaded file with the app's file export helper and tells the user where it went.
Future<void> saveAndAnnounce(BuildContext context, Uint8List bytes,
    {required String fileName, required String mimeType}) async {
  final messenger = ScaffoldMessenger.of(context);
  final path = await saveFile(bytes, fileName: fileName, mimeType: mimeType);
  messenger.showSnackBar(SnackBar(
    content: Text(path == null ? 'Downloaded $fileName' : 'Saved to $path'),
    duration: const Duration(seconds: 6),
  ));
}

void showSnack(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(message),
    backgroundColor: error ? context.palette.error : null,
  ));
}

/// Side padding that keeps content ~900 px wide on tablets and desktops.
EdgeInsets ownerPagePadding(BuildContext context, {double top = AppSpacing.xs, double bottom = AppSpacing.xxxl}) {
  final width = MediaQuery.sizeOf(context).width;
  final side = math.max(AppSpacing.lg, (width - 900) / 2);
  return EdgeInsets.fromLTRB(side, top, side, bottom);
}

/// Owner screen scaffold: themed app bar, pull-to-refresh list, constrained width.
class OwnerToolScaffold extends StatelessWidget {
  const OwnerToolScaffold({
    super.key,
    required this.title,
    required this.onRefresh,
    required this.children,
    this.actions,
    this.floatingActionButton,
  });

  final String title;
  final Future<void> Function() onRefresh;
  final List<Widget> children;
  final List<Widget>? actions;
  final Widget? floatingActionButton;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        backgroundColor: p.background,
        surfaceTintColor: Colors.transparent,
        title: Text(title, style: AppTypography.heading.copyWith(color: p.text, fontWeight: FontWeight.w700)),
        actions: actions,
      ),
      floatingActionButton: floatingActionButton,
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: ownerPagePadding(context, bottom: floatingActionButton == null ? AppSpacing.xxxl : 96),
          children: children,
        ),
      ),
    );
  }
}

class OwnerSectionHeader extends StatelessWidget {
  const OwnerSectionHeader(this.title, {super.key, this.subtitle, this.trailing});
  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Semantics(
                header: true,
                child: Text(title, style: AppTypography.sectionHeading.copyWith(color: p.text, fontSize: 17)),
              ),
              if (subtitle != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(subtitle!, style: AppTypography.caption.copyWith(color: p.textMuted)),
                ),
            ]),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Bordered surface card used for lists and forms.
class OwnerPanel extends StatelessWidget {
  const OwnerPanel({super.key, required this.child, this.padding = const EdgeInsets.all(AppSpacing.lg)});
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        border: p.cardBorder,
      ),
      child: child,
    );
  }
}

/// A list inside a panel with hairline dividers between rows.
class OwnerListPanel extends StatelessWidget {
  const OwnerListPanel({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return OwnerPanel(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        child: Column(children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: p.borderLight),
            children[i],
          ],
        ]),
      ),
    );
  }
}

enum PillTone { success, warning, error, info, neutral, brand }

class OwnerPill extends StatelessWidget {
  const OwnerPill(this.label, {super.key, this.tone = PillTone.neutral, this.icon});
  final String label;
  final PillTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (bg, fg) = switch (tone) {
      PillTone.success => (p.successSoft, p.successDark),
      PillTone.warning => (p.warningSoft, p.warningDark),
      PillTone.error => (p.errorSoft, p.errorDark),
      PillTone.info => (p.infoSoft, p.info),
      PillTone.brand => (p.primarySoft, p.primaryDark),
      PillTone.neutral => (p.surfaceSubtle, p.textSecondary),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppSpacing.radiusPill)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 12, color: fg), const SizedBox(width: 4)],
        Text(label, style: AppTypography.caption.copyWith(fontSize: 11, fontWeight: FontWeight.w700, color: fg)),
      ]),
    );
  }
}

/// Small headline figure (label over value) for summary rows.
class OwnerStat extends StatelessWidget {
  const OwnerStat({super.key, required this.label, required this.value, this.color});
  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.caption.copyWith(color: p.textMuted)),
      const SizedBox(height: 2),
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(value, style: AppTypography.tabularNumber(fontSize: 18, fontWeight: FontWeight.w700, color: color ?? p.text)),
      ),
    ]);
  }
}

class OwnerListSkeleton extends StatelessWidget {
  const OwnerListSkeleton({super.key, this.rows = 4, this.rowHeight = 64});
  final int rows;
  final double rowHeight;

  @override
  Widget build(BuildContext context) => Column(children: [
        for (var i = 0; i < rows; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: RepsiSkeleton(
                height: rowHeight, borderRadius: const BorderRadius.all(Radius.circular(AppSpacing.radiusDefault))),
          ),
      ]);
}

/// Inline error inside a section: message plus a retry link (the page keeps its other sections).
class OwnerInlineError extends StatelessWidget {
  const OwnerInlineError({super.key, required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: p.errorSoft,
        borderRadius: BorderRadius.circular(AppSpacing.radiusDefault),
      ),
      child: Row(children: [
        Icon(LucideIcons.circleAlert, size: 18, color: p.errorDark),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: Text(message, style: AppTypography.bodySmall.copyWith(color: p.errorDark))),
        TextButton(onPressed: onRetry, child: const Text('Retry')),
      ]),
    );
  }
}

/// Inline empty message for a section (full-page empty states use RepsiEmptyState).
class OwnerInlineEmpty extends StatelessWidget {
  const OwnerInlineEmpty({super.key, required this.icon, required this.message});
  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return OwnerPanel(
      child: Row(children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(color: p.surfaceSubtle, borderRadius: BorderRadius.circular(AppSpacing.radiusTile)),
          child: Icon(icon, size: 18, color: p.textMuted),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(child: Text(message, style: AppTypography.body.copyWith(color: p.textSecondary))),
      ]),
    );
  }
}

/// Confirmation for money and destructive actions. Returns true only on an explicit confirm.
Future<bool> confirmOwnerAction(
  BuildContext context, {
  required String title,
  required Widget content,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: content),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: destructive ? ctx.palette.error : AppColors.primary),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return ok == true;
}

/// One label/value row inside a confirmation dialog.
class ConfirmLine extends StatelessWidget {
  const ConfirmLine(this.label, this.value, {super.key, this.emphasise = false});
  final String label;
  final String value;
  final bool emphasise;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(children: [
        Expanded(child: Text(label, style: AppTypography.body.copyWith(color: p.textSecondary))),
        const SizedBox(width: AppSpacing.md),
        Flexible(
          child: Text(value,
              textAlign: TextAlign.right,
              style: AppTypography.tabularNumber(
                  fontSize: emphasise ? 17 : 15, fontWeight: emphasise ? FontWeight.w700 : FontWeight.w600, color: p.text)),
        ),
      ]),
    );
  }
}

/// Error banner shown at the top of a bottom-sheet form.
class SheetError extends StatelessWidget {
  const SheetError(this.message, {super.key});
  final String message;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(color: p.errorSoft, borderRadius: BorderRadius.circular(AppSpacing.radiusDefault)),
      child: Text(message, style: AppTypography.bodySmall.copyWith(color: p.errorDark)),
    );
  }
}

/// Label above a group of choice chips in forms.
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.xs),
        child: Text(text,
            style: AppTypography.labelMedium.copyWith(color: context.palette.textSecondary, fontWeight: FontWeight.w600)),
      );
}

/// Tappable read-only field that opens a date picker.
class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.firstDate,
    this.lastDate,
    this.clearable = false,
    this.placeholder = 'Not set',
  });

  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final DateTime? firstDate;
  final DateTime? lastDate;
  final bool clearable;
  final String placeholder;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      FieldLabel(label),
      Material(
        color: p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
          side: BorderSide(color: p.border),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
          onTap: () async {
            final now = DateTime.now();
            final picked = await showDatePicker(
              context: context,
              initialDate: value ?? (lastDate != null && lastDate!.isBefore(now) ? lastDate! : now),
              firstDate: firstDate ?? DateTime(now.year - 3),
              lastDate: lastDate ?? DateTime(now.year + 5),
            );
            if (picked != null) onChanged(picked);
          },
          child: Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Row(children: [
              Icon(LucideIcons.calendar, size: 16, color: p.textMuted),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(value == null ? placeholder : prettyDay(value!),
                    style: AppTypography.body.copyWith(color: value == null ? p.textMuted : p.text)),
              ),
              if (clearable && value != null)
                IconButton(
                  tooltip: 'Clear $label',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(LucideIcons.x, size: 16, color: p.textMuted),
                  onPressed: () => onChanged(null),
                ),
            ]),
          ),
        ),
      ),
    ]);
  }
}
