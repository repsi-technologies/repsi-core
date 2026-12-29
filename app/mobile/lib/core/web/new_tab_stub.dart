import 'package:url_launcher/url_launcher.dart';

/// Opens a link that still has to be fetched. On a phone or computer app: the system browser.
class NewTab {
  NewTab.open();

  Future<bool> go(Uri url) => launchUrl(url, mode: LaunchMode.externalApplication);

  void close() {}
}
