import '../../../core/providers/smooth_cache.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_error.dart';
import '../../../core/providers/api_provider.dart';

/// Platform admin data from `/superadmin/*`. Every number on the admin screens comes from here;
/// nothing is invented on the device.
Future<T> _get<T>(Ref ref, String path, {Map<String, dynamic>? query}) async {
  try {
    final res = await ref.read(apiClientProvider).get(path, queryParameters: query);
    return res.data as T;
  } on DioException catch (e) {
    throw ApiError.fromDioException(e);
  }
}

final adminOverviewProvider = FutureProvider.autoDispose<Map<String, dynamic>>(
  (ref) async => Map<String, dynamic>.from(await _get<Map>(ref, '/superadmin/overview')),
);

final adminHealthProvider = FutureProvider.autoDispose<Map<String, dynamic>>(
  (ref) async => Map<String, dynamic>.from(await _get<Map>(ref, '/superadmin/system-health')),
);

final adminGymsProvider = FutureProvider.autoDispose.family<List<Map<String, dynamic>>, String>((ref, q) async {
  ref.smooth();
  final list = await _get<List>(ref, '/superadmin/workspaces', query: {if (q.isNotEmpty) 'q': q, 'limit': 200});
  return [for (final e in list) Map<String, dynamic>.from(e as Map)];
});

final adminUsersProvider = FutureProvider.autoDispose.family<List<Map<String, dynamic>>, String>((ref, q) async {
  ref.smooth();
  final list = await _get<List>(ref, '/superadmin/users', query: {if (q.isNotEmpty) 'q': q, 'limit': 200});
  return [for (final e in list) Map<String, dynamic>.from(e as Map)];
});

final adminRevenueProvider = FutureProvider.autoDispose<Map<String, dynamic>>(
  (ref) async => Map<String, dynamic>.from(await _get<Map>(ref, '/superadmin/revenue', query: {'months': 12})),
);
