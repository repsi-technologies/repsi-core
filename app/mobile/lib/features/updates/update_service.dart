import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_version.dart';
import '../../core/api/api_client.dart';
import '../../core/providers/api_provider.dart';

class AppRelease {
  final String version;
  final List<String> notes;
  final Map<String, String> downloads;
  const AppRelease({required this.version, required this.notes, required this.downloads});

  factory AppRelease.fromJson(Map<String, dynamic> j) => AppRelease(
        version: j['version']?.toString() ?? appVersion,
        notes: [for (final n in (j['notes'] as List? ?? const [])) n.toString()],
        downloads: {
          for (final e in ((j['downloads'] as Map?) ?? const {}).entries) e.key.toString(): e.value.toString(),
        },
      );

  bool get isNewer => compareVersions(version, appVersion) > 0;
}

class UpdateService {
  final ApiClient _api;
  UpdateService(this._api);

  /// Null when offline or the server can't say: never blocks the app.
  Future<AppRelease?> latest() async {
    try {
      final res = await _api.get<Map<String, dynamic>>('/app/latest');
      final data = res.data;
      return data == null ? null : AppRelease.fromJson(data);
    } catch (_) {
      return null;
    }
  }
}

final updateServiceProvider = Provider<UpdateService>((ref) => UpdateService(ref.watch(apiClientProvider)));
