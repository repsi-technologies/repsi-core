import '../../../core/providers/smooth_cache.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/providers/api_provider.dart';

/// Gym profile, rename and REPSI subscription endpoints (app/api/app/api/v1/workspaces.py and
/// saas_billing.py). The workspace is always the caller's active one: the API scopes by the
/// `X-Workspace-ID` header the client adds, never by anything in the body.
class OwnerSettingsApi {
  OwnerSettingsApi(this._api);
  final ApiClient _api;

  /// GET /workspaces/{id}: accepts the id or the slug, 404 unless it is the caller's workspace.
  Future<GymProfile> profile(String slugOrId) async {
    final res = await _api.get<Map<String, dynamic>>('/workspaces/${Uri.encodeComponent(slugOrId)}');
    return GymProfile.fromJson(res.data!);
  }

  /// PUT /workspaces/{id} (WorkspaceUpdate): owners/admins only. Name changes go through [rename].
  Future<GymProfile> updateProfile(String slugOrId, {
    required String phone,
    required String email,
    required String address,
    required String city,
  }) async {
    final res = await _api.put<Map<String, dynamic>>('/workspaces/${Uri.encodeComponent(slugOrId)}', data: {
      'phone': phone,
      'email': email,
      'address': address,
      'city': city,
    });
    return GymProfile.fromJson(res.data!);
  }

  /// GET /workspaces/rename-eligibility: the 30-day rename cooldown.
  Future<RenameEligibility> renameEligibility() async =>
      RenameEligibility.fromJson((await _api.get<Map<String, dynamic>>('/workspaces/rename-eligibility')).data!);

  /// GET /workspaces/check-name?name=: availability + moderation, ignoring the gym's own name.
  Future<NameCheck> checkName(String name) async => NameCheck.fromJson(
      (await _api.get<Map<String, dynamic>>('/workspaces/check-name', queryParameters: {'name': name})).data!);

  /// PATCH /workspaces/rename {new_name}: owner only, enforces cooldown and moderation server-side.
  Future<({String name, RenameEligibility? eligibility})> rename(String newName) async {
    final data = (await _api.patch<Map<String, dynamic>>('/workspaces/rename', data: {'new_name': newName})).data!;
    final elig = data['eligibility'];
    return (
      name: data['name']?.toString() ?? newName,
      eligibility: elig is Map ? RenameEligibility.fromJson(Map<String, dynamic>.from(elig)) : null,
    );
  }

  /// GET /workspaces/billing: plan, status, usage meters and platform invoices (owners/admins).
  Future<GymBilling> billing() async =>
      GymBilling.fromJson((await _api.get<Map<String, dynamic>>('/workspaces/billing')).data!);

  /// GET /saas-billing/config: whether online plan checkout (repsi.app/pay) is open.
  Future<bool> checkoutEnabled() async {
    final res = await _api.get<Map<String, dynamic>>('/saas-billing/config');
    return res.data?['enabled'] == true;
  }

  /// POST /saas-billing/handoff: a one-time link (5 minutes) that opens the payment page already
  /// signed in as this owner, for this gym.
  Future<Uri> checkoutLink() async {
    final res = await _api.post<Map<String, dynamic>>('/saas-billing/handoff');
    return Uri.parse(res.data!['url'] as String);
  }

  /// POST /workspaces/deregister: owner only; the server checks the typed name against the gym's.
  Future<void> closeGym({required String typedName, String? reason}) =>
      _api.post<Map<String, dynamic>>('/workspaces/deregister', data: {
        'gym_name_confirmation': typedName,
        if (reason != null && reason.isNotEmpty) 'reason': reason,
      });
}

String? _str(Object? v) {
  final s = v?.toString();
  return s == null || s.isEmpty ? null : s;
}

class GymProfile {
  const GymProfile({
    required this.id,
    required this.name,
    required this.slug,
    this.logoUrl,
    this.phone,
    this.email,
    this.address,
    this.city,
    this.country,
  });

  final String id;
  final String name;
  final String slug;
  final String? logoUrl;
  final String? phone;
  final String? email;
  final String? address;
  final String? city;
  final String? country;

  factory GymProfile.fromJson(Map<String, dynamic> j) => GymProfile(
        id: j['id'].toString(),
        name: j['name']?.toString() ?? '',
        slug: j['slug']?.toString() ?? '',
        logoUrl: _str(j['logo_url']),
        phone: _str(j['phone']),
        email: _str(j['email']),
        address: _str(j['address']),
        city: _str(j['city']),
        country: _str(j['country']),
      );
}

class RenameEligibility {
  const RenameEligibility({required this.canRename, required this.message, this.nextAvailableAt, this.daysRemaining = 0});
  final bool canRename;
  final String message;
  final DateTime? nextAvailableAt;
  final int daysRemaining;

  factory RenameEligibility.fromJson(Map<String, dynamic> j) => RenameEligibility(
        canRename: j['can_rename'] != false,
        message: j['message']?.toString() ?? '',
        nextAvailableAt: DateTime.tryParse(j['next_available_change_at']?.toString() ?? ''),
        daysRemaining: (j['days_remaining'] as num?)?.toInt() ?? 0,
      );
}

class NameCheck {
  const NameCheck({required this.available, required this.status, required this.message});
  final bool available;
  final String status; // AVAILABLE | TAKEN | RESTRICTED | ...
  final String message;

  factory NameCheck.fromJson(Map<String, dynamic> j) => NameCheck(
        available: j['available'] == true,
        status: j['status']?.toString() ?? '',
        message: j['message']?.toString() ?? '',
      );
}

class UsageMeter {
  const UsageMeter({required this.current, this.limit, required this.percentage, required this.unlimited,
      required this.warning, required this.reached});
  final int current;
  final int? limit;
  final double percentage;
  final bool unlimited;
  final bool warning;
  final bool reached;

  factory UsageMeter.fromJson(Map<String, dynamic> j) => UsageMeter(
        current: (j['current'] as num?)?.toInt() ?? 0,
        limit: (j['limit'] as num?)?.toInt(),
        percentage: (j['percentage'] as num?)?.toDouble() ?? 0,
        unlimited: j['unlimited'] == true,
        warning: j['warning_triggered'] == true,
        reached: j['limit_reached'] == true,
      );
}

class BillingInvoiceRow {
  const BillingInvoiceRow({required this.id, this.date, required this.amount, required this.status});
  final String id;
  final String? date;
  final String amount;
  final String status;

  factory BillingInvoiceRow.fromJson(Map<String, dynamic> j) => BillingInvoiceRow(
        id: j['id']?.toString() ?? '',
        date: _str(j['date']),
        amount: j['amount']?.toString() ?? '',
        status: j['status']?.toString() ?? '',
      );
}

class GymBilling {
  const GymBilling({
    required this.planName,
    required this.status,
    this.price,
    required this.currency,
    required this.interval,
    this.nextBillingDate,
    this.trialEndsAt,
    required this.isComplimentary,
    required this.cancelAtPeriodEnd,
    required this.usage,
    required this.invoices,
  });

  final String planName;
  final String status;
  final num? price;
  final String currency;
  final String interval;
  final DateTime? nextBillingDate;
  final DateTime? trialEndsAt;
  final bool isComplimentary;
  final bool cancelAtPeriodEnd;
  final Map<String, UsageMeter> usage;
  final List<BillingInvoiceRow> invoices;

  factory GymBilling.fromJson(Map<String, dynamic> j) {
    final plan = Map<String, dynamic>.from((j['plan'] as Map?) ?? const {});
    final usage = Map<String, dynamic>.from((j['usage'] as Map?) ?? const {});
    return GymBilling(
      planName: plan['name']?.toString() ?? 'Plan',
      status: plan['status']?.toString() ?? '',
      price: plan['price_inr'] as num?,
      currency: plan['currency']?.toString() ?? 'INR',
      interval: plan['interval']?.toString() ?? 'month',
      nextBillingDate: DateTime.tryParse(plan['next_billing_date']?.toString() ?? ''),
      trialEndsAt: DateTime.tryParse(plan['trial_ends_at']?.toString() ?? ''),
      isComplimentary: plan['is_complimentary'] == true,
      cancelAtPeriodEnd: plan['cancel_at_period_end'] == true,
      usage: {
        for (final e in usage.entries)
          if (e.value is Map) e.key: UsageMeter.fromJson(Map<String, dynamic>.from(e.value as Map)),
      },
      invoices: ((j['invoices'] as List?) ?? const [])
          .map((e) => BillingInvoiceRow.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }
}

final ownerSettingsApiProvider = Provider<OwnerSettingsApi>((ref) => OwnerSettingsApi(ref.watch(apiClientProvider)));

final ownerGymProfileProvider =
    FutureProvider.autoDispose.family<GymProfile, String>((ref, slug) => (ref..smooth()).watch(ownerSettingsApiProvider).profile(slug));

final ownerRenameEligibilityProvider =
    FutureProvider.autoDispose<RenameEligibility>((ref) => (ref..smooth()).watch(ownerSettingsApiProvider).renameEligibility());

final ownerBillingProvider = FutureProvider.autoDispose<GymBilling>((ref) => (ref..smooth()).watch(ownerSettingsApiProvider).billing());

final ownerCheckoutEnabledProvider =
    FutureProvider.autoDispose<bool>((ref) => (ref..smooth()).watch(ownerSettingsApiProvider).checkoutEnabled());
