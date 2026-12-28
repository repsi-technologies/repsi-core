import '../../../core/providers/smooth_cache.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/providers/api_provider.dart';
import '../finance_tools/owner_tools_common.dart';

/// Discount coupons (`/offers/coupons*` in app/api/app/api/v1/offers.py, needs `plans.manage`).
/// Coupons are never deleted: they are deactivated, so past redemptions keep pointing at them.
class OwnerOffersApi {
  OwnerOffersApi(this._api);
  final ApiClient _api;

  /// GET /offers/coupons?include_inactive=
  Future<List<Coupon>> list({bool includeInactive = true}) async {
    final res = await _api.get<List<dynamic>>('/offers/coupons',
        queryParameters: {'include_inactive': includeInactive});
    return (res.data ?? const []).map((e) => Coupon.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  /// POST /offers/coupons — body matches `CouponCreate`.
  Future<Coupon> create(Map<String, dynamic> body) async {
    final res = await _api.post<Map<String, dynamic>>('/offers/coupons', data: body);
    return Coupon.fromJson(res.data!);
  }

  /// PATCH /offers/coupons/{id} — body matches `CouponUpdate` (only the fields being changed).
  Future<Coupon> update(String id, Map<String, dynamic> changes) async {
    final res = await _api.patch<Map<String, dynamic>>('/offers/coupons/$id', data: changes);
    return Coupon.fromJson(res.data!);
  }
}

class Coupon {
  const Coupon({
    required this.id,
    required this.code,
    this.description,
    required this.discountType,
    required this.discountValue,
    this.maxDiscount,
    this.minAmount,
    this.validFrom,
    this.validUntil,
    this.maxRedemptions,
    required this.maxPerMember,
    required this.newMembersOnly,
    required this.isActive,
    required this.redemptions,
  });

  final String id;
  final String code;
  final String? description;
  final String discountType; // percent | flat
  final double discountValue;
  final double? maxDiscount;
  final double? minAmount;
  final DateTime? validFrom;
  final DateTime? validUntil;
  final int? maxRedemptions;
  final int maxPerMember;
  final bool newMembersOnly;
  final bool isActive;
  final int redemptions;

  bool get isPercent => discountType == 'percent';

  String get discountLabel {
    final value = isPercent ? '${_trim(discountValue)}% off' : '${formatMoney(discountValue)} off';
    return maxDiscount != null && isPercent ? '$value, up to ${formatMoney(maxDiscount!)}' : value;
  }

  CouponState stateOn(DateTime today) {
    final day = DateTime(today.year, today.month, today.day);
    if (!isActive) return CouponState.inactive;
    if (validUntil != null && validUntil!.isBefore(day)) return CouponState.expired;
    if (maxRedemptions != null && redemptions >= maxRedemptions!) return CouponState.usedUp;
    if (validFrom != null && validFrom!.isAfter(day)) return CouponState.scheduled;
    return CouponState.live;
  }

  static String _trim(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  factory Coupon.fromJson(Map<String, dynamic> j) => Coupon(
        id: j['id'].toString(),
        code: j['code']?.toString() ?? '',
        description: j['description'] as String?,
        discountType: j['discount_type']?.toString() ?? 'percent',
        discountValue: asDouble(j['discount_value']),
        maxDiscount: j['max_discount'] == null ? null : asDouble(j['max_discount']),
        minAmount: j['min_amount'] == null ? null : asDouble(j['min_amount']),
        validFrom: parseDay(j['valid_from']),
        validUntil: parseDay(j['valid_until']),
        maxRedemptions: (j['max_redemptions'] as num?)?.toInt(),
        maxPerMember: (j['max_per_member'] as num?)?.toInt() ?? 1,
        newMembersOnly: j['new_members_only'] as bool? ?? false,
        isActive: j['is_active'] as bool? ?? true,
        redemptions: (j['redemptions'] as num?)?.toInt() ?? 0,
      );
}

enum CouponState { live, scheduled, expired, usedUp, inactive }

final ownerOffersApiProvider = Provider<OwnerOffersApi>((ref) => OwnerOffersApi(ref.watch(apiClientProvider)));

/// Every coupon, inactive included; the screen filters locally.
final ownerCouponsProvider =
    FutureProvider.autoDispose<List<Coupon>>((ref) => (ref..smooth()).watch(ownerOffersApiProvider).list(includeInactive: true));
