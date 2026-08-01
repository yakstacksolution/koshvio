import 'package:flutter/foundation.dart';
import 'package:in_app_update/in_app_update.dart';

/// Checks Google Play for an update using only the installed app and Play Store.
/// No backend or remote configuration is required.
class AppUpdateService {
  const AppUpdateService();

  Future<void> checkForUpdate() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;

    try {
      final update = await InAppUpdate.checkForUpdate();
      if (update.updateAvailability != UpdateAvailability.updateAvailable) {
        return;
      }

      if (update.immediateUpdateAllowed) {
        await InAppUpdate.performImmediateUpdate();
        return;
      }

      if (update.flexibleUpdateAllowed) {
        final result = await InAppUpdate.startFlexibleUpdate();
        if (result == AppUpdateResult.success) {
          await InAppUpdate.completeFlexibleUpdate();
        }
      }
    } catch (error, stackTrace) {
      // Play's update API is unavailable for debug, sideloaded, and some
      // enterprise builds. Update checks must never interrupt normal usage.
      debugPrint('In-app update check skipped: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }
}
