import 'package:flutter/services.dart';

/// Native: a short system sound plus a vibration. OS-level push needs FCM (not bundled yet).
Future<bool> requestSystemAlertPermission() async => false;
bool get systemAlertsGranted => false;
void playAlertChime() {
  SystemSound.play(SystemSoundType.alert);
  HapticFeedback.mediumImpact();
}
void showSystemAlert(String title, String body) {}
