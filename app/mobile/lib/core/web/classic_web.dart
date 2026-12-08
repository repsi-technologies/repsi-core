import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../providers/api_provider.dart';

/// The classic web dashboard at repsi.app, for screens that haven't moved into the app yet.
///
/// The link goes through `/login?redirect=…`: an already signed-in browser lands straight on the
/// page, otherwise the user signs in on the web first. (`redirect=` also tells repsi.app not to
/// hand the visitor back to this app.) Every screen listed here is on the migration list in
/// docs/FLUTTER_WEB_MIGRATION.md; remove its link when the screen is ported.
class ClassicWeb {
  static const origin = 'https://repsi.app';

  static Uri pageUri(String? workspaceSlug, String path) {
    final clean = path.startsWith('/') ? path.substring(1) : path;
    final target = workspaceSlug == null || workspaceSlug.isEmpty ? '/$clean' : '/$workspaceSlug/$clean';
    return Uri.parse(origin).replace(path: '/login', queryParameters: {'redirect': target});
  }

  /// The platform control center (super admin) on the web: gyms, users, lifetime-free, approvals,
  /// audit, support.
  static const adminOrigin = 'https://www.repsi.app';

  /// The control-center page through the web sign-in. With [handoffCode] (from `POST /auth/handoff`)
  /// the website signs the admin in once, without asking again. The code sits in the `#fragment`, so
  /// it never reaches a server log, and it works only once, for 2 minutes.
  static Uri adminUri(String path, {String? handoffCode}) {
    final target = '/superadmin${path.isEmpty || path.startsWith('/') ? path : '/$path'}';
    return Uri.parse(adminOrigin).replace(
      path: '/login',
      queryParameters: {'redirect': target},
      fragment: handoffCode == null ? null : 'handoff=$handoffCode',
    );
  }

  /// Opens the control center signed in as the current super admin. Pass [context] so the app can
  /// ask the API for a one-time sign-in code; without one (or if that fails) the website asks the
  /// admin to sign in, as before.
  static Future<bool> openAdmin(String path, [BuildContext? context]) async {
    String? code;
    if (context != null) {
      try {
        final api = ProviderScope.containerOf(context, listen: false).read(apiClientProvider);
        final res = await api.post<Map<String, dynamic>>('/auth/handoff');
        code = res.data?['code'] as String?;
      } catch (_) {
        code = null; // fall back to the web sign-in
      }
    }
    return launchUrl(adminUri(path, handoffCode: code), mode: LaunchMode.externalApplication, webOnlyWindowName: '_blank');
  }

  static Future<bool> open(String? workspaceSlug, String path) =>
      launchUrl(pageUri(workspaceSlug, path), mode: LaunchMode.externalApplication, webOnlyWindowName: '_blank');
}
