import '../../../core/providers/smooth_cache.dart';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/providers/api_provider.dart';
import '../finance_tools/owner_tools_common.dart';

/// Business reports (`/reports/*` in app/api/app/api/v1/reports.py). Needs `reports.view`;
/// exports also need `records.export`.
class OwnerReportsApi {
  OwnerReportsApi(this._api);
  final ApiClient _api;

  /// GET /reports/{type}?start&end&group_by
  Future<ReportResult> run(String type, ReportQueryFilters f) async {
    final res = await _api.get<Map<String, dynamic>>('/reports/$type', queryParameters: f.toQuery());
    return ReportResult.fromJson(res.data ?? const {});
  }

  /// GET /reports/{type}/export?format=csv|xlsx|pdf&start&end&group_by
  Future<Uint8List> export(String type, String format, ReportQueryFilters f) =>
      fetchBytes(_api, '/reports/$type/export', query: {...f.toQuery(), 'format': format});

  /// GET /reports/saved
  Future<List<SavedReportView>> saved() async {
    final res = await _api.get<List<dynamic>>('/reports/saved');
    return (res.data ?? const []).map((e) => SavedReportView.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  /// POST /reports/saved — body matches `SavedReportCreate`; filters use the allowed keys only.
  Future<SavedReportView> save(String name, String reportType, {required int relativeDays, required String groupBy}) async {
    final res = await _api.post<Map<String, dynamic>>('/reports/saved', data: {
      'name': name,
      'report_type': reportType,
      'filters': {'relative_days': relativeDays, 'group_by': groupBy},
    });
    return SavedReportView.fromJson(res.data!);
  }

  /// DELETE /reports/saved/{id} — a saved view is a preference, not a business record.
  Future<void> removeSaved(String id) => _api.delete<dynamic>('/reports/saved/$id');
}

class ReportQueryFilters {
  ReportQueryFilters({required this.days, required this.groupBy, DateTime? today})
      : end = _dateOnly(today ?? DateTime.now()),
        start = _dateOnly(today ?? DateTime.now()).subtract(Duration(days: days - 1));

  final int days;
  final String groupBy;
  final DateTime start;
  final DateTime end;

  Map<String, dynamic> toQuery() => {'start': isoDay(start), 'end': isoDay(end), 'group_by': groupBy};
}

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

class ReportColumn {
  const ReportColumn({required this.key, required this.label, required this.kind});
  final String key;
  final String label;
  final String kind; // text | number | money | date

  bool get isNumeric => kind == 'number' || kind == 'money';
}

class ReportResult {
  const ReportResult({
    required this.type,
    required this.title,
    required this.start,
    required this.end,
    required this.columns,
    required this.rows,
    required this.summary,
  });

  final String type;
  final String title;
  final String start;
  final String end;
  final List<ReportColumn> columns;
  final List<Map<String, dynamic>> rows;
  final Map<String, dynamic> summary;

  factory ReportResult.fromJson(Map<String, dynamic> j) {
    final filters = (j['filters'] as Map?) ?? const {};
    return ReportResult(
      type: j['type']?.toString() ?? '',
      title: j['title']?.toString() ?? '',
      start: filters['start']?.toString() ?? '',
      end: filters['end']?.toString() ?? '',
      columns: [
        for (final c in (j['columns'] as List?) ?? const [])
          ReportColumn(
            key: (c as Map)['key'].toString(),
            label: c['label']?.toString() ?? c['key'].toString(),
            kind: c['kind']?.toString() ?? 'text',
          ),
      ],
      rows: [for (final r in (j['rows'] as List?) ?? const []) Map<String, dynamic>.from(r as Map)],
      summary: Map<String, dynamic>.from((j['summary'] as Map?) ?? const {}),
    );
  }
}

class SavedReportView {
  const SavedReportView({required this.id, required this.name, required this.reportType, required this.filters});
  final String id;
  final String name;
  final String reportType;
  final Map<String, dynamic> filters;

  int? get relativeDays => (filters['relative_days'] as num?)?.toInt();
  String? get groupBy => filters['group_by'] as String?;

  factory SavedReportView.fromJson(Map<String, dynamic> j) => SavedReportView(
        id: j['id'].toString(),
        name: j['name']?.toString() ?? '',
        reportType: j['report_type']?.toString() ?? 'revenue',
        filters: Map<String, dynamic>.from((j['filters'] as Map?) ?? const {}),
      );
}

typedef ReportQuery = ({String type, int days, String groupBy});

final ownerReportsApiProvider = Provider<OwnerReportsApi>((ref) => OwnerReportsApi(ref.watch(apiClientProvider)));

final ownerReportProvider = FutureProvider.autoDispose.family<ReportResult, ReportQuery>((ref, q) =>
    (ref..smooth()).watch(ownerReportsApiProvider).run(q.type, ReportQueryFilters(days: q.days, groupBy: q.groupBy)));

final ownerSavedReportsProvider =
    FutureProvider.autoDispose<List<SavedReportView>>((ref) => (ref..smooth()).watch(ownerReportsApiProvider).saved());
