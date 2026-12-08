import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Phones: a sound and vibration in the app, and, while the app is in the background, a real
/// notification in the phone's notification shade (Android). Nothing leaves the device: alerts
/// come from the app's own notification feed. Push while the app is fully closed needs FCM.
final _plugin = FlutterLocalNotificationsPlugin();
bool _ready = false;
bool _granted = false;
int _nextId = 1;

const _channel = AndroidNotificationDetails(
  'repsi_alerts',
  'REPSI alerts',
  channelDescription: 'Fee reminders, approvals, trainer messages and gym updates',
  importance: Importance.high,
  priority: Priority.high,
);

bool get _android => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

Future<void> _init() async {
  if (_ready || !_android) return;
  try {
    await _plugin.initialize(
      const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')),
    );
    _ready = true;
  } catch (_) {
    // Tests and platforms without the plugin.
  }
}

/// Asks once for Android 13+'s notification permission.
Future<bool> requestSystemAlertPermission() async {
  await _init();
  if (!_ready) return false;
  try {
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    _granted = await android?.requestNotificationsPermission() ?? false;
  } catch (_) {
    _granted = false;
  }
  return _granted;
}

bool get systemAlertsGranted => _granted;

void playAlertChime() {
  SystemSound.play(SystemSoundType.alert);
  HapticFeedback.mediumImpact();
}

void showSystemAlert(String title, String body) {
  // In the foreground the in-app pop-up already shows it.
  if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) return;
  _show(title, body);
}

Future<void> _show(String title, String body) async {
  await _init();
  if (!_ready) return;
  try {
    await _plugin.show(_nextId++, title, body, const NotificationDetails(android: _channel));
  } catch (_) {}
}
