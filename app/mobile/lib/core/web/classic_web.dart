import 'package:url_launcher/url_launcher.dart';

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

  static Future<bool> open(String? workspaceSlug, String path) =>
      launchUrl(pageUri(workspaceSlug, path), mode: LaunchMode.externalApplication, webOnlyWindowName: '_blank');
}
