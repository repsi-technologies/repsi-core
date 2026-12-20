import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../providers/api_provider.dart';

/// Links to pages that live on repsi.app: the front-desk check-in page and the platform team's
/// control center. Everything a gym uses is in this app.
class ClassicWeb {
  static const origin = 'https://repsi.app';

  /// The platform control center (super admin) on the web: gyms, users, lifetime-free, approvals,
  /// audit, support.
  static const adminOrigin = 'https://www.repsi.app';

  /// The control-center page. With [handoffCode] (from `POST /auth/handoff`)
  /// the website signs the admin in once, without asking again. The code sits in the `#fragment`, so
  /// it never reaches a server log, and it works only once, for 2 minutes.
  static Uri adminUri(String path, {String? handoffCode}) {
    final target = '/superadmin${path.isEmpty || path.startsWith('/') ? path : '/$path'}';
    return Uri.parse(adminOrigin).replace(
      path: '/superadmin/enter',
      queryParameters: {'to': target},
      fragment: handoffCode == null ? null : 'handoff=$handoffCode',
    );
  }

  /// Opens the control center signed in as the current super admin. Pass [context] so the app can
  /// ask the API for a one-time sign-in code; without one (or if that fails) the website sends
  /// the admin back to this app to sign in.
  static Future<bool> openAdmin(String path, [BuildContext? context]) async {
    String? code;
    if (context != null) {
      try {
        final api = ProviderScope.containerOf(context, listen: false).read(apiClientProvider);
        final res = await api.post<Map<String, dynamic>>('/auth/handoff');
        code = res.data?['code'] as String?;
      } catch (_) {
        code = null;
      }
    }
    return launchUrl(adminUri(path, handoffCode: code), mode: LaunchMode.externalApplication, webOnlyWindowName: '_blank');
  }
}
