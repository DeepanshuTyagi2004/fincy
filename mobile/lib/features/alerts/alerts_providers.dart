import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/import_controller.dart' show hostApiProvider;
import '../../app/providers.dart';
import '../onboarding/notification_permission.dart';

/// Where the switch is kept. Empty means never chosen (a wipe empties it).
const paymentAlertsKey = 'payment_alerts';

/// The "Payment alerts" switch, kept in the key store. With nothing stored it
/// is on when the system notification permission is granted, else off.
///
/// Turning it on or off tells the native side too (the SMS receiver and the
/// background job follow it); off also cancels every posted alert.
class PaymentAlertsEnabled extends Notifier<bool> {
  bool _chosen = false;

  @override
  bool build() {
    unawaited(_load());
    return false;
  }

  /// The switch once its stored value is read. A headless engine that calls
  /// this right after start sees the stored choice, not the initial false.
  /// Unless set here, it reads again each time: with nothing stored the answer
  /// follows the permission, which the user can grant at any moment.
  Future<bool> enabled() async {
    if (!_chosen) await _load();
    return state;
  }

  Future<void> _load() async {
    var on = false;
    try {
      final stored = await ref.read(keyStoreProvider).read(paymentAlertsKey);
      on = stored == null || stored.isEmpty
          ? await ref.read(notificationPermissionProvider).isGranted()
          : utf8.decode(stored) == 'on';
    } on Object {
      // Unreadable counts as off: nothing is posted.
    }
    // A choice made while this read ran wins.
    if (ref.mounted && !_chosen) state = on;
  }

  Future<void> set(bool on) async {
    _chosen = true;
    await ref
        .read(keyStoreProvider)
        .write(paymentAlertsKey, utf8.encode(on ? 'on' : 'off'));
    state = on;
    final host = ref.read(hostApiProvider);
    await host.setPaymentAlerts(on);
    if (!on) {
      await host.cancelAllPaymentAlerts();
      await host.cancelBalanceGapAlert();
    }
  }
}

final paymentAlertsEnabledProvider =
    NotifierProvider<PaymentAlertsEnabled, bool>(PaymentAlertsEnabled.new);

/// Whether the system notification permission is granted now. Read again
/// (invalidate) on resume and after a prompt.
final osNotificationsGrantedProvider = FutureProvider<bool>(
  (ref) => ref.read(notificationPermissionProvider).isGranted(),
);
