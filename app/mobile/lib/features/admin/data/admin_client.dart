import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_error.dart';
import '../../../core/api/api_time.dart';
import '../../../core/files/file_export.dart';
import '../../../core/providers/api_provider.dart';

typedef Json = Map<String, dynamic>;

/// One page of a list, with the full count the server sends in `X-Total-Count`.
class AdminPageOf {
  const AdminPageOf(this.rows, this.total, [this.counts = const {}]);
  final List<Json> rows;
  final int? total;

  /// How many there are in each group, for lists that send it.
  final Json counts;
}

/// Calls for the platform team's pages (`/superadmin/...`). The server decides what an admin may do;
/// a refusal is shown, never hidden.
class AdminClient {
  AdminClient(this._api);
  final ApiClient _api;

  /// Empty values and "all" are left out, so a cleared filter is no filter.
  static Map<String, dynamic>? _query(Map<String, dynamic>? query) {
    if (query == null) return null;
    final kept = {
      for (final e in query.entries)
        if (e.value != null && '${e.value}'.isNotEmpty && e.value != 'all') e.key: e.value,
    };
    return kept.isEmpty ? null : kept;
  }

  Future<dynamic> get(String path, [Map<String, dynamic>? query]) async =>
      (await _api.get<dynamic>(path, queryParameters: _query(query))).data;

  Future<Json> map(String path, [Map<String, dynamic>? query]) async => asJson(await get(path, query));

  Future<List<Json>> list(String path, [Map<String, dynamic>? query]) async => asList(await get(path, query));

  Future<AdminPageOf> page(String path, [Map<String, dynamic>? query]) async {
    final res = await _api.get<dynamic>(path, queryParameters: _query(query));
    final counts = res.headers.value('x-group-counts');
    return AdminPageOf(
        asList(res.data), int.tryParse(res.headers.value('x-total-count') ?? ''), counts == null ? const {} : asJson(jsonDecode(counts)));
  }

  Future<dynamic> post(String path, [Object? body]) async => (await _api.post<dynamic>(path, data: body ?? const {})).data;
  Future<dynamic> put(String path, [Object? body]) async => (await _api.put<dynamic>(path, data: body ?? const {})).data;
  Future<dynamic> patch(String path, [Object? body]) async => (await _api.patch<dynamic>(path, data: body ?? const {})).data;
  Future<dynamic> delete(String path, [Object? body]) async => (await _api.delete<dynamic>(path, data: body)).data;

  Future<dynamic> upload(String path, Uint8List bytes, String fileName, String mimeType) async => (await _api.post<dynamic>(path,
          data: FormData.fromMap({
            'file': MultipartFile.fromBytes(bytes, filename: fileName, contentType: DioMediaType.parse(mimeType)),
          })))
      .data;

  /// Saves an export. Returns where it went on phones and computers, null in a browser.
  Future<String?> download(String path, Map<String, dynamic> query, String fileName) async {
    final res = await _api.get<List<int>>(path, queryParameters: _query(query), options: Options(responseType: ResponseType.bytes));
    return saveFile(Uint8List.fromList(res.data ?? const []),
        fileName: fileName,
        mimeType: fileName.endsWith('.csv') ? 'text/csv' : 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
  }
}

final adminClientProvider = Provider<AdminClient>((ref) => AdminClient(ref.watch(apiClientProvider)));

/// The signed-in admin and what they may do.
class AdminMe {
  const AdminMe({required this.id, required this.isRoot, required this.permissions, this.twoFactor = false});
  factory AdminMe.fromJson(Json j) => AdminMe(
        id: '${j['id']}',
        isRoot: j['is_root'] == true,
        permissions: {for (final p in j['permissions'] as List? ?? const []) '$p'},
        twoFactor: j['two_factor_enabled'] == true,
      );
  final String id;
  final bool isRoot;
  final Set<String> permissions;
  final bool twoFactor;
  bool can(String? permission) => permission == null || isRoot || permissions.contains(permission);
}

final adminMeProvider =
    FutureProvider.autoDispose<AdminMe>((ref) async => AdminMe.fromJson(await ref.watch(adminClientProvider).map('/superadmin/admins/me')));

/// What is waiting for the platform team: the list on Home and the counts in the menu.
final adminTasksProvider = FutureProvider.autoDispose<Json>((ref) => ref.watch(adminClientProvider).map('/superadmin/control/tasks'));

Json asJson(Object? v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<Json> asList(Object? v) => [for (final e in v as List? ?? const []) if (e is Map) Map<String, dynamic>.from(e)];
num asNum(Object? v) => v is num ? v : num.tryParse('${v ?? ''}') ?? 0;

/// Text to show for something that failed.
String adminError(Object e) => switch (e) {
      ApiError() => e.message,
      DioException() => ApiError.fromDio(e).message,
      FormatException() => e.message,
      _ => 'Something went wrong. Try again.',
    };

/// One thing a page loads. Keeps the last answer on screen while it loads again, and ignores answers
/// that arrive after a newer request.
class AdminQuery<T> extends ChangeNotifier {
  AdminQuery(this._load) {
    reload();
  }
  final Future<T> Function() _load;
  T? data;
  String? error;
  bool loading = true;
  int _run = 0;
  bool _gone = false;

  Future<void> reload() async {
    final run = ++_run;
    loading = true;
    error = null;
    if (run > 1) notifyListeners();
    try {
      final d = await _load();
      if (_gone || run != _run) return;
      data = d;
    } catch (e) {
      if (_gone || run != _run) return;
      error = adminError(e);
    }
    loading = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _gone = true;
    super.dispose();
  }
}

// ─── Formatting ────────────────────────────────────────────────────────────

const none = '–';
final _count = NumberFormat.decimalPattern('en_IN');
String fmtNum(Object? n) => n is num ? _count.format(n) : none;

String fmtMoney(Object? n, [String currency = 'INR']) =>
    n is num ? NumberFormat.simpleCurrency(locale: currency == 'INR' ? 'en_IN' : 'en_US', name: currency, decimalDigits: 0).format(n) : none;

/// Small sums, where the paise matter.
String fmtPaise(Object? n) =>
    n is num ? NumberFormat.simpleCurrency(locale: 'en_IN', name: 'INR', decimalDigits: n == n.roundToDouble() ? 0 : 2).format(n) : none;

/// An amount in the smallest unit (paise, cents).
String fmtMinor(Object? n, Object? currency) {
  final v = asNum(n) / 100;
  final c = '${currency ?? 'INR'}';
  return NumberFormat.simpleCurrency(locale: c == 'INR' ? 'en_IN' : 'en_US', name: c, decimalDigits: v == v.roundToDouble() ? 0 : 2).format(v);
}

String fmtDate(Object? v) {
  final d = parseApiDateTime(v);
  return d == null ? none : DateFormat('d MMM y').format(d);
}

String fmtDateTime(Object? v) {
  final d = parseApiDateTime(v);
  return d == null ? none : DateFormat('d MMM y, h:mm a').format(d);
}

String timeAgo(Object? v) {
  final d = parseApiDateTime(v);
  if (d == null) return 'Never';
  final s = DateTime.now().difference(d);
  if (s.inMinutes < 1) return 'Just now';
  if (s.inHours < 1) return '${s.inMinutes} min ago';
  if (s.inDays < 1) return '${s.inHours} h ago';
  if (s.inDays < 30) return '${s.inDays} d ago';
  return fmtDate(v);
}

/// "waiting_on_customer" → "Waiting on customer".
String words(Object? v) {
  final s = '${v ?? ''}'.replaceAll('_', ' ').trim().toLowerCase();
  return s.isEmpty ? '' : s[0].toUpperCase() + s.substring(1);
}

String or(Object? v, [String other = none]) {
  final s = '${v ?? ''}'.trim();
  return s.isEmpty ? other : s;
}

/// The server counts days in UTC.
String isoDaysAgo(int days) => DateTime.now().toUtc().subtract(Duration(days: days)).toIso8601String().substring(0, 10);
String isoDay(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

const _aiTools = {
  'coach_qa': 'Coach questions',
  'coach_substitution': 'Exercise swaps',
  'coach_progress': 'Progress reports',
  'diet': 'Meal plans',
  'workout': 'Workout plans',
  'food_photo': 'Meal photos',
  'assistant': 'Help assistant',
  'insights': 'Gym insights',
};

/// What people call an AI tool.
String aiTool(Object? feature) => _aiTools[feature] ?? words(feature);
