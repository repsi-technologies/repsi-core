import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Android battery optimisation: the main reason phones stop GPS mid-run.
class PowerSettings {
  static const _channel = MethodChannel('app.repsi/power');

  static bool get _android => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// True when the OS won't throttle REPSI in the background (always true off Android).
  static Future<bool> isUnrestricted() async {
    if (!_android) return true;
    try {
      return await _channel.invokeMethod<bool>('isIgnoringBatteryOptimizations') ?? true;
    } catch (_) {
      return true;
    }
  }

  static Future<void> openBatterySettings() async {
    if (!_android) return;
    try {
      await _channel.invokeMethod('openBatterySettings');
    } catch (_) {}
  }
}
