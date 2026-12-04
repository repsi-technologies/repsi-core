import 'package:web/web.dart' as web;

/// Loads the newest PWA build (the service worker serves it after a reload).
void reloadPage() => web.window.location.reload();
