import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';
import '../../app/theme/repsi_palette.dart';
import '../models/payment_label.dart';

final _inr = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);

/// "Paid", "Due ₹1,200", "Expired": a colour plus an icon, so it reads at arm's length and never by
/// colour alone. Renders nothing without a label (the viewer may not see payments).
class RepsiPaymentBadge extends StatelessWidget {
  final PaymentLabel? label;

  const RepsiPaymentBadge(this.label, {super.key});

  static String textFor(PaymentLabel l) => switch (l.status) {
        'paid' => 'Paid',
        'due' => 'Due ${_inr.format(l.amountDue)}',
        'expired' => l.amountDue > 0 ? 'Expired, owes ${_inr.format(l.amountDue)}' : 'Expired',
        'exempt' => 'No fee',
        _ => 'No plan',
      };

  @override
  Widget build(BuildContext context) {
    final l = label;
    if (l == null) return const SizedBox.shrink();
    final p = context.palette;
    final (Color bg, Color fg, IconData icon) = switch (l.status) {
      'paid' => (p.successSoft, p.successDark, Icons.check_rounded),
      'due' when !l.overdue => (p.warningSoft, p.warningDark, Icons.schedule_rounded),
      'due' => (p.errorSoft, p.errorDark, Icons.priority_high_rounded),
      'expired' => (p.errorSoft, p.errorDark, Icons.block_rounded),
      _ => (p.infoSoft, p.info, Icons.remove_rounded),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppSpacing.radiusBadge)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 13, color: fg),
        const SizedBox(width: 4),
        Flexible(
          child: Text(textFor(l),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.caption.copyWith(color: fg, fontWeight: FontWeight.w700, fontSize: 12, height: 1.2)),
        ),
      ]),
    );
  }
}
