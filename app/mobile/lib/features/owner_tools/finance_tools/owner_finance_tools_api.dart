import '../../../core/providers/smooth_cache.dart';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/providers/api_provider.dart';
import 'owner_tools_common.dart';

/// Receipts, refunds, dues and day-end reconciliation (`/payments/*` in app/api/app/api/v1/payments.py).
/// The API enforces `payments.view` / `payments.manage`; refunds are appended as new records and
/// never edit the original payment row's amount.
class OwnerFinanceToolsApi {
  OwnerFinanceToolsApi(this._api);
  final ApiClient _api;

  /// GET /payments/ — the gym's latest payments (owner/staff see the whole gym).
  Future<List<PaymentRow>> payments() async {
    final res = await _api.get<List<dynamic>>('/payments/');
    return (res.data ?? const []).map((e) => PaymentRow.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  /// GET /payments/{id}/receipt.pdf
  Future<Uint8List> receiptPdf(String paymentId) => fetchBytes(_api, '/payments/$paymentId/receipt.pdf');

  /// GET /payments/{id}/refunds
  Future<List<RefundRow>> refunds(String paymentId) async {
    final res = await _api.get<List<dynamic>>('/payments/$paymentId/refunds');
    return (res.data ?? const []).map((e) => RefundRow.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  /// POST /payments/{id}/refunds — body matches `RefundCreate` (amount, reason, method, reference).
  Future<RefundRow> refund(String paymentId,
      {required double amount, required String reason, required String method, String? reference}) async {
    final res = await _api.post<Map<String, dynamic>>('/payments/$paymentId/refunds', data: {
      'amount': amount,
      'reason': reason,
      'method': method,
      if (reference != null && reference.isNotEmpty) 'reference': reference,
    });
    return RefundRow.fromJson(res.data!);
  }

  /// GET /payments/dues/outstanding
  Future<DuesSummary> dues() async {
    final res = await _api.get<Map<String, dynamic>>('/payments/dues/outstanding');
    return DuesSummary.fromJson(res.data ?? const {});
  }

  /// POST /payments/dues/remind — returns the summary line and per-member reasons for anything missed.
  /// [section] limits the reminder to one member section (e.g. "day_scholar").
  Future<({String summary, List<String> notes})> remindDues({List<String> memberIds = const [], int minDaysOverdue = 0, String? section}) async {
    final res = await _api.post<Map<String, dynamic>>('/payments/dues/remind', data: {
      'member_ids': memberIds,
      'min_days_overdue': minDaysOverdue,
      if (section != null) 'member_category': section,
    });
    final d = res.data ?? const {};
    final queued = asInt(d['queued']);
    final again = asInt(d['already_reminded_today']);
    final notes = <String>[
      for (final r in (d['results'] as List? ?? const []))
        if (r is Map && (r['reason'] != null || (r['notes'] as List? ?? const []).isNotEmpty))
          '${r['name'] ?? 'Member'}: ${r['reason'] ?? (r['notes'] as List).join('; ')}',
    ];
    final summary = 'Reminder sent to $queued member${queued == 1 ? '' : 's'}'
        '${again > 0 ? ' · $again already reminded today' : ''}.';
    return (summary: summary, notes: notes);
  }

  /// POST /payments/dues/remind/test — sends the reminder to you only, so you see what members get.
  Future<({String subject, String body, bool whatsappReady, String whatsappHow})> testReminder() async {
    final res = await _api.post<Map<String, dynamic>>('/payments/dues/remind/test');
    final d = res.data ?? const {};
    final wa = (d['whatsapp'] as Map?) ?? const {};
    return (
      subject: '${d['subject'] ?? ''}',
      body: '${d['body'] ?? ''}',
      whatsappReady: wa['ready'] == true,
      whatsappHow: '${wa['how'] ?? ''}',
    );
  }

  /// GET /payments/reconciliation/expected?business_date=YYYY-MM-DD
  Future<ExpectedCollections> expected(DateTime day) async {
    final res = await _api.get<Map<String, dynamic>>('/payments/reconciliation/expected',
        queryParameters: {'business_date': isoDay(day)});
    return ExpectedCollections.fromJson(res.data ?? const {});
  }

  /// POST /payments/reconciliation/close — body matches `ReconciliationClose`.
  Future<DayCloseRecord> closeDay(DateTime day, Map<String, double> counted, {String? notes}) async {
    final res = await _api.post<Map<String, dynamic>>('/payments/reconciliation/close', data: {
      'business_date': isoDay(day),
      'counted': counted,
      if (notes != null && notes.isNotEmpty) 'notes': notes,
    });
    return DayCloseRecord.fromJson(res.data!);
  }

  /// POST /payments/reconciliation/reopen — body matches `ReconciliationReopen`. The closed count stays in
  /// the history, marked reopened.
  Future<void> reopenDay(DateTime day, String reason) => _api.post<Map<String, dynamic>>(
      '/payments/reconciliation/reopen',
      data: {'business_date': isoDay(day), 'reason': reason});

  /// GET /payments/reconciliation/history
  Future<List<DayCloseRecord>> history() async {
    final res = await _api.get<List<dynamic>>('/payments/reconciliation/history');
    return (res.data ?? const []).map((e) => DayCloseRecord.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }
}

Map<String, double> _moneyMap(Object? v) =>
    v is Map ? {for (final e in v.entries) e.key.toString(): asDouble(e.value)} : const {};

class PaymentRow {
  const PaymentRow({
    required this.id,
    required this.memberId,
    required this.amount,
    required this.method,
    required this.status,
    required this.paidAt,
    this.receiptNumber,
    this.refundedAmount = 0,
    this.transactionRef,
    this.notes,
  });

  final String id;
  final String memberId;
  final double amount;
  final String method;
  final String status;
  final DateTime? paidAt;
  final String? receiptNumber;
  final double refundedAmount;
  final String? transactionRef;
  final String? notes;

  double get refundable => (amount - refundedAmount).clamp(0, double.infinity).toDouble();

  /// Only completed payments have receipts and can be refunded (finance_ops.refund_payment).
  bool get isCompleted => status == 'success' || status == 'refunded';
  bool get canRefund => isCompleted && refundable > 0.004;

  factory PaymentRow.fromJson(Map<String, dynamic> j) => PaymentRow(
        id: j['id'].toString(),
        memberId: j['member_id']?.toString() ?? '',
        amount: asDouble(j['amount']),
        method: j['method']?.toString() ?? '',
        status: j['status']?.toString() ?? '',
        paidAt: parseDay(j['paid_at']),
        receiptNumber: j['receipt_number'] as String?,
        refundedAmount: asDouble(j['refunded_amount']),
        transactionRef: j['transaction_ref'] as String?,
        notes: j['notes'] as String?,
      );
}

class RefundRow {
  const RefundRow({
    required this.id,
    required this.amount,
    required this.method,
    required this.reason,
    required this.status,
    required this.processedAt,
    this.reference,
  });

  final String id;
  final double amount;
  final String method;
  final String reason;
  final String status;
  final DateTime? processedAt;
  final String? reference;

  factory RefundRow.fromJson(Map<String, dynamic> j) => RefundRow(
        id: j['id'].toString(),
        amount: asDouble(j['amount']),
        method: j['method']?.toString() ?? '',
        reason: j['reason']?.toString() ?? '',
        status: j['status']?.toString() ?? '',
        processedAt: parseDay(j['processed_at']),
        reference: j['reference'] as String?,
      );
}

class DueRow {
  const DueRow({
    required this.invoiceId,
    required this.invoiceNumber,
    this.memberId = '',
    required this.memberName,
    this.phone,
    required this.total,
    required this.paid,
    required this.balance,
    this.dueDate,
    required this.daysOverdue,
    this.memberCategory = 'general',
  });

  /// The member's section key (e.g. "day_scholar").
  final String memberCategory;
  final String invoiceId;
  final String invoiceNumber;
  final String memberId;
  final String memberName;
  final String? phone;
  final double total;
  final double paid;
  final double balance;
  final DateTime? dueDate;
  final int daysOverdue;

  factory DueRow.fromJson(Map<String, dynamic> j) => DueRow(
        invoiceId: j['invoice_id'].toString(),
        invoiceNumber: j['invoice_number']?.toString() ?? '',
        memberId: j['member_id']?.toString() ?? '',
        memberName: j['member_name']?.toString() ?? 'Member',
        memberCategory: (j['member_category'] as String?) ?? 'general',
        phone: j['phone'] as String?,
        total: asDouble(j['total']),
        paid: asDouble(j['paid']),
        balance: asDouble(j['balance']),
        dueDate: parseDay(j['due_date']),
        daysOverdue: (j['days_overdue'] as num?)?.toInt() ?? 0,
      );
}

class DuesSummary {
  const DuesSummary({required this.total, required this.byAge, required this.items});
  final double total;
  final Map<String, double> byAge;
  final List<DueRow> items;

  factory DuesSummary.fromJson(Map<String, dynamic> j) => DuesSummary(
        total: asDouble(j['total']),
        byAge: _moneyMap(j['by_age']),
        items: ((j['items'] as List?) ?? const [])
            .map((e) => DueRow.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
}

class ExpectedCollections {
  const ExpectedCollections({required this.expected, required this.total});
  final Map<String, double> expected;
  final double total;

  factory ExpectedCollections.fromJson(Map<String, dynamic> j) =>
      ExpectedCollections(expected: _moneyMap(j['expected']), total: asDouble(j['total']));
}

class DayCloseRecord {
  const DayCloseRecord({
    required this.id,
    required this.businessDate,
    required this.expected,
    required this.counted,
    required this.variance,
    required this.totalExpected,
    required this.totalCounted,
    required this.totalVariance,
    required this.status,
    this.notes,
    this.closedAt,
  });

  final String id;
  final DateTime? businessDate;
  final Map<String, double> expected;
  final Map<String, double> counted;
  final Map<String, double> variance;
  final double totalExpected;
  final double totalCounted;
  final double totalVariance;
  final String status;
  final String? notes;
  final DateTime? closedAt;

  bool get balanced => totalVariance.abs() < 0.005;

  factory DayCloseRecord.fromJson(Map<String, dynamic> j) => DayCloseRecord(
        id: j['id'].toString(),
        businessDate: parseDay(j['business_date']),
        expected: _moneyMap(j['expected']),
        counted: _moneyMap(j['counted']),
        variance: _moneyMap(j['variance']),
        totalExpected: asDouble(j['total_expected']),
        totalCounted: asDouble(j['total_counted']),
        totalVariance: asDouble(j['total_variance']),
        status: j['status']?.toString() ?? 'closed',
        notes: j['notes'] as String?,
        closedAt: parseDay(j['closed_at']),
      );
}

final ownerFinanceToolsApiProvider =
    Provider<OwnerFinanceToolsApi>((ref) => OwnerFinanceToolsApi(ref.watch(apiClientProvider)));

final ownerPaymentsProvider =
    FutureProvider.autoDispose<List<PaymentRow>>((ref) => (ref..smooth()).watch(ownerFinanceToolsApiProvider).payments());

final ownerDuesProvider =
    FutureProvider.autoDispose<DuesSummary>((ref) => (ref..smooth()).watch(ownerFinanceToolsApiProvider).dues());

final ownerDayCloseHistoryProvider =
    FutureProvider.autoDispose<List<DayCloseRecord>>((ref) => (ref..smooth()).watch(ownerFinanceToolsApiProvider).history());

final ownerPaymentRefundsProvider = FutureProvider.autoDispose
    .family<List<RefundRow>, String>((ref, id) => (ref..smooth()).watch(ownerFinanceToolsApiProvider).refunds(id));

final ownerExpectedProvider = FutureProvider.autoDispose
    .family<ExpectedCollections, DateTime>((ref, day) => (ref..smooth()).watch(ownerFinanceToolsApiProvider).expected(day));
