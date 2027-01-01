import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/responsive/responsive.dart';
import '../../../shared/widgets/dash_widgets.dart';
import '../../../shared/widgets/repsi_badge.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../../shared/widgets/repsi_data_table.dart';
import '../../../shared/widgets/repsi_skeleton.dart';
import '../data/admin_client.dart';
import 'admin_form.dart';
import 'admin_search.dart';

export 'admin_charts.dart';
export 'admin_form.dart';

/// Counts changes made anywhere on the platform pages. Every open page reads its data again when it
/// moves, so a list is never behind the details opened from it.
final adminChangesProvider = StateProvider.autoDispose<int>((ref) => 0);

/// What every platform page needs: the client, the admin's permissions, things it loads, and ways to
/// change something and say how it went.
mixin AdminScreen<W extends ConsumerStatefulWidget> on ConsumerState<W> {
  late final AdminClient api = ref.read(adminClientProvider);
  final _queries = <AdminQuery<dynamic>>[];

  @override
  void initState() {
    super.initState();
    ref.listenManual(adminChangesProvider, (_, __) {
      for (final q in _queries) {
        q.reload();
      }
    });
  }

  AdminQuery<T> query<T>(Future<T> Function() load) {
    final q = AdminQuery<T>(load)..addListener(_loaded);
    _queries.add(q);
    return q;
  }

  void _loaded() {
    if (mounted) setState(() {});
  }

  bool can(String permission) => ref.watch(adminMeProvider).valueOrNull?.can(permission) ?? false;

  void toast(String text, {bool error = false}) => adminToast(context, text, error: error);

  /// Everything on screen, and the waiting counts in the menu, are read again.
  void changed() {
    if (!mounted) return;
    ref.read(adminChangesProvider.notifier).state++;
    ref.invalidate(adminTasksProvider);
  }

  /// Does something straight away and says how it went.
  Future<bool> attempt(Future<void> Function() action, [String? done, bool changes = true]) async {
    try {
      await action();
      if (!mounted) return true;
      if (done != null) toast(done);
      if (changes) changed();
      return true;
    } catch (e) {
      if (mounted) toast(adminError(e), error: true);
      return false;
    }
  }

  /// Asks first, in a window that stays open until it worked.
  Future<bool> ask(
    String title, {
    String? text,
    List<AdminField> fields = const [],
    required String submit,
    bool danger = false,
    double maxWidth = 480,
    Widget Function(Json values)? extra,
    String? Function(Json values)? check,
    String? done,
    required Future<Object?> Function(Json v) onSubmit,
  }) async {
    final ok = await showAdminForm(context,
        title: title, description: text, fields: fields, submit: submit, danger: danger, maxWidth: maxWidth, extra: extra, check: check, onSubmit: onSubmit);
    if (ok && mounted) {
      if (done != null) toast(done);
      changed();
    }
    return ok;
  }

  Future<void> export(String path, Map<String, dynamic> query, String fileName) => attempt(() async {
        final where = await api.download(path, query, fileName);
        if (mounted) toast(where == null ? 'Export downloaded' : 'Saved to $where');
      }, null, false);

  @override
  void dispose() {
    for (final q in _queries) {
      q.dispose();
    }
    super.dispose();
  }
}

void adminToast(BuildContext context, String text, {bool error = false}) {
  final p = context.palette;
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      width: context.isMobile ? null : 420,
      duration: Duration(seconds: error ? 7 : 4),
      backgroundColor: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusDefault),
        side: BorderSide(color: error ? p.error : p.success),
      ),
      content: Row(children: [
        Icon(error ? LucideIcons.triangleAlert : LucideIcons.circleCheck, size: 18, color: error ? p.error : p.success),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: AppTypography.bodySecondary.copyWith(color: p.text))),
      ]),
    ));
}

Future<void> adminOpen(String url) async {
  await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication, webOnlyWindowName: '_blank');
}

// ─── Page ──────────────────────────────────────────────────────────────────

/// Space at the sides of a page, for a page this wide.
double adminGutter(double width) => width >= 760 ? 28 : 16;

/// A platform page: title, what it is for, its actions, then the content.
class AdminPage extends StatelessWidget {
  const AdminPage({
    super.key,
    required this.title,
    this.description,
    this.actions = const [],
    this.back,
    this.titleExtra,
    required this.children,
    this.onRefresh,
  });

  final String title;
  final String? description;
  final List<Widget> actions;

  /// Where the back arrow goes, and what it is called.
  final (String label, String path)? back;

  /// Badges and contact details under the title.
  final Widget? titleExtra;
  final List<Widget> children;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= 760;
      final gutter = adminGutter(box.maxWidth);
      final heading = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Semantics(container: true, header: true, child: Text(title, style: AppTypography.heading.copyWith(color: p.text))),
        if (description != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: Text(description!, style: AppTypography.bodySecondary.copyWith(color: p.textSecondary)),
            ),
          ),
        if (titleExtra != null) Padding(padding: const EdgeInsets.only(top: 8), child: titleExtra),
      ]);
      final buttons = actions.isEmpty ? null : Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, alignment: wide ? WrapAlignment.end : WrapAlignment.start, children: actions);
      final list = ListView(
        padding: EdgeInsets.fromLTRB(gutter, wide ? 24 : 12, gutter, 40),
        children: [
          if (back != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4), foregroundColor: p.textSecondary),
                onPressed: () => context.go(back!.$2),
                icon: const Icon(LucideIcons.arrowLeft, size: 16),
                label: Text(back!.$1),
              ),
            ),
          if (wide && buttons != null)
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: heading),
              const SizedBox(width: 20),
              ConstrainedBox(constraints: BoxConstraints(maxWidth: box.maxWidth * 0.62), child: buttons),
            ])
          else ...[
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: heading),
              if (context.isMobile)
                IconButton(tooltip: 'Search', onPressed: () => showAdminSearch(context), icon: const Icon(LucideIcons.search, size: 20)),
            ]),
            if (buttons != null) Padding(padding: const EdgeInsets.only(top: 12), child: buttons),
          ],
          const SizedBox(height: 20),
          ...children,
        ],
      );
      return Material(
        color: p.background,
        child: SafeArea(bottom: false, child: onRefresh == null ? list : RefreshIndicator(onRefresh: onRefresh!, child: list)),
      );
    });
  }
}

/// Small button for page actions and rows.
class AdminButton extends StatelessWidget {
  const AdminButton(this.label, {super.key, this.icon, required this.onPressed, this.primary = false, this.danger = false, this.busy = false});
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool primary;
  final bool danger;
  final bool busy;

  @override
  Widget build(BuildContext context) => Semantics(
        // Its own thing for a screen reader, not part of the text beside it.
        container: true,
        button: true,
        enabled: onPressed != null,
        // As wide as its words, also where the button would fill the row.
        child: IntrinsicWidth(
            child: RepsiButton(
          text: label,
          size: RepsiButtonSize.small,
          variant: danger
              ? RepsiButtonVariant.destructive
              : primary
                  ? RepsiButtonVariant.primary
                  : RepsiButtonVariant.outline,
          isLoading: busy,
          leadingIcon: icon == null ? null : Icon(icon, size: 16),
          onPressed: onPressed,
        )),
      );
}

/// A button that shows it is working until its action ends.
class AdminTaskButton extends StatefulWidget {
  const AdminTaskButton(this.label, {super.key, this.icon, required this.onPressed, this.primary = false, this.danger = false});
  final String label;
  final IconData? icon;
  final Future<Object?> Function()? onPressed;
  final bool primary;
  final bool danger;

  @override
  State<AdminTaskButton> createState() => _AdminTaskButtonState();
}

class _AdminTaskButtonState extends State<AdminTaskButton> {
  bool _busy = false;
  @override
  Widget build(BuildContext context) => AdminButton(
        widget.label,
        icon: widget.icon,
        primary: widget.primary,
        danger: widget.danger,
        busy: _busy,
        onPressed: widget.onPressed == null
            ? null
            : () async {
                setState(() => _busy = true);
                try {
                  await widget.onPressed!();
                } finally {
                  if (mounted) setState(() => _busy = false);
                }
              },
      );
}

class AdminLink extends StatelessWidget {
  const AdminLink(this.label, {super.key, required this.onTap, this.external = false});
  final String label;
  final VoidCallback onTap;
  final bool external;

  @override
  Widget build(BuildContext context) => TextButton(
        style: TextButton.styleFrom(
          foregroundColor: context.palette.primaryDark,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          minimumSize: const Size(0, 36),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        onPressed: onTap,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
          if (external) const Padding(padding: EdgeInsets.only(left: 4), child: Icon(LucideIcons.externalLink, size: 14)),
        ]),
      );
}

/// Less used actions of a row or page, behind one button.
class AdminMenu extends StatelessWidget {
  const AdminMenu(this.items, {super.key, this.tooltip = 'More actions'});
  final List<(IconData icon, String label, VoidCallback onTap, bool danger)> items;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PopupMenuButton<int>(
      tooltip: tooltip,
      icon: const Icon(LucideIcons.ellipsisVertical, size: 18),
      color: p.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusDefault), side: BorderSide(color: p.border)),
      onSelected: (i) => items[i].$3(),
      itemBuilder: (_) => [
        for (var i = 0; i < items.length; i++)
          PopupMenuItem(
            value: i,
            child: Row(children: [
              Icon(items[i].$1, size: 18, color: items[i].$4 ? p.error : p.textSecondary),
              const SizedBox(width: 12),
              Text(items[i].$2, style: AppTypography.bodySecondary.copyWith(color: items[i].$4 ? p.error : p.text)),
            ]),
          ),
      ],
    );
  }
}

// ─── Cards, numbers, badges ────────────────────────────────────────────────

class AdminPanel extends StatelessWidget {
  const AdminPanel({super.key, this.title, this.trailing, required this.child});
  final String? title;
  final Widget? trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: DashCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (title != null || trailing != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(children: [
                  Expanded(
                      child: Semantics(
                          container: true,
                          header: true,
                          child: Text(title ?? '', style: AppTypography.sectionHeading.copyWith(fontSize: 16, color: context.palette.text)))),
                  if (trailing != null) trailing!,
                ]),
              ),
            child,
          ]),
        ),
      );
}

class AdminStat {
  const AdminStat(this.label, this.value, {this.hint, this.icon, this.warn = false, this.onTap});
  final String label;

  /// Null while it loads.
  final String? value;
  final String? hint;
  final IconData? icon;
  final bool warn;
  final VoidCallback? onTap;
}

/// Number cards: two beside each other on a phone, four on a computer.
class AdminStats extends StatelessWidget {
  const AdminStats(this.stats, {super.key});
  final List<AdminStat> stats;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AdminGrid(
      columns: (w) => w >= 860 ? 4 : 2,
      children: [
        for (final s in stats)
          Semantics(container: true, child: DashCard(
            onTap: s.onTap,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(s.label, style: AppTypography.caption.copyWith(color: p.textSecondary))),
                if (s.icon != null) Icon(s.icon, size: 16, color: p.textMuted),
              ]),
              const SizedBox(height: 8),
              if (s.value == null)
                const RepsiSkeleton(width: 80, height: 28)
              else
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(s.value!,
                      style: AppTypography.heading.copyWith(
                          fontSize: 24, color: s.warn ? p.error : p.text, fontFeatures: const [FontFeature.tabularFigures()])),
                ),
              if (s.hint != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(s.value == null ? ' ' : s.hint!, style: AppTypography.caption.copyWith(color: p.textMuted)),
                ),
            ]),
          )),
      ],
    );
  }
}

/// Equal columns with rows as tall as their tallest card.
class AdminGrid extends StatelessWidget {
  const AdminGrid({super.key, required this.columns, required this.children, this.gap = 12});
  final int Function(double width) columns;
  final List<Widget> children;
  final double gap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final n = columns(box.maxWidth);
        return Column(children: [
          for (var i = 0; i < children.length; i += n)
            Padding(
              padding: EdgeInsets.only(bottom: i + n < children.length ? gap : 0),
              child: IntrinsicHeight(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (var c = 0; c < n; c++) ...[
                    if (c > 0) SizedBox(width: gap),
                    Expanded(child: i + c < children.length ? children[i + c] : const SizedBox()),
                  ],
                ]),
              ),
            ),
        ]);
      });
}

/// Cards in two columns where there is room, otherwise one under the other. Charts live here, so
/// heights are their own.
class AdminSplit extends StatelessWidget {
  const AdminSplit({super.key, required this.left, required this.right, this.leftFlex = 1, this.rightFlex = 1, this.from = 820});
  final List<Widget> left;
  final List<Widget> right;
  final int leftFlex;
  final int rightFlex;
  final double from;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        Widget column(List<Widget> items) => Column(children: [
              for (var i = 0; i < items.length; i++) Padding(padding: EdgeInsets.only(top: i == 0 ? 0 : 16), child: items[i]),
            ]);
        if (box.maxWidth < from) return column([...left, ...right]);
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: leftFlex, child: column(left)),
          const SizedBox(width: 16),
          Expanded(flex: rightFlex, child: column(right)),
        ]);
      });
}

RepsiBadgeVariant statusTone(Object? status) {
  final v = '${status ?? ''}'.toLowerCase();
  const good = {'active', 'sent', 'success', 'approved', 'completed', 'resolved', 'healthy', 'ok', 'operational', 'configured', 'paid', 'verified', 'published', 'live'};
  const waiting = {
    'pending', 'trialing', 'trial', 'scheduled', 'sending', 'queued', 'in_progress', 'open', 'grace_period', 'waiting_on_customer', 'draft', 'medium', 'normal', 'warning', 'degraded', 'not_configured', 'past_due', 'new' //
  };
  const bad = {
    'failed', 'bounced', 'blocked', 'rejected', 'expired', 'cancelled', 'canceled', 'deleted', 'suspended', 'denied', 'high', 'urgent', 'down', 'alert', 'completed_with_errors', 'critical' //
  };
  if (good.contains(v)) return RepsiBadgeVariant.success;
  if (waiting.contains(v)) return RepsiBadgeVariant.warning;
  if (bad.contains(v)) return RepsiBadgeVariant.error;
  if (v.startsWith('skipped')) return RepsiBadgeVariant.info;
  return RepsiBadgeVariant.neutral;
}

class AdminBadge extends StatelessWidget {
  const AdminBadge(this.label, {super.key, this.tone = RepsiBadgeVariant.neutral});
  AdminBadge.status(Object? status, {super.key})
      : label = words(status ?? 'unknown'),
        tone = statusTone(status);
  final String label;
  final RepsiBadgeVariant tone;
  @override
  Widget build(BuildContext context) => RepsiBadge(label: label, variant: tone, showDot: false);
}

/// Label and value pairs.
class AdminRows extends StatelessWidget {
  const AdminRows(this.rows, {super.key});

  /// The value is text or a widget.
  final List<(String label, Object value)> rows;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(children: [
      for (final (i, (label, value)) in rows.indexed)
        Container(
          constraints: const BoxConstraints(minHeight: 38),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(border: i == 0 ? null : Border(top: BorderSide(color: p.borderLight))),
          child: Semantics(container: true, child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 5, child: Text(label, style: AppTypography.bodySecondary.copyWith(color: p.textSecondary))),
            const SizedBox(width: 16),
            Expanded(
              flex: 6,
              child: value is Widget
                  ? Align(alignment: Alignment.centerRight, child: value)
                  : Text('$value',
                      textAlign: TextAlign.right,
                      style: AppTypography.bodySecondary
                          .copyWith(color: p.text, fontWeight: FontWeight.w600, fontFeatures: const [FontFeature.tabularFigures()])),
            ),
          ])),
        ),
    ]);
  }
}

class AdminNote extends StatelessWidget {
  const AdminNote(this.text, {super.key, this.top = 12});
  final String text;
  final double top;
  @override
  Widget build(BuildContext context) =>
      Padding(padding: EdgeInsets.only(top: top), child: Text(text, style: AppTypography.caption.copyWith(color: context.palette.textMuted)));
}

class AdminText extends StatelessWidget {
  const AdminText(this.text, {super.key, this.bold = false, this.muted = false, this.small = false, this.lines});
  final String text;
  final bool bold;
  final bool muted;
  final bool small;
  final int? lines;
  @override
  Widget build(BuildContext context) => Text(
        text,
        maxLines: lines,
        overflow: lines == null ? null : TextOverflow.ellipsis,
        style: (small ? AppTypography.caption : AppTypography.bodySecondary).copyWith(
            color: muted ? context.palette.textMuted : context.palette.text, fontWeight: bold ? FontWeight.w600 : FontWeight.w400),
      );
}

/// A name with a smaller line under it, used in lists.
class AdminTwoLines extends StatelessWidget {
  const AdminTwoLines(this.title, this.subtitle, {super.key});
  final String title;
  final String? subtitle;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        AdminText(title, bold: true, lines: 2),
        if ((subtitle ?? '').isNotEmpty) AdminText(subtitle!, small: true, muted: true, lines: 2),
      ]);
}

/// A warning or a fact that matters, in its own box.
class AdminBanner extends StatelessWidget {
  const AdminBanner(this.title, {super.key, this.detail, this.error = false});
  final String title;
  final String? detail;
  final bool error;
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = error ? p.error : p.warning;
    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: error ? p.errorSoft : p.warningSoft, borderRadius: BorderRadius.circular(AppSpacing.radiusCard), border: Border.all(color: color)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(LucideIcons.triangleAlert, size: 18, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              AdminText(title, bold: true),
              if ((detail ?? '').isNotEmpty) AdminText(detail!),
            ]),
          ),
        ]),
      ),
    );
  }
}

// ─── Loading, errors, nothing here ─────────────────────────────────────────

class AdminSkeleton extends StatelessWidget {
  const AdminSkeleton({super.key, this.rows = 5});
  final int rows;
  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Loading',
        child: Column(children: [
          for (var i = 0; i < rows; i++)
            const Padding(padding: EdgeInsets.only(bottom: 8), child: RepsiSkeleton(width: double.infinity, height: 44)),
        ]),
      );
}

class AdminFailed extends StatelessWidget {
  const AdminFailed(this.message, {super.key, this.onRetry});
  final String message;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration:
          BoxDecoration(color: p.errorSoft, borderRadius: BorderRadius.circular(AppSpacing.radiusCard), border: Border.all(color: p.error)),
      child: Column(children: [
        Icon(LucideIcons.triangleAlert, color: p.error),
        const SizedBox(height: 8),
        Text(message, textAlign: TextAlign.center, style: AppTypography.bodySecondary.copyWith(color: p.text)),
        if (onRetry != null)
          Padding(padding: const EdgeInsets.only(top: 12), child: AdminButton('Try again', icon: LucideIcons.refreshCw, onPressed: onRetry)),
      ]),
    );
  }
}

class AdminEmpty extends StatelessWidget {
  const AdminEmpty(this.title, {super.key, this.detail, this.action, this.icon = LucideIcons.inbox});
  final String title;
  final String? detail;
  final Widget? action;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 26, color: context.palette.textMuted),
            const SizedBox(height: 8),
            Text(title, textAlign: TextAlign.center, style: AppTypography.bodySecondary.copyWith(fontWeight: FontWeight.w600, color: context.palette.text)),
            if (detail != null)
              Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(detail!, textAlign: TextAlign.center, style: AppTypography.caption.copyWith(color: context.palette.textSecondary))),
            if (action != null) Padding(padding: const EdgeInsets.only(top: 12), child: action),
          ]),
        ),
      );
}

/// Shows what a query loaded, or that it is loading, or why it failed. Older data stays, dimmed, while
/// it loads again.
class AdminResult<T> extends StatelessWidget {
  const AdminResult(this.query, this.builder, {super.key, this.rows = 5});
  final AdminQuery<T> query;
  final Widget Function(T data) builder;
  final int rows;
  @override
  Widget build(BuildContext context) {
    if (query.error != null) return AdminFailed(query.error!, onRetry: query.reload);
    final data = query.data;
    if (data == null) return AdminSkeleton(rows: rows);
    return AnimatedOpacity(duration: const Duration(milliseconds: 150), opacity: query.loading ? 0.6 : 1, child: builder(data));
  }
}

// ─── Lists ─────────────────────────────────────────────────────────────────

enum AdminCell { title, text, status, actions }

class AdminColumn {
  const AdminColumn(this.label, this.cell, {this.flex = 2, this.width, this.numeric = false, this.from = 0, this.kind = AdminCell.text});
  final String label;

  /// Returns text or a widget.
  final Object? Function(Json row) cell;
  final int flex;
  final double? width;
  final bool numeric;

  /// Left out of the table when the page is narrower than this. Phones show every column in the card.
  final double from;
  final AdminCell kind;
}

/// A table on computers and tablets, cards on phones, from the same columns.
class AdminTable extends StatelessWidget {
  const AdminTable({
    super.key,
    required this.columns,
    required this.rows,
    this.loading = false,
    this.error,
    this.onRetry,
    this.empty = 'Nothing here yet',
    this.emptyDetail,
    this.onTap,
    this.selected,
    this.onSelect,
    this.idKey = 'id',
    this.total,
    this.limit = 25,
    this.offset = 0,
    this.onOffset,
  });

  /// From a query that loads a plain list.
  AdminTable.of(AdminQuery<List<Json>> q,
      {super.key, required this.columns, this.empty = 'Nothing here yet', this.emptyDetail, this.onTap, this.idKey = 'id', this.selected, this.onSelect})
      : rows = q.data,
        loading = q.loading,
        error = q.error,
        onRetry = q.reload,
        total = null,
        limit = 25,
        offset = 0,
        onOffset = null;

  /// From a query that loads a page of a longer list.
  AdminTable.paged(AdminQuery<AdminPageOf> q,
      {super.key,
      required this.columns,
      required this.limit,
      required this.offset,
      required this.onOffset,
      this.empty = 'Nothing here yet',
      this.emptyDetail,
      this.onTap,
      this.idKey = 'id',
      this.selected,
      this.onSelect})
      : rows = q.data?.rows,
        loading = q.loading,
        error = q.error,
        onRetry = q.reload,
        total = q.data?.total;

  final List<AdminColumn> columns;
  final List<Json>? rows;
  final bool loading;
  final String? error;
  final VoidCallback? onRetry;
  final String empty;
  final String? emptyDetail;
  final void Function(Json row)? onTap;
  final Set<String>? selected;
  final ValueChanged<Set<String>>? onSelect;
  final String idKey;
  final int? total;
  final int limit;
  final int offset;
  final ValueChanged<int>? onOffset;

  Widget _show(Object? v) => v is Widget ? v : Text(or(v), maxLines: 3, overflow: TextOverflow.ellipsis);

  @override
  Widget build(BuildContext context) {
    if (error != null) return AdminFailed(error!, onRetry: onRetry);
    if (rows == null) return const AdminSkeleton(rows: 6);
    if (rows!.isEmpty && !loading) {
      return DashCard(child: SizedBox(width: double.infinity, child: AdminEmpty(empty, detail: emptyDetail)));
    }
    return LayoutBuilder(builder: (context, box) {
      final body = box.maxWidth < 620
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (loading) const LinearProgressIndicator(minHeight: 2),
              for (final r in rows!) Padding(padding: const EdgeInsets.only(bottom: 10), child: _card(context, r)),
            ])
          : RepsiDataTable<Json>(
              columns: [
                for (final c in columns)
                  if (box.maxWidth >= c.from)
                    RepsiColumn<Json>(
                        label: c.label,
                        flex: c.kind == AdminCell.title ? c.flex + 1 : c.flex,
                        fixedWidth: c.width,
                        numeric: c.numeric,
                        cell: (_, r) => Padding(
                            padding: const EdgeInsets.only(right: 12),
                            child: c.kind == AdminCell.actions ? Align(alignment: Alignment.centerRight, child: _show(c.cell(r) ?? const SizedBox())) : _show(c.cell(r)))),
              ],
              rows: rows!,
              rowId: (r) => '${r[idKey]}',
              loading: loading,
              selected: selected ?? const {},
              onSelectionChanged: onSelect,
              onRowTap: onTap,
            );
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [body, if (total != null) _pager(context)]);
    });
  }

  Widget _card(BuildContext context, Json r) {
    final p = context.palette;
    Widget? of(AdminCell kind) {
      for (final c in columns) {
        if (c.kind == kind) {
          final v = c.cell(r);
          return v == null || v == '' ? null : _show(v);
        }
      }
      return null;
    }

    final id = '${r[idKey]}';
    final status = of(AdminCell.status);
    var actions = of(AdminCell.actions);
    // A lone menu sits beside the title instead of on a row of its own.
    final menu = actions is AdminMenu ? actions : null;
    if (menu != null) actions = null;
    final facts = [
      for (final c in columns)
        if (c.kind == AdminCell.text) (c, c.cell(r)),
    ].where((e) => e.$2 is Widget || or(e.$2) != none);
    return DashCard(
      onTap: onTap == null ? null : () => onTap!(r),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (onSelect != null)
            SizedBox(
              width: 36,
              height: 28,
              child: Checkbox(
                value: selected!.contains(id),
                onChanged: (v) => onSelect!(v == true ? {...selected!, id} : ({...selected!}..remove(id))),
              ),
            ),
          Expanded(
              child: DefaultTextStyle.merge(
                  style: AppTypography.body.copyWith(fontWeight: FontWeight.w600, color: p.text), child: of(AdminCell.title) ?? const SizedBox())),
          if (status != null) Padding(padding: const EdgeInsets.only(left: 8), child: status),
          if (menu != null) SizedBox(width: 40, height: 36, child: OverflowBox(maxWidth: 48, maxHeight: 48, alignment: Alignment.topCenter, child: menu)),
        ]),
        for (final (c, v) in facts)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 112, child: Text(c.label, style: AppTypography.caption.copyWith(color: p.textMuted))),
              const SizedBox(width: 8),
              Expanded(child: Align(
                      alignment: Alignment.centerLeft,
                      child: DefaultTextStyle.merge(style: AppTypography.bodySecondary.copyWith(color: p.text), child: _show(v)))),
            ]),
          ),
        if (actions != null) Padding(padding: const EdgeInsets.only(top: 10), child: Align(alignment: Alignment.centerRight, child: actions)),
      ]),
    );
  }

  Widget _pager(BuildContext context) {
    final p = context.palette;
    final count = total!;
    final style = AppTypography.caption.copyWith(color: p.textSecondary);
    if (count <= limit || onOffset == null) {
      return Padding(padding: const EdgeInsets.only(top: 10), child: Text('${fmtNum(count)} ${count == 1 ? 'result' : 'results'}', style: style));
    }
    final page = offset ~/ limit + 1;
    final pages = (count / limit).ceil();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(children: [
        Expanded(child: Text('${fmtNum(offset + 1)}–${fmtNum((offset + limit).clamp(0, count))} of ${fmtNum(count)}', style: style)),
        IconButton(
            tooltip: 'Previous page',
            onPressed: page > 1 ? () => onOffset!(offset - limit) : null,
            icon: const Icon(LucideIcons.chevronLeft, size: 18)),
        Text('$page / $pages', style: style),
        IconButton(
            tooltip: 'Next page',
            onPressed: page < pages ? () => onOffset!(offset + limit) : null,
            icon: const Icon(LucideIcons.chevronRight, size: 18)),
      ]),
    );
  }
}

// ─── Filters ───────────────────────────────────────────────────────────────

class AdminTabs extends StatelessWidget {
  const AdminTabs({super.key, required this.tabs, required this.value, required this.onChanged});
  final List<(String id, String label, int? badge)> tabs;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      width: double.infinity,
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.border))),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final (id, label, badge) in tabs)
            Semantics(
              selected: id == value,
              button: true,
              child: InkWell(
                onTap: () => onChanged(id),
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(width: 2, color: id == value ? AppColors.primary : Colors.transparent))),
                  child: Row(children: [
                    Text(label,
                        style: AppTypography.bodySecondary
                            .copyWith(color: id == value ? p.text : p.textSecondary, fontWeight: id == value ? FontWeight.w700 : FontWeight.w500)),
                    if ((badge ?? 0) > 0) Padding(padding: const EdgeInsets.only(left: 6), child: AdminBadge(fmtNum(badge))),
                  ]),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

/// A row of filters that wraps on small screens.
class AdminFilters extends StatelessWidget {
  const AdminFilters(this.children, {super.key});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Wrap(spacing: 10, runSpacing: 14, crossAxisAlignment: WrapCrossAlignment.center, children: children),
      );
}

InputDecoration adminInput(BuildContext context, {String? label, String? hint, String? helper, Widget? prefix, Widget? suffix}) => InputDecoration(
      labelText: label,
      hintText: hint,
      helperText: helper,
      helperMaxLines: 4,
      prefixIcon: prefix,
      suffixIcon: suffix,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    );

/// Search box that waits until typing stops.
class AdminSearchBox extends StatefulWidget {
  const AdminSearchBox({super.key, required this.hint, required this.onChanged, this.initial = ''});
  final String hint;
  final String initial;
  final ValueChanged<String> onChanged;
  @override
  State<AdminSearchBox> createState() => _AdminSearchBoxState();
}

class _AdminSearchBoxState extends State<AdminSearchBox> {
  late final _text = TextEditingController(text: widget.initial);
  Timer? _wait;

  void _typed(String v) {
    _wait?.cancel();
    _wait = Timer(const Duration(milliseconds: 300), () => widget.onChanged(v.trim()));
    setState(() {});
  }

  @override
  void dispose() {
    _wait?.cancel();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: BoxConstraints(maxWidth: context.isMobile ? double.infinity : 320),
        child: TextField(
          controller: _text,
          onChanged: _typed,
          style: AppTypography.bodySecondary.copyWith(color: context.palette.text),
          decoration: adminInput(
            context,
            hint: widget.hint,
            prefix: const Icon(LucideIcons.search, size: 18),
            suffix: _text.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear',
                    icon: const Icon(LucideIcons.x, size: 16),
                    onPressed: () {
                      _text.clear();
                      _typed('');
                    }),
          ),
        ),
      );
}

class AdminSelect extends StatelessWidget {
  const AdminSelect({super.key, required this.label, required this.value, required this.options, required this.onChanged, this.width = 176});
  final String label;
  final String value;
  final Map<String, String> options;
  final ValueChanged<String> onChanged;
  final double width;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: context.isMobile ? (MediaQuery.sizeOf(context).width - 42) / 2 : width,
        child: DropdownButtonFormField<String>(
          key: ValueKey('$label$value'),
          initialValue: options.containsKey(value) ? value : options.keys.first,
          isExpanded: true,
          decoration: adminInput(context, label: label),
          style: AppTypography.bodySecondary.copyWith(color: context.palette.text),
          items: [for (final e in options.entries) DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis))],
          onChanged: (v) => onChanged(v ?? ''),
        ),
      );
}

/// A few choices, all visible.
class AdminChoices extends StatelessWidget {
  const AdminChoices({super.key, required this.value, required this.options, required this.onChanged});
  final String value;
  final Map<String, String> options;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) => Wrap(spacing: 6, runSpacing: 6, children: [
        for (final e in options.entries)
          ChoiceChip(
            label: Text(e.value),
            selected: e.key == value,
            showCheckmark: false,
            onSelected: (_) => onChanged(e.key),
          ),
      ]);
}

/// The dates a page is about: 7, 30 or 90 days, or any two dates.
class AdminDateRange extends StatelessWidget {
  const AdminDateRange({super.key, required this.start, required this.end, required this.onChanged});
  final String start;
  final String end;
  final void Function(String start, String end) onChanged;

  @override
  Widget build(BuildContext context) {
    final days = DateTime.parse(end).difference(DateTime.parse(start)).inDays + 1;
    final today = end == isoDaysAgo(0);
    String short(String d) => DateFormat('d MMM').format(DateTime.parse(d));
    final preset = today && const {7, 30, 90}.contains(days);
    return Wrap(spacing: 6, runSpacing: 6, children: [
      for (final n in const [7, 30, 90])
        ChoiceChip(label: Text('$n days'), showCheckmark: false, selected: today && days == n, onSelected: (_) => onChanged(isoDaysAgo(n - 1), isoDaysAgo(0))),
      ChoiceChip(
        avatar: const Icon(LucideIcons.calendarDays, size: 16),
        label: Text(preset ? 'Choose dates' : '${short(start)} – ${short(end)}'),
        showCheckmark: false,
        selected: !preset,
        onSelected: (_) async {
          final picked = await showDateRangePicker(
            context: context,
            firstDate: DateTime(2024),
            lastDate: DateTime.parse(isoDaysAgo(0)),
            initialDateRange: DateTimeRange(start: DateTime.parse(start), end: DateTime.parse(end)),
            builder: (context, child) =>
                Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 460, maxHeight: 640), child: child)),
          );
          if (picked != null) onChanged(isoDay(picked.start), isoDay(picked.end));
        },
      ),
    ]);
  }
}
