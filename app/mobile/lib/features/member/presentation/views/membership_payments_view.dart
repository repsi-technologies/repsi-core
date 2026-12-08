import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/api/api_error.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../app/theme/repsi_palette.dart';
import '../../../../l10n/l10n.dart';
import '../../../../shared/animations/repsi_press.dart';
import '../../../../shared/widgets/repsi_button.dart';
import '../../../../shared/widgets/repsi_card.dart';
import '../../data/member_repository.dart';
import '../../../notifications/views/whatsapp_opt_in_tile.dart';
import '../../../owner_tools/finance_tools/owner_tools_common.dart' show saveAndAnnounce, showSnack, errorText;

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
      if (mounted) showSnack(context, errorText(e, 'Could not download the receipt.'), error: true);
    } finally {
      if (mounted) setState(() => _downloading.remove(paymentId));
    }
  }

  Future<void> _openSubmitProofModal(BuildContext context, GymPaymentInstructions instructions) async {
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
    ScaffoldMessenger.of(this.context).showSnackBar(
      const SnackBar(
        content: Text('Payment proof sent. The gym will verify it and you will get a notification.'),
        backgroundColor: Color(0xFF10B981),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _copyToClipboard(BuildContext context, String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.lightImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label copied to clipboard!'),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final paymentsAsync = ref.watch(memberPaymentsProvider);
    final instructionsAsync = ref.watch(gymPaymentInstructionsProvider);
    final submissionsAsync = ref.watch(paymentSubmissionsProvider);

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : context.palette.background,
      appBar: AppBar(
        title: Text(
          context.l10n.membershipAndPayments,
          style: AppTypography.headingSmall.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(gymPaymentInstructionsProvider);
          ref.invalidate(paymentSubmissionsProvider);
          ref.invalidate(memberPaymentsProvider);
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.pageHorizontalPadding,
            vertical: 16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Outstanding Fee Card & Quick Submit Action
              instructionsAsync.when(
                data: (instructions) => _buildDueBanner(context, instructions, isDark,
                    underReview: submissionsAsync.valueOrNull?.any((s) => s.status == 'pending_review') ?? false),
                loading: () => Container(
                  height: 120,
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkSurface : Colors.white,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
                  ),
                  child: const Center(child: CircularProgressIndicator()),
                ),
                // Never fall back to sample payment details: members could pay the wrong account.
                error: (_, __) => RepsiCard(
                  padding: const EdgeInsets.all(16),
                  child: Row(children: [
                    Expanded(
                      child: Text("Couldn't load the gym's payment details. Check your connection and try again.",
                          style: AppTypography.bodySecondary.copyWith(color: context.palette.textSecondary)),
                    ),
                    TextButton(onPressed: () => ref.invalidate(gymPaymentInstructionsProvider), child: const Text('Retry')),
                  ]),
                ),
              ),

              const SizedBox(height: 12),
              const WhatsAppOptInTile(),
              const SizedBox(height: 18),

              // 2. Owner Payment Channels (QR Code, UPI, Bank Details)
              instructionsAsync.when(
                data: (instructions) => _buildOwnerPaymentChannels(context, instructions, isDark),
                loading: () => const SizedBox.shrink(),
                error: (_, __) => const SizedBox.shrink(),
              ),

              const SizedBox(height: 24),

              // 3. Submitted Proofs & Review Queue
              _buildSubmissionsSection(context, submissionsAsync, isDark),

              const SizedBox(height: 24),

              // 4. Completed Payment History
              Text(
                context.l10n.paymentHistoryHeader,
                style: AppTypography.headingSmall.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: isDark ? AppColors.darkTextSecondary : context.palette.textSecondary,
                ),
              ),
              const SizedBox(height: 12),

              paymentsAsync.when(
                data: (payments) {
                  if (payments.isEmpty) {
                    return RepsiCard(
                      padding: const EdgeInsets.all(20),
                      child: Center(
                        child: Text(
                          'No completed payments recorded yet.',
                          style: AppTypography.bodySmall.copyWith(
                            color: isDark ? AppColors.darkTextSecondary : context.palette.textSecondary,
                          ),
                        ),
                      ),
                    );
                  }

                  return ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: payments.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final pay = payments[index];
                      return RepsiCard(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: const Color(0xFF10B981).withValues(alpha: 0.15),
                              child: const Icon(LucideIcons.receipt, color: Color(0xFF10B981), size: 18),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    pay.title,
                                    style: AppTypography.bodyMedium.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: isDark ? AppColors.darkText : context.palette.text,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    context.l10n.paymentRefLine(pay.receiptNumber, pay.paymentMethod),
                                    style: AppTypography.caption.copyWith(
                                      color: isDark ? AppColors.darkTextSecondary : context.palette.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '₹${pay.amount.toInt()}',
                                  style: AppTypography.headingSmall.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF10B981).withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    pay.status.toUpperCase(),
                                    style: const TextStyle(
                                      color: Color(0xFF10B981),
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            // Receipts exist for completed payments (and refunded ones, for the record).
                            if (pay.id.isNotEmpty && (pay.status == 'success' || pay.status == 'refunded'))
                              IconButton(
                                tooltip: 'Download receipt',
                                onPressed: _downloading.contains(pay.id) ? null : () => _downloadReceipt(pay.id),
                                icon: _downloading.contains(pay.id)
                                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                                    : const Icon(LucideIcons.download, size: 18),
                              ),
                          ],
                        ),
                      );
                    },
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (err, __) => Text(context.l10n.commonErrorWithDetail(err.toString())),
              ),

              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDueBanner(BuildContext context, GymPaymentInstructions instructions, bool isDark,
      {bool underReview = false}) {
    final paid = instructions.amountDue <= 0;
    final chipColor = paid ? const Color(0xFF10B981) : underReview ? const Color(0xFF3B82F6) : const Color(0xFFF59E0B);
    final chipText = paid ? 'Nothing due' : underReview ? 'Under review' : 'Payment due';
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [const Color(0xFF2C221D), AppColors.darkSurface]
              : [const Color(0xFFFFF7F2), Colors.white],
        ),
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.3),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Icon(LucideIcons.creditCard, size: 16, color: AppColors.primary),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'MEMBERSHIP DUES',
                    style: AppTypography.caption.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: chipColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(paid ? LucideIcons.circleCheck : LucideIcons.clock, size: 12, color: chipColor),
                    const SizedBox(width: 4),
                    Text(
                      chipText,
                      style: TextStyle(
                        color: chipColor,
                        fontWeight: FontWeight.w700,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '₹${instructions.amountDue.toStringAsFixed(0)}',
                style: AppTypography.headingLarge.copyWith(
                  fontWeight: FontWeight.w900,
                  fontSize: 32,
                  color: isDark ? AppColors.darkText : context.palette.text,
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                '· ${instructions.planName}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.bodySmall.copyWith(
                  color: isDark ? AppColors.darkTextSecondary : context.palette.textSecondary,
                ),
              ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            paid
                ? 'You have no fees due right now.'
                : underReview
                    ? 'Your payment proof is with the gym. You will get a notification when they verify it.'
                    : 'Pay with the gym QR code, UPI or bank transfer below, then submit a screenshot of the payment.',
            style: AppTypography.caption.copyWith(
              color: isDark ? AppColors.darkTextSecondary : context.palette.textSecondary,
              height: 1.35,
            ),
          ),
          if (!paid && !underReview) ...[
            const SizedBox(height: 16),
            RepsiButton(
              text: 'Submit Payment Proof',
              leadingIcon: const Icon(LucideIcons.uploadCloud, size: 18),
              onPressed: () => _openSubmitProofModal(context, instructions),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildOwnerPaymentChannels(BuildContext context, GymPaymentInstructions instructions, bool isDark) {
    if (!instructions.hasActiveMethods) {
      return RepsiCard(
        padding: const EdgeInsets.all(16),
        child: Text("Your gym hasn't added online payment details yet. Please pay at the front desk.",
            style: AppTypography.bodySecondary.copyWith(color: context.palette.textSecondary)),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'OWNER PAYMENT METHODS',
              style: AppTypography.headingSmall.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
                color: isDark ? AppColors.darkTextSecondary : context.palette.textSecondary,
              ),
            ),
            Text(
              instructions.gymName,
              style: AppTypography.caption.copyWith(
                fontWeight: FontWeight.w600,
                color: AppColors.primary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // QR Code Card (only when the gym uploaded one)
        if (instructions.qrUrl != null)
        RepsiCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(LucideIcons.qrCode, color: Color(0xFF10B981), size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Scan Gym QR Code',
                          style: AppTypography.bodyMedium.copyWith(
                            fontWeight: FontWeight.w700,
                            color: isDark ? AppColors.darkText : context.palette.text,
                          ),
                        ),
                        Text(
                          'Google Pay · PhonePe · Paytm · BHIM',
                          style: AppTypography.caption.copyWith(
                            color: isDark ? AppColors.darkTextSecondary : context.palette.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // The gym's uploaded QR, fetched with the member's session.
              Container(
                height: 220,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E1E22) : const Color(0xFFF9FAFB),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isDark ? AppColors.darkBorder : context.palette.border,
                  ),
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              blurRadius: 6,
                            ),
                          ],
                        ),
                        child: SizedBox(
                          width: 160,
                          height: 160,
                          child: Consumer(builder: (context, ref, _) {
                            return ref.watch(merchantQrProvider).when(
                                  data: (bytes) => bytes == null
                                      ? const Icon(LucideIcons.qrCode, size: 64, color: Color(0xFF111827))
                                      : Image.memory(bytes, fit: BoxFit.contain, gaplessPlayback: true),
                                  loading: () => const Center(child: CircularProgressIndicator(strokeWidth: 2)),
                                  error: (_, __) => const Icon(LucideIcons.imageOff, size: 40, color: Color(0xFF9CA3AF)),
                                );
                          }),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Scan & Pay to ${instructions.upiName ?? instructions.gymName}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF6B7280),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 10),

        // UPI ID Row
        if (instructions.upiId != null)
          RepsiCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(LucideIcons.smartphone, color: AppColors.primary, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Gym UPI ID',
                        style: AppTypography.caption.copyWith(
                          color: isDark ? AppColors.darkTextSecondary : context.palette.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        instructions.upiId!,
                        style: AppTypography.bodyMedium.copyWith(
                          fontWeight: FontWeight.w700,
                          color: isDark ? AppColors.darkText : context.palette.text,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(LucideIcons.copy, size: 18),
                  tooltip: 'Copy UPI ID',
                  onPressed: () => _copyToClipboard(context, instructions.upiId!, 'UPI ID'),
                ),
              ],
            ),
          ),

        if (instructions.upiPhone != null) const SizedBox(height: 10),
        if (instructions.upiPhone != null)
          RepsiCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(LucideIcons.phone, color: AppColors.primary, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'UPI number (GPay / PhonePe / Paytm)',
                        style: AppTypography.caption.copyWith(
                          color: isDark ? AppColors.darkTextSecondary : context.palette.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        instructions.upiPhone!,
                        style: AppTypography.bodyMedium.copyWith(
                          fontWeight: FontWeight.w700,
                          color: isDark ? AppColors.darkText : context.palette.text,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(LucideIcons.copy, size: 18),
                  tooltip: 'Copy UPI number',
                  onPressed: () => _copyToClipboard(context, instructions.upiPhone!, 'UPI ID'),
                ),
              ],
            ),
          ),

        const SizedBox(height: 10),

        // Bank Details Card (only when the gym added bank details)
        if (instructions.bankAccountNumber != null)
        RepsiCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF3B82F6).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(LucideIcons.landmark, color: Color(0xFF3B82F6), size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          instructions.bankName ?? 'Direct Bank Transfer',
                          style: AppTypography.bodyMedium.copyWith(
                            fontWeight: FontWeight.w700,
                            color: isDark ? AppColors.darkText : context.palette.text,
                          ),
                        ),
                        Text(
                          instructions.bankAccountName ?? instructions.gymName,
                          style: AppTypography.caption.copyWith(
                            color: isDark ? AppColors.darkTextSecondary : context.palette.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Divider(height: 1),
              const SizedBox(height: 12),
              _buildDetailRow(
                context,
                'Account Number',
                instructions.bankAccountNumber!,
                onCopy: () => _copyToClipboard(context, instructions.bankAccountNumber!, 'Account number'),
                isDark: isDark,
              ),
              const SizedBox(height: 8),
              _buildDetailRow(
                context,
                'IFSC Code',
                instructions.bankIfsc ?? '',
                onCopy: () => _copyToClipboard(context, instructions.bankIfsc ?? '', 'IFSC Code'),
                isDark: isDark,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDetailRow(
    BuildContext context,
    String label,
    String value, {
    required VoidCallback onCopy,
    required bool isDark,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: AppTypography.caption.copyWith(
            color: isDark ? AppColors.darkTextSecondary : context.palette.textSecondary,
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              value,
              style: AppTypography.bodySmall.copyWith(
                fontWeight: FontWeight.w700,
                fontFamily: 'monospace',
                color: isDark ? AppColors.darkText : context.palette.text,
              ),
            ),
            const SizedBox(width: 4),
            InkWell(
              onTap: onCopy,
              borderRadius: BorderRadius.circular(4),
              child: const Padding(
                padding: EdgeInsets.all(4),
                child: Icon(LucideIcons.copy, size: 14, color: AppColors.primary),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSubmissionsSection(
    BuildContext context,
    AsyncValue<List<PaymentSubmissionItem>> submissionsAsync,
    bool isDark,
  ) {
    return submissionsAsync.when(
      data: (subs) {
        if (subs.isEmpty) return const SizedBox.shrink();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'PAYMENT PROOFS & VERIFICATION STATUS',
              style: AppTypography.headingSmall.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
                color: isDark ? AppColors.darkTextSecondary : context.palette.textSecondary,
              ),
            ),
            const SizedBox(height: 10),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: subs.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final sub = subs[index];
                final isPending = sub.status == 'pending_review';
                final isApproved = sub.status == 'approved';

                final statusColor = isPending
                    ? const Color(0xFFF59E0B)
                    : isApproved
                        ? const Color(0xFF10B981)
                        : const Color(0xFFEF4444);

                final statusLabel = isPending
                    ? 'Pending Review'
                    : isApproved
                        ? 'Payment Verified'
                        : 'Rejected';

                return RepsiCard(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          isPending
                              ? LucideIcons.clock
                              : isApproved
                                  ? LucideIcons.checkCircle2
                                  : LucideIcons.xCircle,
                          color: statusColor,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '₹${sub.amount.toInt()} via ${sub.paymentMethod.toUpperCase()}',
                              style: AppTypography.bodyMedium.copyWith(
                                fontWeight: FontWeight.w700,
                                color: isDark ? AppColors.darkText : context.palette.text,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              sub.transactionRef != null && sub.transactionRef!.isNotEmpty
                                  ? 'UTR: ${sub.transactionRef}'
                                  : 'Screenshot proof submitted',
                              style: AppTypography.caption.copyWith(
                                color: isDark ? AppColors.darkTextSecondary : context.palette.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          statusLabel,
                          style: TextStyle(
                            color: statusColor,
                            fontWeight: FontWeight.w700,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        );
      },
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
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
        if (amount != null) '₹${amount.toStringAsFixed(amount.truncateToDouble() == amount ? 0 : 2)}',
        if (utr != null) 'UTR $utr',
        if (read['paid_on'] != null) '${read['paid_on']}',
      ].join(' · ');
      if (read['status'] == 'failed' || read['status'] == 'pending') {
        _scanWarning = 'This screenshot shows the payment as ${read['status']}. Send a screenshot of a successful payment.';
      } else if (amount != null && due > 0 && (amount - due).abs() > 0.5) {
        _scanWarning = 'The screenshot shows ₹${amount.toStringAsFixed(0)}, but your dues are ₹${due.toStringAsFixed(0)}. '
            'The gym will check it before approving.';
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
      setState(() => _error = 'Enter the amount you paid.');
      return;
    }

    final receipt = _receipt;
    if (receipt == null) {
      setState(() => _error = 'Attach a screenshot or photo of your payment receipt.');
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
            : 'Could not submit your proof. Check your connection and try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(LucideIcons.fileCheck2, size: 18, color: AppColors.primary),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Submit Payment Proof',
                      style: AppTypography.headingSmall.copyWith(
                        fontWeight: FontWeight.w700,
                        color: isDark ? AppColors.darkText : Colors.black87,
                      ),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(LucideIcons.x, size: 20),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Amount Paid
            Text(
              'Amount Paid (₹)',
              style: AppTypography.caption.copyWith(
                fontWeight: FontWeight.w700,
                color: isDark ? AppColors.darkTextSecondary : Colors.black54,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _amountCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                prefixText: '₹ ',
                filled: true,
                fillColor: isDark ? AppColors.darkBackground : const Color(0xFFF9FAFB),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(
                    color: isDark ? AppColors.darkBorder : Colors.grey.shade300,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 14),

            // Payment Mode Selector
            Text(
              'Payment Mode Used',
              style: AppTypography.caption.copyWith(
                fontWeight: FontWeight.w700,
                color: isDark ? AppColors.darkTextSecondary : Colors.black54,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: [
                _buildModeChip('upi', 'UPI / GPay / PhonePe'),
                _buildModeChip('bank_transfer', 'Bank Transfer'),
                _buildModeChip('qr', 'QR Scan'),
                _buildModeChip('cash', 'Cash to Trainer'),
              ],
            ),

            const SizedBox(height: 14),

            // Transaction Reference / UTR
            Text(
              'Transaction Ref / UTR Number',
              style: AppTypography.caption.copyWith(
                fontWeight: FontWeight.w700,
                color: isDark ? AppColors.darkTextSecondary : Colors.black54,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _utrCtrl,
              decoration: InputDecoration(
                hintText: 'e.g. 12-digit UPI UTR number or Bank Ref',
                hintStyle: TextStyle(
                  fontSize: 13,
                  color: isDark ? AppColors.darkTextSecondary : Colors.grey.shade400,
                ),
                filled: true,
                fillColor: isDark ? AppColors.darkBackground : const Color(0xFFF9FAFB),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(
                    color: isDark ? AppColors.darkBorder : Colors.grey.shade300,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 14),

            // Receipt: the owner checks this against their bank/UPI statement.
            RepsiPress(
              onTap: _isSubmitting ? null : _pickReceipt,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: (_receipt == null ? AppColors.primary : const Color(0xFF10B981)).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: (_receipt == null ? AppColors.primary : const Color(0xFF10B981)).withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    if (_receipt != null)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: Image.memory(_receipt!, width: 40, height: 40, fit: BoxFit.cover),
                      )
                    else
                      const Icon(LucideIcons.imagePlus, size: 22, color: AppColors.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _receipt == null ? 'Attach payment screenshot' : 'Receipt attached',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: _receipt == null ? AppColors.primary : const Color(0xFF10B981),
                            ),
                          ),
                          Text(
                            _receipt == null
                                ? 'Required. JPG or PNG, up to 10 MB.'
                                : _scanning
                                    ? 'Reading the screenshot…'
                                    : _scanNote != null && _scanNote!.isNotEmpty
                                        ? 'Read: $_scanNote'
                                        : (_receiptName ?? 'receipt'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: isDark ? AppColors.darkTextSecondary : const Color(0xFF6B7280),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      _receipt == null ? 'Choose' : 'Change',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primary),
                    ),
                  ],
                ),
              ),
            ),
            if (_scanWarning != null) ...[
              const SizedBox(height: 10),
              Text(_scanWarning!, style: const TextStyle(fontSize: 12.5, color: Color(0xFFB45309), fontWeight: FontWeight.w600)),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(fontSize: 12.5, color: Color(0xFFEF4444), fontWeight: FontWeight.w600)),
            ],

            const SizedBox(height: 20),

            RepsiButton(
              text: 'Submit Proof for Verification',
              isLoading: _isSubmitting,
              onPressed: _handleSubmit,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModeChip(String key, String label) {
    final isSelected = _selectedMethod == key;
    return RepsiPress(
      onTap: () => setState(() => _selectedMethod = key),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
          border: Border.all(
            color: isSelected ? AppColors.primary : Colors.grey.shade400,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: isSelected ? Colors.white : Colors.grey.shade600,
          ),
        ),
      ),
    );
  }
}
