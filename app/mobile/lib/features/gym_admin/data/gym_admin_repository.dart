import '../../../core/providers/smooth_cache.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_endpoints.dart';
import '../../../core/api/api_error.dart';
import '../../../core/providers/api_provider.dart';

/// Owner/staff screens moved over from the web dashboard (payments review, plan management).
/// Typed against the API's own field names (`duration_months`, `features` as text).

class GymPlan {
  final String id;
  final String name;
  final String? description;
  final int durationMonths;
  final double price;
  final String? features; // one per line
  final bool isActive;
  final int? classCredits;
  final int? guestPasses;

  const GymPlan({
    required this.id,
    required this.name,
    this.description,
    required this.durationMonths,
    required this.price,
    this.features,
    required this.isActive,
    this.classCredits,
    this.guestPasses,
  });

  factory GymPlan.fromJson(Map<String, dynamic> j) => GymPlan(
        id: j['id'].toString(),
        name: j['name']?.toString() ?? '',
        description: j['description'] as String?,
        durationMonths: (j['duration_months'] as num?)?.toInt() ?? 1,
        price: (j['price'] as num?)?.toDouble() ?? 0,
        features: j['features'] as String?,
        isActive: j['is_active'] as bool? ?? true,
        classCredits: (j['class_credits'] as num?)?.toInt(),
        guestPasses: (j['guest_passes'] as num?)?.toInt(),
      );
}

class PaymentSubmission {
  final String id;
  final String memberId;
  final String? memberName;
  final String? memberPhone;
  final String? invoiceNumber;
  final double? invoiceTotal;
  final String? planName;
  final double amount;
  final String currency;
  final String method;
  final String? transactionRef;
  final String? referenceCode;
  final DateTime? paymentDate;
  final DateTime? submittedAt;
  final String? receiptFilename;
  final String? receiptContentType;
  final String status; // pending_review | approved | rejected | cancelled
  final String? notes;
  final String? rejectionReason;

  /// Things to check before approving, from reading the screenshot (amount differs from the dues,
  /// UTR differs or was already used…). Empty when nothing stood out or it wasn't read.
  final List<String> proofFlags;

  /// What was read from the screenshot, e.g. "₹1,500 · UTR 412345678901 · 2026-12-01".
  final String? proofRead;

  const PaymentSubmission({
    required this.id,
    required this.memberId,
    this.memberName,
    this.memberPhone,
    this.invoiceNumber,
    this.invoiceTotal,
    this.planName,
    required this.amount,
    required this.currency,
    required this.method,
    this.transactionRef,
    this.referenceCode,
    this.paymentDate,
    this.submittedAt,
    this.receiptFilename,
    this.receiptContentType,
    required this.status,
    this.notes,
    this.rejectionReason,
    this.proofFlags = const [],
    this.proofRead,
  });

  static String? _readLine(Map? read) {
    if (read == null || read['read'] != true) return null;
    final amount = (read['amount'] as num?)?.toDouble();
    final parts = [
      if (amount != null) '₹${amount.toStringAsFixed(amount.truncateToDouble() == amount ? 0 : 2)}',
      if (read['utr'] != null) 'UTR ${read['utr']}',
      if (read['paid_on'] != null) '${read['paid_on']}',
      if (read['payee'] != null) 'to ${read['payee']}',
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  bool get hasReceipt => receiptFilename != null && receiptFilename!.isNotEmpty;
  bool get isPending => status == 'pending_review';

  factory PaymentSubmission.fromJson(Map<String, dynamic> j) => PaymentSubmission(
        id: j['id'].toString(),
        memberId: j['member_id']?.toString() ?? '',
        memberName: j['member_name'] as String?,
        memberPhone: j['member_phone'] as String?,
        invoiceNumber: j['invoice_number'] as String?,
        invoiceTotal: (j['invoice_total'] as num?)?.toDouble(),
        planName: j['membership_plan_name'] as String?,
        amount: (j['amount'] as num?)?.toDouble() ?? 0,
        currency: j['currency']?.toString() ?? 'INR',
        method: j['payment_method']?.toString() ?? '',
        transactionRef: j['transaction_ref'] as String?,
        referenceCode: j['reference_code'] as String?,
        paymentDate: DateTime.tryParse(j['payment_date']?.toString() ?? '')?.toLocal(),
        submittedAt: DateTime.tryParse(j['created_at']?.toString() ?? '')?.toLocal(),
        receiptFilename: j['receipt_filename'] as String?,
        receiptContentType: j['receipt_content_type'] as String?,
        status: j['status']?.toString() ?? 'pending_review',
        notes: j['notes'] as String?,
        rejectionReason: j['rejection_reason'] as String?,
        proofFlags: [
          for (final f in (j['proof_check'] is Map ? (j['proof_check']['flags'] as List? ?? const []) : const []))
            if (f is Map && f['message'] != null) f['message'].toString(),
        ],
        proofRead: _readLine(j['proof_check'] is Map ? j['proof_check']['read'] as Map? : null),
      );
}

class GymAdminRepository {
  GymAdminRepository(this._api);
  final ApiClient _api;

  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on DioException catch (e) {
      throw ApiError.fromDioException(e);
    }
  }

  // Plans
  Future<List<GymPlan>> plans() => _guard(() async {
        final res = await _api.get(ApiEndpoints.membershipPlans);
        return [for (final p in res.data as List) GymPlan.fromJson(Map<String, dynamic>.from(p as Map))];
      });

  Future<GymPlan> createPlan(Map<String, dynamic> body) => _guard(() async {
        final res = await _api.post(ApiEndpoints.membershipPlans, data: body);
        return GymPlan.fromJson(Map<String, dynamic>.from(res.data as Map));
      });

  Future<GymPlan> updatePlan(String id, Map<String, dynamic> body) => _guard(() async {
        final res = await _api.dio.put('${ApiEndpoints.membershipPlans}/$id', data: body);
        return GymPlan.fromJson(Map<String, dynamic>.from(res.data as Map));
      });

  /// Plans with membership history are deactivated by the server, never deleted. Returns its message.
  Future<String> removePlan(String id) => _guard(() async {
        final res = await _api.delete('${ApiEndpoints.membershipPlans}/$id');
        return (res.data is Map ? (res.data as Map)['message']?.toString() : null) ?? 'Plan removed.';
      });

  // Manual payment submissions
  Future<List<PaymentSubmission>> submissions({String? status, String? search}) => _guard(() async {
        final res = await _api.get('/payments/submissions', queryParameters: {
          if (status != null) 'status': status,
          if (search != null && search.isNotEmpty) 'search': search,
          'limit': 100,
        });
        return [for (final s in res.data as List) PaymentSubmission.fromJson(Map<String, dynamic>.from(s as Map))];
      });

  Future<List<int>> receipt(String id) => _guard(() async {
        final res = await _api.dio.get<List<int>>('/payments/submissions/$id/receipt', options: Options(responseType: ResponseType.bytes));
        return res.data ?? const [];
      });

  Future<void> approve(String id) => _guard(() => _api.post('/payments/submissions/$id/approve'));

  /// Each proof is approved on its own; returns how many went through and how many could not.
  Future<(int, int)> approveAll(List<String> ids) => _guard(() async {
        final r = (await _api.post('/payments/submissions/bulk-approve', data: {'submission_ids': ids})).data as Map;
        return ((r['approved'] as List).length, (r['failed'] as List).length);
      });

  Future<void> reject(String id, String reason) =>
      _guard(() => _api.post('/payments/submissions/$id/reject', data: {'decision': 'reject', 'rejection_reason': reason}));

  // Join requests (someone scanned the gym's code)
  Future<List<JoinRequest>> pendingJoinRequests() => _guard(() async {
        final res = await _api.get('/invitations/join-requests', queryParameters: {'status_filter': 'pending'});
        final items = (res.data as Map)['items'] as List? ?? const [];
        return [for (final r in items) JoinRequest.fromJson(Map<String, dynamic>.from(r as Map))];
      });

  /// [setup]: plan, joining/due dates, dues, trainer and category applied while approving
  /// (`JoinApproval` in app/api/app/api/v1/invitations.py). Null approves only.
  Future<void> approveJoin(String id, {Map<String, dynamic>? setup}) =>
      _guard(() => _api.post('/invitations/join-requests/$id/approve', data: setup));

  Future<void> declineJoin(String id) => _guard(() => _api.post('/invitations/join-requests/$id/decline'));
}

class JoinRequest {
  final String id;
  final String? name;
  final String? email;
  final String? phone;
  final String? message;
  final DateTime? createdAt;
  final String role; // member | trainer

  const JoinRequest({required this.id, this.name, this.email, this.phone, this.message, this.createdAt, this.role = 'member'});

  factory JoinRequest.fromJson(Map<String, dynamic> j) => JoinRequest(
        id: j['id'].toString(),
        name: j['user_name'] as String?,
        email: j['user_email'] as String?,
        phone: j['user_phone'] as String?,
        message: j['message'] as String?,
        createdAt: DateTime.tryParse(j['created_at']?.toString() ?? '')?.toLocal(),
        role: j['requested_role']?.toString() ?? 'member',
      );
}

final joinRequestsProvider =
    FutureProvider.autoDispose<List<JoinRequest>>((ref) => (ref..smooth()).watch(gymAdminRepositoryProvider).pendingJoinRequests());

final gymAdminRepositoryProvider = Provider<GymAdminRepository>((ref) => GymAdminRepository(ref.watch(apiClientProvider)));

final gymPlansProvider = FutureProvider.autoDispose<List<GymPlan>>((ref) => (ref..smooth()).watch(gymAdminRepositoryProvider).plans());

final paymentSubmissionsProvider = FutureProvider.autoDispose.family<List<PaymentSubmission>, ({String? status, String search})>(
  (ref, q) => (ref..smooth()).watch(gymAdminRepositoryProvider).submissions(status: q.status, search: q.search),
);
