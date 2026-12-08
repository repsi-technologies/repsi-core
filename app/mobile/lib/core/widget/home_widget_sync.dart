import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';
import 'package:intl/intl.dart';

/// Pushes today's numbers to the Android home screen widget (RepsiWidgetProvider.kt).
/// Quietly does nothing on web, iOS, tests, or when nothing changed since the last push.
class HomeWidgetSync {
  static String? _last;

  static Future<void> push({
    required int steps,
    required int stepGoal,
    required int streakDays,
    required int waterMl,
    String? todayWorkout,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    final nf = NumberFormat.decimalPattern();
    final percent = stepGoal > 0 ? (steps * 100 / stepGoal).round().clamp(0, 100) : 0;
    final note = todayWorkout == null || todayWorkout.isEmpty ? '' : 'Today: $todayWorkout';
    final key = '$steps|$stepGoal|$streakDays|$waterMl|$note';
    if (key == _last) return;
    try {
      await Future.wait([
        HomeWidget.saveWidgetData<String>('steps', nf.format(steps)),
        HomeWidget.saveWidgetData<String>('step_goal', nf.format(stepGoal)),
        HomeWidget.saveWidgetData<int>('step_percent', percent),
        HomeWidget.saveWidgetData<String>('streak', '$streakDays'),
        HomeWidget.saveWidgetData<String>('water', waterMl >= 1000 ? '${(waterMl / 1000).toStringAsFixed(1)} L' : '$waterMl ml'),
        HomeWidget.saveWidgetData<String>('note', note),
      ]);
      await HomeWidget.updateWidget(qualifiedAndroidName: 'app.repsi.mobile.RepsiWidgetProvider');
      _last = key;
    } catch (_) {
      // No widget plugin (tests) or no widget placed yet: nothing to update.
    }
  }
}
