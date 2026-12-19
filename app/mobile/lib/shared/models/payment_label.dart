/// Paid status staff see next to a member's photo. Worked out by the API
/// (services/payment_status.py); null when the signed-in person may not see payments.
class PaymentLabel {
  final String status; // paid | due | expired | no_plan | exempt
  final double amountDue;
  final bool overdue;

  const PaymentLabel({required this.status, this.amountDue = 0, this.overdue = false});

  static PaymentLabel? fromJson(Object? json) {
    if (json is! Map || json['status'] == null) return null;
    return PaymentLabel(
      status: json['status'].toString(),
      amountDue: (json['amount_due'] as num?)?.toDouble() ?? 0,
      overdue: json['overdue'] == true,
    );
  }
}
