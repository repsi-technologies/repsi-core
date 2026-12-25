import '../../../l10n/l10n.dart';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../app/theme/repsi_palette.dart';
import '../../../core/api/api_error.dart';
import '../../../shared/widgets/repsi_data_table.dart';
import '../data/gym_admin_repository.dart';
import '../../../app/theme/app_spacing.dart';

final _money = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
final _date = DateFormat('d MMM yyyy');

const _tabs = <(String?, String)>[
  ('pending_review', 'Waiting'),
  ('approved', 'Approved'),
  ('rejected', 'Rejected'),
  (null, 'All'),
];

/// UPI / bank payments members submitted with a receipt, waiting for the gym to confirm.
/// Approving records the payment, marks the invoice paid and restores the member's access
/// (all server-side, in one transaction).
class PaymentApprovalsView extends ConsumerStatefulWidget {
  const PaymentApprovalsView({super.key});

  @override
  ConsumerState<PaymentApprovalsView> createState() => _PaymentApprovalsViewState();
}

class _PaymentApprovalsViewState extends ConsumerState<PaymentApprovalsView> {
  String? _status = 'pending_review';
  String _search = '';
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  ({String? status, String search}) get _query => (status: _status, search: _search);

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final data = ref.watch(paymentSubmissionsProvider(_query));

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.background,
        title: Text('Payment approvals', style: AppTypography.heading.copyWith(color: palette.text)),
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(paymentSubmissionsProvider(_query).future),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final (value, label) in _tabs)
                  ChoiceChip(
                    label: Text(label),
                    selected: _status == value,
                    onSelected: (_) => setState(() => _status = value),
                    selectedColor: palette.primarySoft,
                    showCheckmark: false,
                    side: BorderSide(color: _status == value ? AppColors.primary : palette.border),
                  ),
                SizedBox(
                  width: 260,
                  child: TextField(
                    controller: _searchCtrl,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (v) => setState(() => _search = v.trim()),
                    decoration: InputDecoration(
                      isDense: true,
                      prefixIcon: const Icon(LucideIcons.search, size: 18),
                      hintText: 'Member, phone or reference',
                      border: const OutlineInputBorder(),
                      suffixIcon: _search.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              icon: const Icon(Icons.close, size: 18),
                              onPressed: () => setState(() {
                                _searchCtrl.clear();
                                _search = '';
                              }),
                            ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            data.when(
              loading: () => const RepsiDataTable<PaymentSubmission>(columns: [], rows: [], rowId: _id, loading: true),
              error: (e, _) => _ErrorBox(
                message: e is ApiError ? e.message : 'Could not load payments.',
                onRetry: () => ref.invalidate(paymentSubmissionsProvider(_query)),
              ),
              data: (rows) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (_status == 'pending_review' && rows.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton(
                        onPressed: _approving ? null : () => _approveAll(rows),
                        child: Text(_approving ? 'Approving…' : 'Approve all ${rows.length}'),
                      ),
                    ),
                  ),
                RepsiDataTable<PaymentSubmission>(
                rows: rows,
                rowId: _id,
                onRowTap: _open,
                empty: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    _status == 'pending_review' ? context.l10n.uiNoPaymentsWaiting : context.l10n.uiNoPaymentsHere,
                    textAlign: TextAlign.center,
                    style: AppTypography.body.copyWith(color: palette.textMuted),
                  ),
                ),
                columns: [
                  RepsiColumn(label: 'Member', flex: 3, cell: (c, s) => _MemberCell(s: s)),
                  RepsiColumn(
                      label: 'Plan', flex: 2, cell: (c, s) => Text(s.planName ?? '–', maxLines: 1, overflow: TextOverflow.ellipsis)),
                  RepsiColumn(
                      label: 'Amount',
                      flex: 2,
                      numeric: true,
                      cell: (c, s) => Text(_money.format(s.amount), style: const TextStyle(fontWeight: FontWeight.w600))),
                  RepsiColumn(label: 'Method', flex: 2, cell: (c, s) => Text(_method(s.method))),
                  RepsiColumn(label: 'Paid on', flex: 2, cell: (c, s) => Text(s.paymentDate == null ? '–' : _date.format(s.paymentDate!))),
                  RepsiColumn(label: 'Status', flex: 2, cell: (c, s) => _StatusPill(status: s.status)),
                ],
                mobileRowBuilder: (c, s) => _MobileRow(s: s),
              ),
              ]),
            ),
          ],
        ),
      ),
    );
  }

  bool _approving = false;

  Future<void> _approveAll(List<PaymentSubmission> rows) async {
    final total = rows.fold<double>(0, (a, s) => a + s.amount);
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('Approve ${rows.length} payments?'),
        content: Text('${_money.format(total)} in total is recorded as received. Check that the money reached your account first.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Approve all')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _approving = true);
    String message;
    try {
      final (done, failed) = await ref.read(gymAdminRepositoryProvider).approveAll([for (final s in rows) s.id]);
      message = '$done payments approved${failed == 0 ? '' : ', $failed could not be. Open them to see why'}';
    } catch (e) {
      message = e is ApiError ? e.message : 'Could not approve the payments.';
    }
    if (!mounted) return;
    setState(() => _approving = false);
    ref.invalidate(paymentSubmissionsProvider);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  static String _id(PaymentSubmission s) => s.id;

  Future<void> _open(PaymentSubmission s) async {
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (_) => _ReviewSheet(submission: s),
    );
    if (changed == true) ref.invalidate(paymentSubmissionsProvider);
  }
}

String _method(String m) => switch (m.toLowerCase()) {
      'upi' => 'UPI',
      'bank_transfer' => 'Bank transfer',
      'cash' => 'Cash',
      'card' => 'Card',
      _ => m.isEmpty ? '–' : m[0].toUpperCase() + m.substring(1).replaceAll('_', ' '),
    };

class _MemberCell extends StatelessWidget {
  const _MemberCell({required this.s});
  final PaymentSubmission s;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s.memberName ?? 'Member', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
          if (s.memberPhone != null) Text(s.memberPhone!, style: AppTypography.caption.copyWith(color: context.palette.textMuted)),
        ],
      );
}

class _MobileRow extends StatelessWidget {
  const _MobileRow({required this.s});
  final PaymentSubmission s;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: palette.borderLight))),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.memberName ?? 'Member',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.body.copyWith(fontWeight: FontWeight.w600, color: palette.text)),
            const SizedBox(height: 2),
            Text(
              [s.planName, _method(s.method), if (s.paymentDate != null) _date.format(s.paymentDate!)].whereType<String>().join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.caption.copyWith(color: palette.textMuted),
            ),
            if (s.isPending && s.proofFlags.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text('Check proof: ${s.proofFlags.first}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.caption.copyWith(color: palette.warningDark, fontWeight: FontWeight.w600)),
            ],
          ]),
        ),
        const SizedBox(width: 10),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(_money.format(s.amount), style: AppTypography.body.copyWith(fontWeight: FontWeight.w700, color: palette.text)),
          const SizedBox(height: 4),
          _StatusPill(status: s.status),
        ]),
      ]),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (label, bg, fg) = switch (status) {
      'approved' => ('Approved', p.successSoft, p.successDark),
      'rejected' => ('Rejected', p.errorSoft, p.errorDark),
      'cancelled' => ('Cancelled', p.surfaceSubtle, p.textMuted),
      _ => ('Waiting', p.warningSoft, p.warningDark),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppSpacing.radiusPill)),
      child: Text(label, style: AppTypography.caption.copyWith(color: fg, fontWeight: FontWeight.w700, fontSize: 11)),
    );
  }
}

class _ErrorBox extends StatelessWidget {
  const _ErrorBox({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(32),
        child: Column(children: [
          Text(message, textAlign: TextAlign.center, style: AppTypography.body.copyWith(color: context.palette.textSecondary)),
          TextButton(onPressed: onRetry, child: const Text('Try again')),
        ]),
      );
}

/// Details, the member's receipt, and approve / reject.
class _ReviewSheet extends ConsumerStatefulWidget {
  const _ReviewSheet({required this.submission});
  final PaymentSubmission submission;

  @override
  ConsumerState<_ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends ConsumerState<_ReviewSheet> {
  Future<List<int>>? _receipt;
  bool _busy = false;
  String? _error;

  PaymentSubmission get s => widget.submission;

  @override
  void initState() {
    super.initState();
    if (s.hasReceipt) _receipt = ref.read(gymAdminRepositoryProvider).receipt(s.id);
  }

  Future<void> _approve() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Approve this payment?'),
        content: Text(
          '${_money.format(s.amount)} from ${s.memberName ?? 'this member'} will be recorded, the invoice marked paid and the membership activated.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Approve')),
        ],
      ),
    );
    if (ok != true) return;
    await _run(() => ref.read(gymAdminRepositoryProvider).approve(s.id), 'Payment approved.');
  }

  Future<void> _reject() async {
    final reason = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reject this payment?'),
        content: TextField(
          controller: reason,
          autofocus: true,
          maxLines: 3,
          maxLength: 300,
          decoration: const InputDecoration(
            labelText: 'Reason (the member sees this)',
            hintText: 'e.g. Amount not received in our account',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, reason.text.trim().isNotEmpty),
            child: const Text('Reject'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _run(() => ref.read(gymAdminRepositoryProvider).reject(s.id, reason.text.trim()), 'Payment rejected.');
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(done)));
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e is ApiError ? e.message : 'Something went wrong. Try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    Widget row(String label, String? value) => value == null || value.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 120, child: Text(label, style: AppTypography.caption.copyWith(color: palette.textMuted))),
              Expanded(child: SelectableText(value, style: AppTypography.body.copyWith(fontSize: 14, color: palette.text))),
            ]),
          );

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Expanded(
                child: Text(s.memberName ?? 'Member', style: AppTypography.sectionHeading.copyWith(color: palette.text)),
              ),
              _StatusPill(status: s.status),
            ]),
            const SizedBox(height: 4),
            Text(_money.format(s.amount),
                style: AppTypography.heading.copyWith(fontSize: 28, fontWeight: FontWeight.w700, color: palette.text)),
            const SizedBox(height: 8),
            row('Plan', s.planName),
            row('Invoice',
                [s.invoiceNumber, if (s.invoiceTotal != null) 'total ${_money.format(s.invoiceTotal)}'].whereType<String>().join(' · ')),
            row('Method', _method(s.method)),
            row('Transaction ref', s.transactionRef),
            row('Reference code', s.referenceCode),
            row('Paid on', s.paymentDate == null ? null : _date.format(s.paymentDate!)),
            row('Phone', s.memberPhone),
            row('Member note', s.notes),
            row('Rejected because', s.rejectionReason),
            row('Read from screenshot', s.proofRead),
            if (s.proofFlags.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: palette.warningSoft, borderRadius: BorderRadius.circular(AppSpacing.radiusTile)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Check this proof before approving',
                      style: AppTypography.caption.copyWith(color: palette.warningDark, fontWeight: FontWeight.w700)),
                  for (final f in s.proofFlags)
                    Text('• $f', style: AppTypography.caption.copyWith(color: palette.warningDark)),
                ]),
              ),
            if (s.invoiceTotal != null && (s.amount - s.invoiceTotal!).abs() > 0.5)
              Container(
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: palette.warningSoft, borderRadius: BorderRadius.circular(AppSpacing.radiusTile)),
                child: Text(
                  'Amount differs from the invoice total (${_money.format(s.invoiceTotal)}). Check your bank statement before approving.',
                  style: AppTypography.caption.copyWith(color: palette.warningDark, fontWeight: FontWeight.w600),
                ),
              ),
            if (_receipt != null) ...[
              const SizedBox(height: 14),
              Text('Receipt', style: AppTypography.caption.copyWith(color: palette.textMuted, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              FutureBuilder<List<int>>(
                future: _receipt,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const SizedBox(height: 160, child: Center(child: CircularProgressIndicator()));
                  }
                  final isPdf = (s.receiptContentType ?? '').contains('pdf') || (s.receiptFilename ?? '').toLowerCase().endsWith('.pdf');
                  if (snap.hasError || snap.data == null || snap.data!.isEmpty || isPdf) {
                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(border: Border.all(color: palette.border), borderRadius: BorderRadius.circular(AppSpacing.radiusLg)),
                      child: Text(
                        isPdf ? 'PDF receipt: ${s.receiptFilename}' : 'Could not load the receipt image.',
                        style: AppTypography.body.copyWith(color: palette.textSecondary),
                      ),
                    );
                  }
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                    child: InteractiveViewer(
                      maxScale: 5,
                      child: Image.memory(
                        Uint8List.fromList(snap.data!),
                        fit: BoxFit.contain,
                        height: 360,
                        semanticLabel: 'Payment receipt',
                        errorBuilder: (_, __, ___) => const Text('This receipt file could not be shown.'),
                      ),
                    ),
                  );
                },
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: AppTypography.body.copyWith(color: palette.error)),
            ],
            if (s.isPending) ...[
              const SizedBox(height: 18),
              Row(children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _busy ? null : _reject,
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48), foregroundColor: palette.error),
                    child: const Text('Reject'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: _busy ? null : _approve,
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48), ),
                    child: _busy
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Approve'),
                  ),
                ),
              ]),
            ],
          ],
        ),
      ),
    );
  }
}
