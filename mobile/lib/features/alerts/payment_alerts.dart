import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:fincy_engine/fincy_engine.dart' show BalanceGap, Direction;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/categories.dart' show CustomCategories;
import '../../app/subcategories.dart';
import '../../app/clock.dart';
import '../../app/format.dart';
import '../../app/gmail/gmail_state.dart';
import '../../app/mask_amounts.dart';
import '../../app/import_controller.dart' show hostApiProvider;
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../platform/contract.g.dart' show BalanceGapAlertMsg;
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

  /// Tells the native side whether alerts may run: the switch is on and the
  /// system notification permission is granted. A revoked permission turns
  /// the background work off. Call it when the app opens and resumes.
  ///
  /// The SMS receiver permission is not part of it: without it the receiver
  /// never fires, which does no harm.
  Future<void> applyNative() async {
    // Before any await: a cold container is still loading the link state.
    final link = _ref.read(gmailStateProvider);
    final on = await _ref.read(paymentAlertsEnabledProvider.notifier).enabled();
    final granted = await _ref.read(notificationPermissionProvider).isGranted();
    final host = _ref.read(hostApiProvider);
    await host.setPaymentAlerts(on && granted);
    // Gmail may wake the background read only while alerts can run and an
    // account is linked (#159). Read from the store: the controller may not
    // have loaded yet.
    await host.setGmailBackground(on && granted && await _gmailLinked(link));
  }

  Future<bool> _gmailLinked(GmailState state) async {
    // A known state wins; while it is loading the store says (at app open).
    if (state is! GmailLoading) return gmailLinkedForBackground(state);
    try {
      return await _ref.read(gmailStoreProvider).email() != null;
    } on Object {
      return false;
    }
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
    await _syncPayments();
    await _notifyBalanceGap();
  }

  /// Tells the user about the newest balance gap not yet told: one notice at
  /// a time, a newer one replaces it. The engine hands each gap out once.
  Future<void> _notifyBalanceGap() async {
    // A backfill or rescan may have the ledger half-linked: a gap read now
    // could be false, and the cursor would be used up. The next sync after
    // it settles picks the gap up.
    if (!await _ref.read(engineProvider).isSettled()) return;
    final now = _ref.read(clockSourceProvider)();
    final gaps = await _ref
        .read(engineProvider)
        .takeUnnotifiedBalanceGaps(now: now);
    if (gaps.isEmpty) return;
    final masked = await _ref.read(maskAmountsProvider.notifier).loaded();
    final l10n = _ref.read(alertLocalizationsProvider);
    await _ref
        .read(hostApiProvider)
        .postBalanceGapAlert(
          BalanceGapAlertMsg(
            title: _gapTitle(l10n, gaps.first, masked: masked),
            body: l10n.alertBalanceBody,
            publicTitle: l10n.alertBalancePublic,
            route: Routes.balanceChecks,
            channelName: l10n.alertChannelName,
          ),
        );
  }

  String _gapTitle(
    AppLocalizations l10n,
    BalanceGap gap, {
    required bool masked,
  }) {
    if (masked) return l10n.alertBalanceHidden(gap.bank, gap.accountLast4);
    final amount = formatRupees(gap.amount);
    return gap.direction == Direction.credit
        ? l10n.alertBalanceMore(amount, gap.bank, gap.accountLast4)
        : l10n.alertBalanceLess(amount, gap.bank, gap.accountLast4);
  }

  Future<void> _syncPayments() async {
    final engine = _ref.read(engineProvider);
    final host = _ref.read(hostApiProvider);
    final now = _ref.read(clockSourceProvider)();
    // A fresh container (the headless engine) has not read the choice yet.
    final masked = await _ref.read(maskAmountsProvider.notifier).loaded();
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
    // The headless engine never watches the provider that fills this: the
    // labels and colours of custom categories need it.
    // Merged, not replaced: the live registry may have taken a newer list
    // while this read was in flight.
    for (final c in await engine.customCategories()) {
      CustomCategories.put(c);
    }
    for (final s in await engine.customSubcategories()) {
      CustomSubcategories.put(s);
    }
    await host.postPaymentAlerts(
      buildAlertBatch(
        _ref.read(alertLocalizationsProvider),
        plan.show,
        plan.newIds.toSet(),
        masked: masked,
        now: now,
      ),
    );
    await engine.markNotified(plan.newIds);
  }
}

final paymentAlertsProvider = Provider<PaymentAlerts>(PaymentAlerts.new);
