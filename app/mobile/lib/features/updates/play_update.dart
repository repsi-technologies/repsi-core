import 'package:flutter/foundation.dart';
import 'package:in_app_update/in_app_update.dart';

/// Android gets its updates from Google Play, never from a downloaded APK.
bool get updatesFromPlay => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

enum PlayUpdate { shown, upToDate, unavailable }

/// Asks Google Play for a newer version and, if there is one, shows Play's own update prompt. The download runs in
/// the background and installs when it finishes. [PlayUpdate.unavailable] when Play can't say: offline, or the app
/// wasn't installed from Play.
Future<PlayUpdate> checkPlayForUpdate() async {
  final AppUpdateInfo info;
  try {
    info = await InAppUpdate.checkForUpdate();
  } catch (_) {
    return PlayUpdate.unavailable;
  }
  try {
    if (info.installStatus == InstallStatus.downloaded) {
      await InAppUpdate.completeFlexibleUpdate();
      return PlayUpdate.shown;
    }
    if (info.updateAvailability != UpdateAvailability.updateAvailable) return PlayUpdate.upToDate;
    if (info.flexibleUpdateAllowed) {
      if (await InAppUpdate.startFlexibleUpdate() == AppUpdateResult.success) await InAppUpdate.completeFlexibleUpdate();
      return PlayUpdate.shown;
    }
    if (info.immediateUpdateAllowed) {
      await InAppUpdate.performImmediateUpdate();
      return PlayUpdate.shown;
    }
  } catch (_) {
    // The person closed the prompt or the download stopped; Play offers it again next time.
    return PlayUpdate.shown;
  }
  return PlayUpdate.unavailable;
}
