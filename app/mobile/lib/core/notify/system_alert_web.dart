import 'dart:js_interop';
import 'package:web/web.dart' as web;

/// Browser: Notification API (asks permission once) and a short Web Audio chime.
Future<bool> requestSystemAlertPermission() async {
  try {
    if (web.Notification.permission == 'granted') return true;
    if (web.Notification.permission == 'denied') return false;
    final r = await web.Notification.requestPermission().toDart;
    return r.toDart == 'granted';
  } catch (_) {
    return false;
  }
}

bool get systemAlertsGranted {
  try {
    return web.Notification.permission == 'granted';
  } catch (_) {
    return false;
  }
}

web.AudioContext? _ctx;

void playAlertChime() {
  try {
    final ctx = _ctx ??= web.AudioContext();
    final t = ctx.currentTime;
    for (final (i, f) in [(0, 880.0), (1, 1320.0)]) {
      final o = ctx.createOscillator();
      final g = ctx.createGain();
      o.frequency.value = f;
      g.gain.setValueAtTime(0.0001, t + i * 0.12);
      g.gain.exponentialRampToValueAtTime(0.18, t + i * 0.12 + 0.02);
      g.gain.exponentialRampToValueAtTime(0.0001, t + i * 0.12 + 0.25);
      o.connect(g);
      g.connect(ctx.destination);
      o.start(t + i * 0.12);
      o.stop(t + i * 0.12 + 0.3);
    }
    web.window.navigator.vibrate(120.toJS);
  } catch (_) {}
}

void showSystemAlert(String title, String body) {
  try {
    if (web.Notification.permission != 'granted') return;
    if (web.document.visibilityState == 'visible') return; // the in-app pop-up covers it
    web.Notification(title, web.NotificationOptions(body: body, icon: 'icons/Icon-192.png', tag: 'repsi'));
  } catch (_) {}
}
