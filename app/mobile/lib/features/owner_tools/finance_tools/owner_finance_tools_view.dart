import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../shared/widgets/repsi_bottom_sheet.dart';
import '../../../shared/widgets/repsi_button.dart';
import '../../../shared/widgets/repsi_empty_state.dart';
import '../../../shared/widgets/repsi_error_state.dart';
import '../../../shared/widgets/repsi_skeleton.dart';
import '../../../shared/widgets/repsi_text_field.dart';
import '../../gym_admin/data/member_sections.dart';
import 'owner_finance_tools_api.dart';
import 'owner_tools_common.dart';
import '../../../shared/money.dart';

const _dayCloseMethods = ['cash', 'upi', 'card', 'netbanking', 'cheque'];
const _refundMethods = ['original_method', 'cash', 'upi', 'bank_transfer', 'card'];

String methodLabel(String m) => switch (m) {
      'cash' => 'Cash',
      'upi' => 'UPI',
      'card' => 'Card',
      'netbanking' => 'Net banking',
      'cheque' => 'Cheque',
      'bank_transfer' => 'Bank transfer',
      'original_method' => 'Same as payment',
      _ => m.isEmpty ? '—' : m[0].toUpperCase() + m.substring(1).replaceAll('_', ' '),
    };

IconData _methodIcon(String m) => switch (m) {
      'cash' => LucideIcons.banknote,
      'upi' => LucideIcons.smartphone,
      'card' => LucideIcons.creditCard,
      'netbanking' || 'bank_transfer' => LucideIcons.landmark,
      'cheque' => LucideIcons.fileText,
      _ => LucideIcons.wallet,
    };

enum _Tab { payments, dues, dayClose }

/// Receipts, refunds, outstanding dues and day-end cash close for owners (mirrors the web
/// dashboard's finance tools). Refunds are appended as their own records; the payment stays.
class OwnerFinanceToolsView extends ConsumerStatefulWidget {
  const OwnerFinanceToolsView({super.key, this.openDues = false});

  /// Open on the outstanding dues tab (e.g. from the dashboard's "owed" card).
  final bool openDues;

  @override
  ConsumerState<OwnerFinanceToolsView> createState() => _OwnerFinanceToolsViewState();
}

class _OwnerFinanceToolsViewState extends ConsumerState<OwnerFinanceToolsView> {
  late _Tab _tab = widget.openDues ? _Tab.dues : _Tab.payments;
  final _dayCloseKey = GlobalKey<_DayCloseFormState>();

  Future<void> _refresh() async {
    ref.invalidate(ownerPaymentsProvider);
    ref.invalidate(ownerDuesProvider);
    ref.invalidate(ownerDayCloseHistoryProvider);
    final pending = <Future<void>>[
      ref.read(ownerPaymentsProvider.future).then((_) {}, onError: (_) {}),
      ref.read(ownerDuesProvider.future).then((_) {}, onError: (_) {}),
      ref.read(ownerDayCloseHistoryProvider.future).then((_) {}, onError: (_) {}),
      if (_tab == _Tab.dayClose && _dayCloseKey.currentState != null) _dayCloseKey.currentState!.reload(),
    ];
    await Future.wait(pending);
  }

  @override
  Widget build(BuildContext context) {
    return OwnerToolScaffold(
      title: 'Receipts & day close',
      onRefresh: _refresh,
      children: [
        const _Overview(),
        const SizedBox(height: AppSpacing.lg),
        _TabSwitcher(value: _tab, onChanged: (t) => setState(() => _tab = t)),
        const SizedBox(height: AppSpacing.lg),
        switch (_tab) {
          _Tab.payments => const _PaymentsSection(),
          _Tab.dues => const _DuesSection(),
          _Tab.dayClose => Column(children: [
              _DayCloseForm(key: _dayCloseKey),
              const SizedBox(height: AppSpacing.xxl),
              const _HistorySection(),
            ]),
        },
      ],
    );
  }
}

// ─── Overview ─────────────────────────────────────────────────────────

class _Overview extends ConsumerWidget {
  const _Overview();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final dues = ref.watch(ownerDuesProvider);
    final history = ref.watch(ownerDayCloseHistoryProvider);
    final today = DateTime.now();
    final todayClosed = history.valueOrNull?.any((h) =>
            h.status == 'closed' && h.businessDate != null && isoDay(h.businessDate!) == isoDay(today)) ??
        false;
    final overdue = dues.valueOrNull?.items.where((d) => d.daysOverdue > 0).length;

    return OwnerPanel(
      child: Row(children: [
        Expanded(
          child: OwnerStat(
            label: 'Outstanding dues',
            value: dues.when(data: (d) => formatMoney(d.total), loading: () => '…', error: (_, __) => '—'),
            color: (dues.valueOrNull?.total ?? 0) > 0 ? p.warningDark : null,
          ),
        ),
        Expanded(
          child: OwnerStat(label: 'Overdue invoices', value: overdue == null ? '…' : formatCount(overdue)),
        ),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Today', style: AppTypography.caption.copyWith(color: p.textMuted)),
            const SizedBox(height: 4),
            history.isLoading
                ? const RepsiSkeleton(width: 64, height: 18)
                : OwnerPill(todayClosed ? 'Closed' : 'Open',
                    tone: todayClosed ? PillTone.success : PillTone.warning,
                    icon: todayClosed ? LucideIcons.lock : LucideIcons.lockOpen),
          ]),
        ),
      ]),
    );
  }
}

class _TabSwitcher extends StatelessWidget {
  const _TabSwitcher({required this.value, required this.onChanged});
  final _Tab value;
  final ValueChanged<_Tab> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget tab(_Tab t, String label, IconData icon) {
      final selected = t == value;
      return Expanded(
        child: Semantics(
          selected: selected,
          button: true,
          child: Material(
            color: selected ? p.primarySoft : Colors.transparent,
            borderRadius: BorderRadius.circular(AppSpacing.radiusDefault - 2),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppSpacing.radiusDefault - 2),
              onTap: () => onChanged(t),
              child: SizedBox(
                height: 40,
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(icon, size: 16, color: selected ? p.primaryDark : p.textSecondary),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(label,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.labelMedium.copyWith(
                            fontWeight: FontWeight.w600, color: selected ? p.primaryDark : p.textSecondary)),
                  ),
                ]),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusDefault + 2),
        border: p.cardBorder,
      ),
      child: Row(children: [
        tab(_Tab.payments, 'Payments', LucideIcons.receipt),
        tab(_Tab.dues, 'Dues', LucideIcons.handCoins),
        tab(_Tab.dayClose, 'Day close', LucideIcons.wallet),
      ]),
    );
  }
}

// ─── Payments, receipts and refunds ───────────────────────────────────

class _PaymentsSection extends ConsumerStatefulWidget {
  const _PaymentsSection();

  @override
  ConsumerState<_PaymentsSection> createState() => _PaymentsSectionState();
}

class _PaymentsSectionState extends ConsumerState<_PaymentsSection> {
  final Set<String> _downloading = {};

  Future<void> _download(PaymentRow p) async {
    setState(() => _downloading.add(p.id));
    try {
      final bytes = await ref.read(ownerFinanceToolsApiProvider).receiptPdf(p.id);
      if (!mounted) return;
      await saveAndAnnounce(context, bytes,
          fileName: '${p.receiptNumber ?? 'receipt-${p.id.substring(0, 8)}'}.pdf', mimeType: 'application/pdf');
      // The server assigns a receipt number on first download.
      if (p.receiptNumber == null) ref.invalidate(ownerPaymentsProvider);
    } catch (e) {
      if (mounted) showSnack(context, errorText(e, 'Could not download the receipt.'), error: true);
    } finally {
      if (mounted) setState(() => _downloading.remove(p.id));
    }
  }

  Future<void> _refund(PaymentRow p) async {
    final done = await RepsiBottomSheet.show<bool>(
      context: context,
      title: 'Refund ${p.receiptNumber ?? 'payment'}',
      child: _RefundForm(payment: p),
    );
    if (done == true && mounted) {
      ref.invalidate(ownerPaymentsProvider);
      ref.invalidate(ownerPaymentRefundsProvider(p.id));
      ref.invalidate(ownerDuesProvider);
      showSnack(context, 'Refund recorded. The original payment stays in history.');
    }
  }

  void _details(PaymentRow p) {
    RepsiBottomSheet.show<void>(
      context: context,
      title: formatMoney(p.amount),
      child: _PaymentDetails(
        payment: p,
        onDownload: p.isCompleted
            ? () {
                Navigator.pop(context);
                _download(p);
              }
            : null,
        onRefund: p.canRefund
            ? () {
                Navigator.pop(context);
                _refund(p);
              }
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final payments = ref.watch(ownerPaymentsProvider);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const OwnerSectionHeader('Recent payments', subtitle: 'Tap a payment for its receipt and refund history'),
      payments.when(
        loading: () => const OwnerListSkeleton(rows: 5, rowHeight: 72),
        error: (e, _) => RepsiErrorState(
          title: 'Could not load payments',
          message: errorText(e),
          onRetry: () => ref.invalidate(ownerPaymentsProvider),
        ),
        data: (rows) => rows.isEmpty
            ? const RepsiEmptyState(
                icon: LucideIcons.receipt,
                title: 'No payments yet',
                message: 'Payments you record from a member\'s profile show up here with their receipts.',
              )
            : OwnerListPanel(children: [
                for (final p in rows)
                  _PaymentTile(
                    payment: p,
                    downloading: _downloading.contains(p.id),
                    onTap: () => _details(p),
                    onDownload: p.isCompleted ? () => _download(p) : null,
                    onRefund: p.canRefund ? () => _refund(p) : null,
                  ),
              ]),
      ),
    ]);
  }
}

class _PaymentStatusPill extends StatelessWidget {
  const _PaymentStatusPill(this.p);
  final PaymentRow p;

  @override
  Widget build(BuildContext context) {
    if (p.status == 'refunded') return const OwnerPill('Refunded', tone: PillTone.error);
    if (p.refundedAmount > 0) return OwnerPill('${formatMoney(p.refundedAmount)} refunded', tone: PillTone.warning);
    return switch (p.status) {
      'success' => const OwnerPill('Paid', tone: PillTone.success),
      'pending' => const OwnerPill('Pending', tone: PillTone.warning),
      'failed' => const OwnerPill('Failed', tone: PillTone.error),
      _ => OwnerPill(methodLabel(p.status)),
    };
  }
}

class _PaymentTile extends StatelessWidget {
  const _PaymentTile({
    required this.payment,
    required this.downloading,
    required this.onTap,
    this.onDownload,
    this.onRefund,
  });

  final PaymentRow payment;
  final bool downloading;
  final VoidCallback onTap;
  final VoidCallback? onDownload;
  final VoidCallback? onRefund;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final pay = payment;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.xs, AppSpacing.md),
        child: Row(children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: p.primarySoft, borderRadius: BorderRadius.circular(AppSpacing.radiusTile)),
            child: Icon(_methodIcon(pay.method), size: 18, color: p.primaryDark),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: AppSpacing.sm, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text(formatMoney(pay.amount),
                    style: AppTypography.tabularNumber(fontSize: 16, fontWeight: FontWeight.w700, color: p.text)),
                _PaymentStatusPill(pay),
              ]),
              const SizedBox(height: 2),
              Text(
                [methodLabel(pay.method), if (pay.paidAt != null) prettyDateTime(pay.paidAt!)].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.caption.copyWith(color: p.textMuted),
              ),
              if (pay.receiptNumber != null)
                Text(pay.receiptNumber!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.caption.copyWith(color: p.textSecondary, fontWeight: FontWeight.w600)),
            ]),
          ),
          if (onDownload != null)
            downloading
                ? const Padding(
                    padding: EdgeInsets.all(14),
                    child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)))
                : IconButton(
                    tooltip: 'Download receipt ${pay.receiptNumber ?? ''}'.trim(),
                    icon: Icon(LucideIcons.download, size: 20, color: p.textSecondary),
                    onPressed: onDownload,
                  ),
          if (onRefund != null)
            IconButton(
              tooltip: 'Refund',
              icon: Icon(LucideIcons.rotateCcw, size: 20, color: p.error),
              onPressed: onRefund,
            ),
        ]),
      ),
    );
  }
}

class _PaymentDetails extends ConsumerWidget {
  const _PaymentDetails({required this.payment, this.onDownload, this.onRefund});
  final PaymentRow payment;
  final VoidCallback? onDownload;
  final VoidCallback? onRefund;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final refunds = ref.watch(ownerPaymentRefundsProvider(payment.id));
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ConfirmLine('Status', switch (payment.status) {
            'success' => 'Paid',
            'refunded' => 'Fully refunded',
            _ => methodLabel(payment.status),
          }),
          ConfirmLine('Method', methodLabel(payment.method)),
          if (payment.paidAt != null) ConfirmLine('Paid on', prettyDateTime(payment.paidAt!)),
          if (payment.receiptNumber != null) ConfirmLine('Receipt', payment.receiptNumber!),
          if ((payment.transactionRef ?? '').isNotEmpty) ConfirmLine('Reference', payment.transactionRef!),
          ConfirmLine('Refunded so far', formatMoney(payment.refundedAmount)),
          ConfirmLine('Still refundable', formatMoney(payment.refundable), emphasise: true),
          const SizedBox(height: AppSpacing.lg),
          Text('Refund history', style: AppTypography.labelLarge.copyWith(color: p.text, fontWeight: FontWeight.w700)),
          const SizedBox(height: AppSpacing.sm),
          refunds.when(
            loading: () => const OwnerListSkeleton(rows: 1, rowHeight: 48),
            error: (e, _) => OwnerInlineError(
              message: errorText(e, 'Could not load refunds.'),
              onRetry: () => ref.invalidate(ownerPaymentRefundsProvider(payment.id)),
            ),
            data: (list) => list.isEmpty
                ? Text('No refunds on this payment.', style: AppTypography.body.copyWith(color: p.textMuted))
                : Column(children: [
                    for (final r in list)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Icon(LucideIcons.rotateCcw, size: 16, color: p.error),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(r.reason, style: AppTypography.body.copyWith(color: p.text)),
                              Text(
                                [methodLabel(r.method), if (r.processedAt != null) prettyDateTime(r.processedAt!)]
                                    .join(' · '),
                                style: AppTypography.caption.copyWith(color: p.textMuted),
                              ),
                            ]),
                          ),
                          Text('−${formatMoney(r.amount)}',
                              style: AppTypography.tabularNumber(fontSize: 14, color: p.errorDark)),
                        ]),
                      ),
                  ]),
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(children: [
            if (onDownload != null)
              Expanded(
                child: RepsiButton(
                  text: 'Receipt',
                  variant: RepsiButtonVariant.outline,
                  leadingIcon: Icon(LucideIcons.download, size: 18, color: p.text),
                  onPressed: onDownload,
                ),
              ),
            if (onDownload != null && onRefund != null) const SizedBox(width: AppSpacing.md),
            if (onRefund != null)
              Expanded(
                child: RepsiButton(
                  text: 'Refund',
                  variant: RepsiButtonVariant.destructive,
                  leadingIcon: const Icon(LucideIcons.rotateCcw, size: 18, color: Colors.white),
                  onPressed: onRefund,
                ),
              ),
          ]),
        ]),
      ),
    );
  }
}

class _RefundForm extends ConsumerStatefulWidget {
  const _RefundForm({required this.payment});
  final PaymentRow payment;

  @override
  ConsumerState<_RefundForm> createState() => _RefundFormState();
}

class _RefundFormState extends ConsumerState<_RefundForm> {
  final _form = GlobalKey<FormState>();
  late final _amount = TextEditingController(text: _plain(widget.payment.refundable));
  final _reason = TextEditingController();
  final _reference = TextEditingController();
  String _method = 'original_method';
  bool _saving = false;
  String? _error;

  static String _plain(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  @override
  void dispose() {
    _amount.dispose();
    _reason.dispose();
    _reference.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final amount = double.parse(_amount.text.trim());
    final pay = widget.payment;
    final ok = await confirmOwnerAction(
      context,
      title: 'Record this refund?',
      destructive: true,
      confirmLabel: 'Refund ${formatMoney(amount)}',
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ConfirmLine('Payment', formatMoney(pay.amount)),
        ConfirmLine('Paid back by', _method == 'original_method' ? methodLabel(pay.method) : methodLabel(_method)),
        ConfirmLine('Refund', formatMoney(amount), emphasise: true),
        const SizedBox(height: AppSpacing.md),
        Text(
          'The refund is added as a new record and the member is notified. It can\'t be undone from the app.',
          style: AppTypography.bodySmall.copyWith(color: context.palette.textSecondary),
        ),
      ]),
    );
    if (!ok || !mounted) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(ownerFinanceToolsApiProvider).refund(pay.id,
          amount: amount, reason: _reason.text.trim(), method: _method, reference: _reference.text.trim());
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = errorText(e, 'Could not record the refund.');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final refundable = widget.payment.refundable;
    return SingleChildScrollView(
      child: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          if (_error != null) SheetError(_error!),
          Text('Up to ${formatMoney(refundable)} can be refunded.',
              style: AppTypography.body.copyWith(color: p.textSecondary)),
          const SizedBox(height: AppSpacing.md),
          RepsiTextField(
            label: 'Amount',
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
            prefixIcon: const Icon(LucideIcons.wallet, size: 18),
            textInputAction: TextInputAction.next,
            validator: (v) {
              final n = double.tryParse((v ?? '').trim());
              if (n == null || n <= 0) return 'Enter an amount above zero';
              if (n > refundable + 0.004) return 'At most ${formatMoney(refundable)}';
              return null;
            },
          ),
          const SizedBox(height: AppSpacing.md),
          const FieldLabel('Paid back by'),
          Wrap(spacing: AppSpacing.sm, runSpacing: AppSpacing.sm, children: [
            for (final m in _refundMethods)
              ChoiceChip(
                label: Text(methodLabel(m)),
                selected: _method == m,
                onSelected: (_) => setState(() => _method = m),
              ),
          ]),
          const SizedBox(height: AppSpacing.md),
          RepsiTextField(
            label: 'Reason',
            hintText: 'e.g. Membership cancelled in first week',
            controller: _reason,
            maxLines: 2,
            textCapitalization: TextCapitalization.sentences,
            validator: (v) => (v ?? '').trim().length < 3 ? 'Add a short reason (3+ characters)' : null,
          ),
          const SizedBox(height: AppSpacing.md),
          RepsiTextField(
            label: 'Reference (optional)',
            hintText: 'UPI or bank reference',
            controller: _reference,
            validator: (v) => (v ?? '').trim().length > 100 ? 'Keep it under 100 characters' : null,
          ),
          const SizedBox(height: AppSpacing.lg),
          RepsiButton(
            text: 'Record refund',
            variant: RepsiButtonVariant.destructive,
            isFullWidth: true,
            isLoading: _saving,
            onPressed: _saving ? null : _submit,
          ),
        ]),
      ),
    );
  }
}

// ─── Dues ─────────────────────────────────────────────────────────────

class _DuesSection extends ConsumerStatefulWidget {
  const _DuesSection();

  @override
  ConsumerState<_DuesSection> createState() => _DuesSectionState();
}

class _DuesSectionState extends ConsumerState<_DuesSection> {
  /// Dues and reminders for one section at a time; null = every section.
  String? _section;

  Future<void> _remindAll(BuildContext context, WidgetRef ref, int count, String? sectionLabel) async {
    final ok = await confirmOwnerAction(
      context,
      title: sectionLabel == null ? 'Remind everyone who owes?' : 'Remind $sectionLabel?',
      content: Text('A payment reminder goes to $count unpaid invoice${count == 1 ? '' : 's'}'
          '${sectionLabel == null ? '' : ' in $sectionLabel'} in the app, by email, '
          'and on WhatsApp where it is set up. Each member gets at most one a day.'),
      confirmLabel: 'Send reminders',
    );
    if (!ok || !context.mounted) return;
    try {
      final r = await ref.read(ownerFinanceToolsApiProvider).remindDues(section: _section);
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Reminders sent'),
          content: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(r.summary),
              if (r.notes.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                Text('Not every channel reached:', style: AppTypography.body.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                for (final n in r.notes) Padding(padding: const EdgeInsets.only(top: 4), child: Text('• $n')),
              ],
            ]),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
        ),
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorText(e))));
      }
    }
  }

  Future<void> _sendTest(BuildContext context, WidgetRef ref) async {
    try {
      final t = await ref.read(ownerFinanceToolsApiProvider).testReminder();
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Test sent to you'),
          content: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('It is in your notifications. Members see:', style: AppTypography.caption),
            const SizedBox(height: AppSpacing.sm),
            Text(t.subject, style: AppTypography.body.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text(t.body),
            const SizedBox(height: AppSpacing.md),
            Text(t.whatsappReady ? 'WhatsApp: ready (${t.whatsappHow})' : 'WhatsApp: ${t.whatsappHow}'),
          ]),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
        ),
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorText(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final dues = ref.watch(ownerDuesProvider);
    final sections = (ref.watch(memberSectionsProvider).valueOrNull ?? MemberSection.builtins)
        .where((s) => !s.feeExempt)
        .toList();
    return dues.when(
      loading: () => const OwnerListSkeleton(rows: 5, rowHeight: 72),
      error: (e, _) => RepsiErrorState(
        title: 'Could not load dues',
        message: errorText(e),
        onRetry: () => ref.invalidate(ownerDuesProvider),
      ),
      data: (d) {
        final owing = {for (final i in d.items) i.memberCategory};
        final section = owing.contains(_section) ? _section : null;
        final items = [...d.items.where((i) => section == null || i.memberCategory == section)]
          ..sort((a, b) => b.daysOverdue.compareTo(a.daysOverdue));
        final shownTotal = section == null ? d.total : items.fold<double>(0, (s, i) => s + i.balance);
        final sectionLabel = section == null ? null : MemberSection.labelFor(section, sections);
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          OwnerSectionHeader('Outstanding dues', subtitle: '${formatCount(items.length)} unpaid invoices',
              trailing: Text(formatMoney(shownTotal),
                  style: AppTypography.tabularNumber(fontSize: 17, fontWeight: FontWeight.w700, color: p.text))),
          // Only sections that owe something are worth filtering by.
          if (owing.length > 1) ...[
            Wrap(spacing: AppSpacing.sm, runSpacing: AppSpacing.sm, children: [
              ChoiceChip(label: const Text('All sections'), selected: section == null, onSelected: (_) => setState(() => _section = null)),
              for (final key in owing)
                ChoiceChip(
                  label: Text(MemberSection.labelFor(key, sections)),
                  selected: section == key,
                  onSelected: (_) => setState(() => _section = key),
                ),
            ]),
            const SizedBox(height: AppSpacing.md),
          ],
          if (d.byAge.isNotEmpty && section == null) ...[
            Wrap(spacing: AppSpacing.sm, runSpacing: AppSpacing.sm, children: [
              for (final e in d.byAge.entries)
                OwnerPill('${e.key.replaceAll('_', ' ')} · ${formatMoney(e.value)}', tone: PillTone.neutral),
            ]),
            const SizedBox(height: AppSpacing.md),
          ],
          Wrap(spacing: AppSpacing.sm, runSpacing: AppSpacing.sm, children: [
            if (items.isNotEmpty)
              FilledButton.icon(
                onPressed: () => _remindAll(context, ref, items.length, sectionLabel),
                icon: const Icon(LucideIcons.bellRing, size: 16),
                label: Text(sectionLabel == null ? 'Remind everyone' : 'Remind $sectionLabel'),
              ),
            OutlinedButton(onPressed: () => _sendTest(context, ref), child: const Text('Send me a test')),
          ]),
          const SizedBox(height: AppSpacing.md),
          if (items.isEmpty)
            const RepsiEmptyState(
              icon: LucideIcons.circleCheck,
              title: 'No outstanding dues',
              message: 'Every invoice is fully paid. Nice.',
            )
          else
            OwnerListPanel(children: [
              for (final due in items)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(due.memberName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.body.copyWith(fontWeight: FontWeight.w600, color: p.text)),
                        Text(
                          [due.invoiceNumber, if ((due.phone ?? '').isNotEmpty) due.phone!].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.caption.copyWith(color: p.textMuted),
                        ),
                      ]),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text(formatMoney(due.balance),
                          style: AppTypography.tabularNumber(fontSize: 15, fontWeight: FontWeight.w700, color: p.text)),
                      const SizedBox(height: 4),
                      OwnerPill(
                        due.daysOverdue == 0 ? 'Not yet due' : '${due.daysOverdue} days overdue',
                        tone: due.daysOverdue > 30
                            ? PillTone.error
                            : due.daysOverdue > 0
                                ? PillTone.warning
                                : PillTone.neutral,
                      ),
                    ]),
                  ]),
                ),
            ]),
        ]);
      },
    );
  }
}

// ─── Day close ────────────────────────────────────────────────────────

class _DayCloseForm extends ConsumerStatefulWidget {
  const _DayCloseForm({super.key});

  @override
  ConsumerState<_DayCloseForm> createState() => _DayCloseFormState();
}

class _DayCloseFormState extends ConsumerState<_DayCloseForm> {
  DateTime _day = DateUtils.dateOnly(DateTime.now());
  Map<String, double>? _expected;
  final Map<String, TextEditingController> _counted = {};
  final _notes = TextEditingController();
  final _form = GlobalKey<FormState>();
  String? _loadError;
  bool _saving = false;
  int _loadToken = 0;

  @override
  void initState() {
    super.initState();
    reload();
  }

  @override
  void dispose() {
    for (final c in _counted.values) {
      c.dispose();
    }
    _notes.dispose();
    super.dispose();
  }

  Future<void> reload() async {
    final token = ++_loadToken;
    setState(() {
      _expected = null;
      _loadError = null;
    });
    try {
      final r = await ref.read(ownerFinanceToolsApiProvider).expected(_day);
      if (!mounted || token != _loadToken) return;
      final keys = <String>[
        ..._dayCloseMethods.where((m) => m == 'cash' || r.expected.containsKey(m)),
        ...r.expected.keys.where((k) => !_dayCloseMethods.contains(k)),
      ];
      for (final c in _counted.values) {
        c.dispose();
      }
      _counted
        ..clear()
        ..addAll({for (final k in keys) k: TextEditingController(text: _plain(r.expected[k] ?? 0))});
      setState(() => _expected = r.expected);
    } catch (e) {
      if (mounted && token == _loadToken) setState(() => _loadError = errorText(e, 'Could not load the day\'s collections.'));
    }
  }

  static String _plain(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  double _countedFor(String k) => double.tryParse(_counted[k]?.text.trim() ?? '') ?? 0;

  Future<void> _close() async {
    if (!_form.currentState!.validate()) return;
    final expected = _expected ?? const {};
    final counted = {for (final k in _counted.keys) k: _countedFor(k)};
    final totalExpected = expected.values.fold<double>(0, (a, b) => a + b);
    final totalCounted = counted.values.fold<double>(0, (a, b) => a + b);
    final variance = totalCounted - totalExpected;
    final ok = await confirmOwnerAction(
      context,
      title: 'Close ${prettyDay(_day)}?',
      confirmLabel: 'Close day',
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final k in counted.keys) ConfirmLine('${methodLabel(k)} counted', formatMoney(counted[k]!)),
        const Divider(),
        ConfirmLine('System expected', formatMoney(totalExpected)),
        ConfirmLine('You counted', formatMoney(totalCounted), emphasise: true),
        ConfirmLine('Variance', variance.abs() < 0.005 ? 'Balanced' : _signed(variance)),
        const SizedBox(height: AppSpacing.md),
        Text(
          'The count is locked once the day is closed. To change it later, reopen the day.',
          style: AppTypography.bodySmall.copyWith(color: context.palette.textSecondary),
        ),
      ]),
    );
    if (!ok || !mounted) return;
    setState(() => _saving = true);
    try {
      await ref.read(ownerFinanceToolsApiProvider).closeDay(_day, counted, notes: _notes.text.trim());
      if (!mounted) return;
      _notes.clear();
      ref.invalidate(ownerDayCloseHistoryProvider);
      showSnack(context, '${prettyDay(_day)} closed.');
    } catch (e) {
      if (mounted) showSnack(context, errorText(e, 'Could not close the day.'), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _reopen() async {
    final day = _day;
    final reason = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Reopen ${prettyDay(day)}?'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('You can then count and close it again. The first count stays in the history.',
              style: AppTypography.bodySmall.copyWith(color: ctx.palette.textSecondary)),
          const SizedBox(height: AppSpacing.lg),
          TextField(
            controller: reason,
            autofocus: true,
            maxLength: 500,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Reason', counterText: ''),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: reason,
            builder: (_, v, __) => FilledButton(
              onPressed: v.text.trim().length >= 3 ? () => Navigator.pop(ctx, true) : null,
              child: const Text('Reopen'),
            ),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _saving = true);
    try {
      await ref.read(ownerFinanceToolsApiProvider).reopenDay(day, reason.text.trim());
      if (!mounted) return;
      ref.invalidate(ownerDayCloseHistoryProvider);
      showSnack(context, '${prettyDay(day)} reopened.');
    } catch (e) {
      if (mounted) showSnack(context, errorText(e, 'Could not reopen the day.'), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final history = ref.watch(ownerDayCloseHistoryProvider).valueOrNull ?? const [];
    final alreadyClosed =
        history.any((h) => h.status == 'closed' && h.businessDate != null && isoDay(h.businessDate!) == isoDay(_day));
    final expected = _expected;

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const OwnerSectionHeader('Close the day', subtitle: 'Count the cash drawer and UPI, then lock the day'),
      OwnerPanel(
        child: Form(
          key: _form,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            DateField(
              label: 'Business day',
              value: _day,
              lastDate: DateUtils.dateOnly(DateTime.now()),
              onChanged: (d) {
                if (d == null) return;
                setState(() => _day = DateUtils.dateOnly(d));
                reload();
              },
            ),
            if (alreadyClosed) ...[
              const SizedBox(height: AppSpacing.md),
              Row(children: [
                const OwnerPill('Already closed', tone: PillTone.success, icon: LucideIcons.lock),
                const SizedBox(width: AppSpacing.sm),
                const Spacer(),
                TextButton(onPressed: _saving ? null : _reopen, child: const Text('Reopen this day')),
              ]),
            ],
            const SizedBox(height: AppSpacing.lg),
            if (_loadError != null)
              OwnerInlineError(message: _loadError!, onRetry: reload)
            else if (expected == null)
              const OwnerListSkeleton(rows: 2, rowHeight: 56)
            else
              LayoutBuilder(builder: (context, c) {
                final twoUp = c.maxWidth >= 520;
                final fields = [
                  for (final k in _counted.keys)
                    _CountField(
                      method: k,
                      controller: _counted[k]!,
                      expected: expected[k] ?? 0,
                      onChanged: () => setState(() {}),
                    ),
                ];
                if (!twoUp) {
                  return Column(children: [
                    for (final f in fields) Padding(padding: const EdgeInsets.only(bottom: AppSpacing.md), child: f),
                  ]);
                }
                return Wrap(spacing: AppSpacing.md, runSpacing: AppSpacing.md, children: [
                  for (final f in fields) SizedBox(width: (c.maxWidth - AppSpacing.md) / 2, child: f),
                ]);
              }),
            if (expected != null) ...[
              const SizedBox(height: AppSpacing.sm),
              _VarianceSummary(
                expected: expected.values.fold<double>(0, (a, b) => a + b),
                counted: _counted.keys.fold<double>(0, (a, k) => a + _countedFor(k)),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            RepsiTextField(
              label: 'Notes (optional)',
              hintText: 'e.g. ${Money.format(200)} short, given as change',
              controller: _notes,
              maxLines: 2,
              textCapitalization: TextCapitalization.sentences,
              validator: (v) => (v ?? '').length > 1000 ? 'Keep notes under 1000 characters' : null,
            ),
            const SizedBox(height: AppSpacing.lg),
            RepsiButton(
              text: alreadyClosed ? 'Day already closed' : 'Close day',
              leadingIcon: const Icon(LucideIcons.lock, size: 18, color: Colors.white),
              isFullWidth: true,
              isLoading: _saving,
              onPressed: _saving || expected == null || alreadyClosed ? null : _close,
            ),
          ]),
        ),
      ),
    ]);
  }
}

String _signed(double v) => '${v > 0 ? '+' : '−'}${formatMoney(v.abs())}';

class _CountField extends StatelessWidget {
  const _CountField({required this.method, required this.controller, required this.expected, required this.onChanged});
  final String method;
  final TextEditingController controller;
  final double expected;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final counted = double.tryParse(controller.text.trim()) ?? 0;
    final diff = counted - expected;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      RepsiTextField(
        label: '${methodLabel(method)} counted',
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
        prefixIcon: Icon(_methodIcon(method), size: 18),
        onChanged: (_) => onChanged(),
        validator: (v) {
          final t = (v ?? '').trim();
          if (t.isEmpty) return null;
          final n = double.tryParse(t);
          if (n == null || n < 0) return 'Enter an amount';
          return null;
        },
      ),
      const SizedBox(height: 4),
      Text(
        'System: ${formatMoney(expected)}${diff.abs() < 0.005 ? '' : ' · ${_signed(diff)}'}',
        style: AppTypography.caption.copyWith(
          color: diff.abs() < 0.005 ? p.textMuted : (diff < 0 ? p.errorDark : p.warningDark),
          fontWeight: diff.abs() < 0.005 ? FontWeight.w400 : FontWeight.w600,
        ),
      ),
    ]);
  }
}

class _VarianceSummary extends StatelessWidget {
  const _VarianceSummary({required this.expected, required this.counted});
  final double expected;
  final double counted;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final variance = counted - expected;
    final balanced = variance.abs() < 0.005;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: balanced ? p.successSoft : (variance < 0 ? p.errorSoft : p.warningSoft),
        borderRadius: BorderRadius.circular(AppSpacing.radiusDefault),
      ),
      child: Row(children: [
        Expanded(child: OwnerStat(label: 'Expected', value: formatMoney(expected))),
        Expanded(child: OwnerStat(label: 'Counted', value: formatMoney(counted))),
        Expanded(
          child: OwnerStat(
            label: 'Variance',
            value: balanced ? 'Balanced' : _signed(variance),
            color: balanced ? p.successDark : (variance < 0 ? p.errorDark : p.warningDark),
          ),
        ),
      ]),
    );
  }
}

class _HistorySection extends ConsumerWidget {
  const _HistorySection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final history = ref.watch(ownerDayCloseHistoryProvider);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const OwnerSectionHeader('Day close history'),
      history.when(
        loading: () => const OwnerListSkeleton(rows: 3, rowHeight: 60),
        error: (e, _) => OwnerInlineError(
          message: errorText(e, 'Could not load day-close history.'),
          onRetry: () => ref.invalidate(ownerDayCloseHistoryProvider),
        ),
        data: (rows) => rows.isEmpty
            ? const OwnerInlineEmpty(icon: LucideIcons.history, message: 'No days closed yet. Close today above.')
            : OwnerListPanel(children: [
                for (final h in rows)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
                    child: Row(children: [
                      Icon(h.status == 'reopened' ? LucideIcons.lockOpen : LucideIcons.lock,
                          size: 18, color: h.status == 'reopened' ? p.textMuted : AppColors.primary),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(h.businessDate == null ? '—' : prettyDay(h.businessDate!),
                              style: AppTypography.body.copyWith(fontWeight: FontWeight.w600, color: p.text)),
                          Text(
                            '${formatMoney(h.totalCounted)} counted of ${formatMoney(h.totalExpected)}'
                            '${(h.notes ?? '').isNotEmpty ? ' · ${h.notes}' : ''}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.caption.copyWith(color: p.textMuted),
                          ),
                        ]),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        OwnerPill(h.balanced ? 'Balanced' : _signed(h.totalVariance),
                            tone: h.balanced ? PillTone.success : PillTone.error),
                        if (h.status == 'reopened') ...[
                          const SizedBox(height: 4),
                          const OwnerPill('Reopened'),
                        ],
                      ]),
                    ]),
                  ),
              ]),
      ),
    ]);
  }
}
