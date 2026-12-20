import '../../../core/providers/smooth_cache.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_error.dart';
import '../../../core/providers/api_provider.dart';

/// A group members belong to: built-in (General, Hosteller, Day scholar, Staff) or one the gym
/// created (e.g. "Day scholar 18-21"). Stored on the member as `member_category` = [key].
class MemberSection {
  final String key;
  final String label;
  final bool feeExempt;
  final bool builtin;
  final bool isActive;

  /// Monthly fee for members of this section (used instead of the plan price when approving a
  /// join request); null = the plan price applies.
  final double? feeAmount;

  const MemberSection(
      {required this.key, required this.label, this.feeExempt = false, this.builtin = false, this.isActive = true, this.feeAmount});

  factory MemberSection.fromJson(Map<String, dynamic> j) => MemberSection(
        key: j['key'].toString(),
        label: j['label']?.toString() ?? j['key'].toString(),
        feeExempt: j['fee_exempt'] == true,
        builtin: j['builtin'] == true,
        isActive: j['is_active'] != false,
        feeAmount: (j['fee_amount'] as num?)?.toDouble(),
      );

  /// Used when the list can't be loaded, so pickers still offer the built-ins.
  static const builtins = [
    MemberSection(key: 'general', label: 'General', builtin: true),
    MemberSection(key: 'hosteller', label: 'Hosteller', feeExempt: true, builtin: true),
    MemberSection(key: 'day_scholar', label: 'Day scholar', builtin: true),
    MemberSection(key: 'staff', label: 'Staff', builtin: true),
  ];

  /// Display name for a stored key, e.g. "day_scholar_18_21" when the section is unknown.
  static String labelFor(String? key, List<MemberSection> sections) {
    if (key == null || key.isEmpty) return 'General';
    for (final s in sections) {
      if (s.key == key) return s.label;
    }
    final words = key.replaceAll('_', ' ');
    return words[0].toUpperCase() + words.substring(1);
  }
}

class MemberSectionsApi {
  MemberSectionsApi(this._api);
  final ApiClient _api;

  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on DioException catch (e) {
      throw ApiError.fromDioException(e);
    }
  }

  Future<List<MemberSection>> list({bool includeArchived = false}) => _guard(() async {
        final res = await _api.get('/member-sections', queryParameters: {if (includeArchived) 'include_archived': true});
        return [for (final s in res.data as List) MemberSection.fromJson(Map<String, dynamic>.from(s as Map))];
      });

  Future<MemberSection> create(String label, {bool feeExempt = false, double? feeAmount}) => _guard(() async {
        final res = await _api.post('/member-sections',
            data: {'label': label, 'fee_exempt': feeExempt, if (!feeExempt && feeAmount != null) 'fee_amount': feeAmount});
        return MemberSection.fromJson(Map<String, dynamic>.from(res.data as Map));
      });

  /// [clearFee] sets the fee back to "plan price" (sends `fee_amount: null`).
  Future<MemberSection> update(String key,
          {String? label, bool? feeExempt, bool? isActive, double? feeAmount, bool clearFee = false}) =>
      _guard(() async {
        final res = await _api.dio.put('/member-sections/$key', data: {
          if (label != null) 'label': label,
          if (feeExempt != null) 'fee_exempt': feeExempt,
          if (isActive != null) 'is_active': isActive,
          if (feeAmount != null) 'fee_amount': feeAmount,
          if (clearFee && feeAmount == null) 'fee_amount': null,
        });
        return MemberSection.fromJson(Map<String, dynamic>.from(res.data as Map));
      });
}

final memberSectionsApiProvider = Provider<MemberSectionsApi>((ref) => MemberSectionsApi(ref.watch(apiClientProvider)));

/// Active sections (built-ins first). Falls back to the built-ins if the request fails.
final memberSectionsProvider = FutureProvider.autoDispose<List<MemberSection>>((ref) async {
  ref.smooth();
  try {
    return await ref.watch(memberSectionsApiProvider).list();
  } catch (_) {
    return MemberSection.builtins;
  }
});
