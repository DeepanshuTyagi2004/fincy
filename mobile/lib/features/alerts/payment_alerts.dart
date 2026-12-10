import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/clock.dart';
import '../../app/mask_amounts.dart';
import '../../app/import_controller.dart'
    show hostApiProvider, platformProvider;
import '../../app/providers.dart';
import '../../l10n/gen/app_localizations.dart';
import '../onboarding/notification_permission.dart';
import 'alert_text.dart';
import 'alerts_providers.dart';

/// The words of the notifications, in the phone's language (English when the
/// app has none for it). Built without a widget context so a background engine
/// can post too.
final alertLocalizationsProvider = Provider<AppLocalizations>((ref) {
  final locale = PlatformDispatcher.instance.locale;
  return lookupAppLocalizations(
    AppLocalizations.delegate.isSupported(locale) ? locale : const Locale('en'),
  );
});

/// Keeps the payment notifications equal to Home's "Today" list.
class PaymentAlerts {
  PaymentAlerts(this._ref);

  final Ref _ref;

  /// Tells the native side whether alerts may run: the switch is on, the
  /// system notification permission is granted and, on Android, the SMS
  /// receiver permission too. A revoked permission turns the background work
  /// off. Call it when the app opens and resumes.
  Future<void> applyNative() async {
    final on = await _ref.read(paymentAlertsEnabledProvider.notifier).enabled();
    final granted = await _ref.read(notificationPermissionProvider).isGranted();
    final host = _ref.read(hostApiProvider);
    final android = _ref.read(platformProvider) == TargetPlatform.android;
    final receive = !android || await host.receiveSmsGranted();
    await host.setPaymentAlerts(on && granted && receive);
  }

  /// Cancels the alerts of handled or past payments, posts the ones never
  /// posted, and rebuilds the group summary. Does nothing while the switch is
  /// off or the system permission is not granted.
  ///
  /// A payment is posted once: one the user swiped away is not posted again.
  Future<void> sync() async {
    if (!await _ref.read(paymentAlertsEnabledProvider.notifier).enabled()) {
      return;
    }
    if (!await _ref.read(notificationPermissionProvider).isGranted()) return;
    final engine = _ref.read(engineProvider);
    final host = _ref.read(hostApiProvider);
    final now = _ref.read(clockSourceProvider)();
    final plan = await engine.alertPlan(now: () => now);
    if (plan.clear.isNotEmpty) {
      await host.cancelPaymentAlerts(plan.clear);
      await engine.markCleared(plan.clear);
    }
    if (plan.show.isEmpty) {
      // The summary goes with the last alert.
      if (plan.clear.isNotEmpty) await host.cancelAllPaymentAlerts();
      return;
    }
    await host.postPaymentAlerts(
      buildAlertBatch(
        _ref.read(alertLocalizationsProvider),
        plan.show,
        plan.newIds.toSet(),
        masked: _ref.read(maskAmountsProvider),
        now: now,
      ),
    );
    await engine.markNotified(plan.newIds);
  }
}

final paymentAlertsProvider = Provider<PaymentAlerts>(PaymentAlerts.new);
