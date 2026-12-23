import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../platform/upi_handoff.dart';
import 'import_controller.dart' show hostApiProvider;
import 'popup_launch.dart';
import 'key_store.dart';
import 'providers.dart' show keyStoreProvider;
import 'routes.dart';

const _scanKey = 'scan_to_pay';

/// Whether Scan to pay is on. A read that fails counts as on: the feature is
/// on by default, and the switch in Settings turns it off.
Future<bool> readScanToPay(KeyStore keys) async {
  try {
    return (await keys.read(_scanKey))?.firstOrNull != 0;
  } on Object {
    return true;
  }
}

/// Whether Scan to pay is on at start. Overridden at start from storage, so
/// the scan route never flashes the scanner before it learns it is off.
final initialScanToPayProvider = Provider<bool>((ref) => true);

/// Whether this build offers Scan to pay at all. `false`: Scan to pay is
/// switched off, not deleted (decisions #92, #94). Nothing scan-related is
/// shown whatever the user's own switch says, and `/scan` and `/scan-guide`
/// go to Home. To turn it back on, return `true` here and restore the manifest
/// entries listed in `ARCHITECTURE.md` (CAMERA, widget, tile, shortcut). Tests
/// override this to `true` to keep the scan code covered.
final scanToPayAvailableProvider = Provider<bool>((ref) => false);

/// The "Scan to pay" switch of Settings, kept in the key store.
class ScanToPayNotifier extends Notifier<bool> {
  @override
  bool build() => ref.watch(initialScanToPayProvider);

  Future<void> set(bool on) async {
    await ref.read(keyStoreProvider).write(_scanKey, [on ? 1 : 0]);
    state = on;
  }
}

final scanToPayProvider = NotifierProvider<ScanToPayNotifier, bool>(
  ScanToPayNotifier.new,
);

/// The UPI hand-off and the launch route of the scan entry points.
final upiHandoffProvider = Provider<UpiHandoff>(
  (ref) => UpiHandoff(ref.watch(hostApiProvider)),
);

final _paymentRoute = RegExp(r'^/txn/\d{1,18}$');

/// The route an entry point (launcher alias, tile, shortcut, App Intent, a
/// payment alert: its body, or its Split or Change button, the balance-check
/// alert, or the popup's paywall button) opened the app to, once; null when there is none, it is not
/// one the app acts on, or the host cannot say.
Future<String?> consumeLaunch(UpiHandoff handoff) async {
  try {
    final route = await handoff.consumeLaunchRoute();
    final known =
        route == Routes.scan ||
        route == Routes.paywall ||
        route == Routes.balanceChecks ||
        (route != null && _paymentRoute.hasMatch(route)) ||
        parsePopupRoute(route) != null;
    return known ? route : null;
  } on Object {
    // No launch route is the normal start; a failed read must not stop it.
    return null;
  }
}
