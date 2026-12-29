import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/web/new_tab.dart';
import '../../dashboard/providers/dashboard_provider.dart';
import 'owner_settings_api.dart';
import 'owner_tool_ui.dart';

/// Opens repsi.app/pay in a new tab, signed in as this owner through a one-time link. The card details
/// are entered on Cashfree's own page. Never offered in the Play Store build (store policy).
Future<void> openPlanCheckout(BuildContext context) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final tab = NewTab.open(); // before any await, or the browser blocks it
  try {
    final api = container.read(ownerSettingsApiProvider);
    if (!await api.checkoutEnabled()) {
      tab.close();
      if (context.mounted) {
        showOwnerSnack(context, 'Online plan payments are not open yet. Write to contact@repsi.app.');
      }
      return;
    }
    if (!await tab.go(await api.checkoutLink())) throw StateError('no browser');
  } catch (e) {
    tab.close();
    if (context.mounted) {
      showOwnerSnack(context, ownerErrorText(e, 'Could not open the payment page. Try again.'), error: true);
    }
    return;
  }
  // Back from paying: show the new plan without a manual refresh.
  late final AppLifecycleListener back;
  back = AppLifecycleListener(onResume: () {
    back.dispose();
    container.invalidate(trialStatusProvider);
    container.invalidate(ownerBillingProvider);
  });
}
