import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../app/theme/repsi_palette.dart';
import '../../../../core/api/api_error.dart';
import '../../../../l10n/l10n.dart';
import '../../../../shared/animations/repsi_press.dart';
import '../../../../shared/models/fitness_models.dart' show MemberPayment;
import '../../../../shared/widgets/repsi_button.dart';
import '../../../../shared/widgets/repsi_card.dart';
import '../../../../shared/widgets/repsi_skeleton.dart';
import '../../../ai/widgets/ai_age.dart';
import '../../../notifications/views/whatsapp_opt_in_tile.dart';
import '../../../owner_tools/finance_tools/owner_tools_common.dart' show saveAndAnnounce, showSnack, errorText;
import '../../data/member_repository.dart';
import '../../../../shared/money.dart';

String _amount(double v) => Money.format(v);

/// What a member owes, how to pay it, the proofs they sent and their receipts.
class MembershipPaymentsView extends ConsumerStatefulWidget {
  const MembershipPaymentsView({super.key});

  @override
  ConsumerState<MembershipPaymentsView> createState() => _MembershipPaymentsViewState();
}

class _MembershipPaymentsViewState extends ConsumerState<MembershipPaymentsView> {
  final Set<String> _downloading = {};

  Future<void> _downloadReceipt(String paymentId) async {
    setState(() => _downloading.add(paymentId));
    try {
      final bytes = await ref.read(memberRepositoryProvider).receiptPdf(paymentId);
      if (!mounted) return;
      await saveAndAnnounce(context, bytes, fileName: 'repsi-receipt-${paymentId.substring(0, 8)}.pdf', mimeType: 'application/pdf');
    } catch (e) {
      if (mounted) showSnack(context, errorText(e, context.l10n.payReceiptFailed), error: true);
    } finally {
      if (mounted) setState(() => _downloading.remove(paymentId));
    }
  }

  Future<void> _sendProof(GymPaymentInstructions instructions) async {
    // The sheet only closes with `true` once the gym has the proof; this page then refreshes
    // itself and confirms, so nothing runs on the sheet after it is gone.
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _SubmitProofModal(instructions: instructions),
    );
    if (sent != true || !mounted) return;
    ref.invalidate(paymentSubmissionsProvider);
    ref.invalidate(gymPaymentInstructionsProvider);
    ref.invalidate(memberPaymentsProvider);
    showSnack(context, context.l10n.payProofSent);
  }

  Future<void> _openUpi(String uri) async {
    var opened = false;
    try {
      opened = await launchUrl(Uri.parse(uri), mode: LaunchMode.externalApplication);
    } catch (_) {/* no UPI app on this phone */}
    if (!opened && mounted) showSnack(context, context.l10n.payNoUpiApp, error: true);
  }

  void _copy(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.lightImpact();
    showSnack(context, context.l10n.payCopied(label));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final p = context.palette;
    final instructions = ref.watch(gymPaymentInstructionsProvider);
    final submissions = ref.watch(paymentSubmissionsProvider);
    final payments = ref.watch(memberPaymentsProvider);
    final sent = submissions.valueOrNull ?? const <PaymentSubmissionItem>[];

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(title: Text(l.membershipAndPayments)),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(gymPaymentInstructionsProvider);
          ref.invalidate(paymentSubmissionsProvider);
          ref.invalidate(memberPaymentsProvider);
          await ref.read(gymPaymentInstructionsProvider.future).then((_) {}, onError: (_) {});
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(AppSpacing.pageHorizontalPadding, 8, AppSpacing.pageHorizontalPadding, 32),
          children: [
            ...instructions.when(
              data: (i) => [
                _dueCard(i, underReview: sent.any((s) => s.status == 'pending_review')),
                const SizedBox(height: 28),
                _Heading(l.payWaysTitle),
                _ways(i),
              ],
              loading: () => [
                const RepsiSkeleton(height: 190, borderRadius: BorderRadius.all(Radius.circular(AppSpacing.radiusCard))),
                const SizedBox(height: 16),
                const RepsiSkeleton(height: 260, borderRadius: BorderRadius.all(Radius.circular(AppSpacing.radiusCard))),
              ],
              // Never fall back to sample payment details: members could pay the wrong account.
              error: (_, __) => [
                RepsiCard(
                  child: Row(children: [
                    Expanded(child: Text(l.payLoadFailed, style: AppTypography.bodySecondary.copyWith(color: p.textSecondary))),
                    TextButton(onPressed: () => ref.invalidate(gymPaymentInstructionsProvider), child: Text(l.commonRetry)),
                  ]),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const WhatsAppOptInTile(),
            if (sent.isNotEmpty) ...[
              const SizedBox(height: 28),
              _Heading(l.payProofsTitle),
              _RowsCard(children: [for (final s in sent) _proofRow(s)]),
            ],
            const SizedBox(height: 28),
            _Heading(l.paymentHistoryHeader),
            payments.when(
              data: (items) => items.isEmpty
                  ? RepsiCard(child: Text(l.payHistoryEmpty, style: AppTypography.bodySecondary.copyWith(color: p.textSecondary)))
                  : _RowsCard(children: [for (final pay in items) _paymentRow(pay)]),
              loading: () => const RepsiSkeleton(height: 120, borderRadius: BorderRadius.all(Radius.circular(AppSpacing.radiusCard))),
              error: (e, _) => RepsiCard(
                child: Row(children: [
                  Expanded(child: Text(errorText(e, l.payLoadFailed), style: AppTypography.bodySecondary.copyWith(color: p.textSecondary))),
                  TextButton(onPressed: () => ref.invalidate(memberPaymentsProvider), child: Text(l.commonRetry)),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The one strong moment on this page: what is owed, on black.
  Widget _dueCard(GymPaymentInstructions i, {required bool underReview}) {
    final l = context.l10n;
    final paid = i.amountDue <= 0;
    final soft = Colors.white.withValues(alpha: 0.82);
    final (title, body) = paid
        ? (l.payNothingDue, l.payNothingDueBody)
        : underReview
            ? (l.payUnderReview, l.payUnderReviewBody(i.gymName))
            : (l.payDueNow, l.payDueBody(i.gymName));
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(color: AppColors.ink, borderRadius: BorderRadius.circular(AppSpacing.radiusCard)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(paid ? LucideIcons.circleCheck : underReview ? LucideIcons.clock : LucideIcons.wallet, size: 18, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(title, style: AppTypography.bodyMedium.copyWith(color: Colors.white, fontWeight: FontWeight.w600))),
        ]),
        if (!paid) ...[
          const SizedBox(height: 10),
          Text(_amount(i.amountDue), style: AppTypography.headingLarge.copyWith(color: Colors.white, fontSize: 46, height: 1.05)),
          const SizedBox(height: 2),
          Text(i.planName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.bodySmall.copyWith(color: soft)),
        ],
        const SizedBox(height: 10),
        Text(body, style: AppTypography.bodySmall.copyWith(color: soft, height: 1.45)),
        if (!paid && !underReview && i.hasActiveMethods) ...[
          const SizedBox(height: 18),
          RepsiButton(
            text: l.paySendProof,
            leadingIcon: const Icon(LucideIcons.imageUp, size: 18),
            onPressed: () => _sendProof(i),
          ),
        ],
      ]),
    );
  }

  Widget _ways(GymPaymentInstructions i) {
    final l = context.l10n;
    final p = context.palette;
    if (!i.hasActiveMethods) {
      return RepsiCard(child: Text(l.payNoMethods(i.gymName), style: AppTypography.bodySecondary.copyWith(color: p.textSecondary)));
    }
    final name = i.upiName ?? i.gymName;
    final hasQr = i.qrUrl != null || i.upiUri != null;
    return _RowsCard(children: [
      if (hasQr)
        Padding(
          padding: const EdgeInsets.all(20),
          child: Column(children: [
            Container(
              width: 212,
              height: 212,
              padding: const EdgeInsets.all(14),
              // A code only scans when it is dark on white, so this stays white in dark mode too.
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
                border: Border.all(color: AppColors.tealSoft, width: 6),
              ),
              child: i.qrUrl == null
                  ? QrImageView(data: i.upiUri!, padding: EdgeInsets.zero)
                  // The gym's own uploaded code, fetched with the member's session.
                  : ref.watch(merchantQrProvider).when(
                        data: (bytes) => bytes == null
                            ? const Icon(LucideIcons.qrCode, size: 64, color: AppColors.text)
                            : Image.memory(bytes, fit: BoxFit.contain, gaplessPlayback: true),
                        loading: () => const Center(child: CircularProgressIndicator(strokeWidth: 2)),
                        error: (_, __) => const Icon(LucideIcons.imageOff, size: 40, color: AppColors.textDisabled),
                      ),
            ),
            const SizedBox(height: 14),
            Text(l.payScanTitle(name), textAlign: TextAlign.center,
                style: AppTypography.bodyMedium.copyWith(color: p.text, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(l.payScanBody, textAlign: TextAlign.center, style: AppTypography.caption.copyWith(color: p.textSecondary)),
            if (!kIsWeb && i.upiUri != null) ...[
              const SizedBox(height: 16),
              RepsiButton(
                text: l.payOpenUpi,
                variant: RepsiButtonVariant.outline,
                leadingIcon: const Icon(LucideIcons.smartphone, size: 18),
                onPressed: () => _openUpi(i.upiUri!),
              ),
            ],
          ]),
        ),
      if (i.upiId != null) _copyRow(LucideIcons.atSign, l.payUpiId, i.upiId!),
      if (i.upiPhone != null) _copyRow(LucideIcons.phone, l.payUpiNumber, i.upiPhone!),
      if (i.bankAccountNumber != null)
        _copyRow(LucideIcons.landmark, [l.payBankAccount, i.bankName ?? i.bankAccountName].whereType<String>().join(', '), i.bankAccountNumber!,
            what: l.payBankAccount),
      if (i.bankAccountNumber != null && (i.bankIfsc ?? '').isNotEmpty) _copyRow(LucideIcons.hash, l.payIfsc, i.bankIfsc!),
    ]);
  }

  Widget _copyRow(IconData icon, String label, String value, {String? what}) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 8, 10),
      child: Row(children: [
        Icon(icon, size: 20, color: p.textSecondary),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.caption.copyWith(color: p.textSecondary)),
            Text(value, style: AppTypography.bodyMedium.copyWith(color: p.text, fontWeight: FontWeight.w600)),
          ]),
        ),
        IconButton(
          icon: Icon(LucideIcons.copy, size: 18, color: p.primaryDark),
          tooltip: context.l10n.payCopy(what ?? label),
          onPressed: () => _copy(value, what ?? label),
        ),
      ]),
    );
  }

  String _mode(String raw) {
    final l = context.l10n;
    return switch (raw.toLowerCase()) {
      'upi' => l.payModeUpi,
      'bank_transfer' => l.payModeBank,
      'qr' => l.payModeQr,
      'cash' => l.payModeCash,
      _ => raw,
    };
  }

  Widget _proofRow(PaymentSubmissionItem s) {
    final l = context.l10n;
    final p = context.palette;
    final (color, label) = switch (s.status) {
      'pending_review' => (p.warning, l.payUnderReview),
      'approved' => (p.success, l.payProofApproved),
      _ => (p.error, l.payProofRejected),
    };
    return _MoneyRow(
      title: '${_amount(s.amount)}, ${_mode(s.paymentMethod)}',
      subtitle: s.status == 'rejected' && (s.rejectionReason ?? '').isNotEmpty
          ? s.rejectionReason!
          : (s.transactionRef ?? '').isNotEmpty
              ? l.payRefNumber(s.transactionRef!)
              : l.payScreenshotSent,
      trailing: Text(label, style: AppTypography.bodySmall.copyWith(color: color, fontWeight: FontWeight.w700)),
    );
  }

  Widget _paymentRow(MemberPayment pay) {
    final l = context.l10n;
    final p = context.palette;
    final refunded = pay.status == 'refunded';
    // Receipts exist for completed payments (and refunded ones, for the record).
    final hasReceipt = pay.id.isNotEmpty && (pay.status == 'success' || refunded);
    return _MoneyRow(
      title: pay.title,
      subtitle: l.paymentRefLine(pay.receiptNumber, _mode(pay.paymentMethod)),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(_amount(pay.amount), style: AppTypography.bodyMedium.copyWith(color: p.text, fontWeight: FontWeight.w700)),
          Text(refunded ? l.payRefunded : pay.status == 'success' ? l.payPaidLabel : pay.status,
              style: AppTypography.caption.copyWith(color: pay.status == 'success' ? p.success : p.textSecondary, fontWeight: FontWeight.w600)),
        ]),
        if (hasReceipt)
          IconButton(
            tooltip: l.payDownloadReceipt,
            onPressed: _downloading.contains(pay.id) ? null : () => _downloadReceipt(pay.id),
            icon: _downloading.contains(pay.id)
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : Icon(LucideIcons.download, size: 18, color: p.primaryDark),
          ),
      ]),
    );
  }
}

class _Heading extends StatelessWidget {
  final String text;
  const _Heading(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(text, style: AppTypography.headingSmall.copyWith(color: context.palette.text)),
      );
}

/// One card holding several rows, so a list reads as one thing rather than a stack of boxes.
class _RowsCard extends StatelessWidget {
  final List<Widget> children;
  const _RowsCard({required this.children});

  @override
  Widget build(BuildContext context) => RepsiCard(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      );
}

class _MoneyRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget trailing;
  const _MoneyRow({required this.title, required this.subtitle, required this.trailing});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 14, 12),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: AppTypography.bodyMedium.copyWith(color: p.text, fontWeight: FontWeight.w600)),
            Text(subtitle, style: AppTypography.caption.copyWith(color: p.textSecondary)),
          ]),
        ),
        const SizedBox(width: 10),
        trailing,
      ]),
    );
  }
}

class _SubmitProofModal extends ConsumerStatefulWidget {
  final GymPaymentInstructions instructions;

  const _SubmitProofModal({required this.instructions});

  @override
  ConsumerState<_SubmitProofModal> createState() => _SubmitProofModalState();
}

class _SubmitProofModalState extends ConsumerState<_SubmitProofModal> {
  late final TextEditingController _amountCtrl;
  final TextEditingController _utrCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();

  String _selectedMethod = 'upi';
  bool _isSubmitting = false;
  Uint8List? _receipt;
  String? _receiptName;
  String? _error; // shown inside the sheet: a SnackBar would sit behind it
  bool _scanning = false;
  String? _scanNote; // what was read off the screenshot
  String? _scanWarning; // e.g. the screenshot shows a different amount than the dues

  Future<void> _pickReceipt() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, maxHeight: 1600, imageQuality: 85);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    setState(() {
      _receipt = bytes;
      _receiptName = file.name;
      _error = null;
      _scanNote = null;
      _scanWarning = null;
      _scanning = true;
    });
    await _scan(bytes, file.name);
  }

  /// Fills the UTR from the screenshot and warns when its amount isn't what's due. Best effort:
  /// nothing here blocks submitting.
  Future<void> _scan(Uint8List bytes, String name) async {
    final access = await askAiAge(context, ref); // AI reads the screenshot; without it the details are typed in
    if (!mounted || !identical(_receipt, bytes)) return;
    if (access != AiAccess.allowed) {
      setState(() => _scanning = false);
      return;
    }
    final read = await ref.read(memberRepositoryProvider).scanPaymentProof(fileBytes: bytes, filename: name);
    if (!mounted || !identical(_receipt, bytes)) return; // a newer screenshot was picked meanwhile
    final utr = read['utr'] as String?;
    final amount = (read['amount'] as num?)?.toDouble();
    final due = widget.instructions.amountDue;
    setState(() {
      _scanning = false;
      if (read['read'] != true) return;
      if (utr != null && _utrCtrl.text.trim().isEmpty) _utrCtrl.text = utr;
      _scanNote = [
        if (amount != null) _amount(amount),
        if (utr != null) 'UTR $utr',
        if (read['paid_on'] != null) '${read['paid_on']}',
      ].join(', ');
      if (read['status'] == 'failed' || read['status'] == 'pending') {
        _scanWarning = context.l10n.payWarnFailed;
      } else if (amount != null && due > 0 && (amount - due).abs() > 0.5) {
        _scanWarning = context.l10n.payWarnAmount(Money.format(amount), Money.format(due));
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _amountCtrl = TextEditingController(text: widget.instructions.amountDue.toStringAsFixed(0));
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _utrCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    final amount = double.tryParse(_amountCtrl.text.trim());
    if (amount == null || amount <= 0) {
      setState(() => _error = context.l10n.payErrAmount);
      return;
    }

    final receipt = _receipt;
    if (receipt == null) {
      setState(() => _error = context.l10n.payErrReceipt);
      return;
    }

    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    // Success and failure are handled inside the try/catch on purpose: an uninitialised
    // `String? error` local declared before the await came back non-null in the dart2js
    // web build (it held another variable's value), so the sheet never closed on success.
    try {
      await ref.read(memberRepositoryProvider).submitPaymentProof(
        amount: amount,
        paymentMethod: _selectedMethod,
        transactionRef: _utrCtrl.text.trim(),
        notes: _notesCtrl.text.trim(),
        fileBytes: receipt,
        filename: _receiptName ?? 'receipt.jpg',
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _error = e is ApiError
            ? e.message
            : context.l10n.payErrSend;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final p = context.palette;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final hasReceipt = _receipt != null;

    Widget label(String text) => Padding(
          padding: const EdgeInsets.only(top: 18, bottom: 8),
          child: Text(text, style: AppTypography.bodySmall.copyWith(color: p.text, fontWeight: FontWeight.w600)),
        );

    return Container(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottomInset),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(AppSpacing.radiusSheet)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text(l.paySendProof, style: AppTypography.heading.copyWith(color: p.text))),
              IconButton(tooltip: l.commonClose, icon: const Icon(LucideIcons.x, size: 20), onPressed: () => Navigator.pop(context)),
            ]),
            const SizedBox(height: 12),
            // The screenshot comes first: the server reads the amount and reference off it.
            RepsiPress(
              onTap: _isSubmitting ? null : _pickReceipt,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: hasReceipt ? p.surfaceSubtle : p.primarySoft,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
                ),
                child: Row(children: [
                  if (hasReceipt)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusTile),
                      child: Image.memory(_receipt!, width: 48, height: 48, fit: BoxFit.cover),
                    )
                  else
                    Icon(LucideIcons.imagePlus, size: 26, color: p.primaryDark),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(hasReceipt ? l.payAttached : l.payAttach,
                          style: AppTypography.bodyMedium.copyWith(color: p.text, fontWeight: FontWeight.w700)),
                      Text(
                        !hasReceipt
                            ? l.payAttachBody
                            : _scanning
                                ? l.payReading
                                : (_scanNote ?? '').isNotEmpty
                                    ? l.payReadResult(_scanNote!)
                                    : (_receiptName ?? ''),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.caption.copyWith(color: p.textSecondary),
                      ),
                    ]),
                  ),
                  const SizedBox(width: 8),
                  Text(hasReceipt ? l.payChange : l.payChoose,
                      style: AppTypography.bodySmall.copyWith(color: p.primaryDark, fontWeight: FontWeight.w700)),
                ]),
              ),
            ),
            if (_scanWarning != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(_scanWarning!, style: AppTypography.bodySmall.copyWith(color: p.warning, fontWeight: FontWeight.w600)),
              ),
            label(l.payAmountPaid),
            TextField(
              controller: _amountCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(prefixText: '${Money.unit} '),
            ),
            label(l.payHowPaid),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final (key, name) in [
                ('upi', l.payModeUpi),
                ('qr', l.payModeQr),
                ('bank_transfer', l.payModeBank),
                ('cash', l.payModeCash),
              ])
                ChoiceChip(
                  label: Text(name),
                  selected: _selectedMethod == key,
                  onSelected: (_) => setState(() => _selectedMethod = key),
                ),
            ]),
            label(l.payUtr),
            TextField(controller: _utrCtrl, decoration: InputDecoration(hintText: l.payUtrHint)),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Text(_error!, style: AppTypography.bodySmall.copyWith(color: p.error, fontWeight: FontWeight.w600)),
              ),
            const SizedBox(height: 22),
            RepsiButton(text: l.paySendProof, isLoading: _isSubmitting, onPressed: _handleSubmit),
          ]),
        ),
      ),
    );
  }
}
