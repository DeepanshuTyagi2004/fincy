import 'package:fincy/features/splits/person_grid.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/alerts/payment_popup.dart';
import 'package:fincy/features/balance/balance_checks_page.dart';
import 'package:fincy/features/premium/paywall_page.dart';
import 'package:fincy/features/transaction/transaction_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/alerts/alerts_harness.dart' show alertsNow, todaySms;
import '../support/amount_field.dart';
import '../support/fake_api.dart';
import '../support/fake_host_api.dart';
import '../support/shell_harness.dart';
import '../support/splits_app.dart';
import '../support/split_steps.dart';
import '../support/splits_harness.dart';

Future<void> _resume(WidgetTester tester) async {
  // The full cycle, so it can repeat within one test.
  for (final state in [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
  await tester.pumpAndSettle();
}

void main() {
  // The route can be stored after Dart's first read (a cold launch from the
  // tap), so a resume reads it again; Android never uses this path.
  group('payment popup from a launch route (iOS)', () {
    late int id;
    late FakeHostApi host;

    Future<void> open(WidgetTester tester) async {
      final engine = await openEngine(tester, messages: todaySms([6]));
      host = FakeHostApi();
      await pumpApp(
        tester,
        engine,
        host: host,
        clock: () => alertsNow,
        reducedMotion: true,
      );
      id = (await tester.runAsync(
        () => engine.watchTodayPayments(now: () => alertsNow).first,
      ))!.first.entry.id;
    }

    shellTest('a resume with a Change route opens the popup over Home', (
      tester,
    ) async {
      await open(tester);
      host.launchRoute = 'fincy://popup/change/$id';
      await _resume(tester);
      expect(find.byType(PaymentPopup), findsOneWidget);
      // The Today deck on Home has the same chip: take the popup's.
      final chip = find.descendant(
        of: find.byType(PaymentPopup),
        matching: find.byKey(const ValueKey('back-chip-groceries')),
      );
      expect(chip, findsOneWidget);
      // The popup is a layer: Home is still under it.
      await tester.tap(chip);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('sub-just-groceries')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.byType(PaymentPopup), findsNothing);
      final left = (await tester.runAsync(
        () => ProviderScope.containerOf(
          tester.element(find.byType(Scaffold).first),
        ).read(engineProvider).watchTodayPayments(now: () => alertsNow).first,
      ))!;
      expect(left, isEmpty);
    });

    shellTest('the payment on the popup opens its details', (tester) async {
      await open(tester);
      host.launchRoute = 'fincy://popup/change/$id';
      await _resume(tester);
      await tester.tap(find.byKey(const ValueKey('popup-open-payment')));
      await tester.pumpAndSettle();
      expect(find.byType(PaymentPopup), findsNothing);
      expect(find.byType(TransactionPage), findsOneWidget);
    });

    shellTest('a resume with a payment route or the paywall opens it', (
      tester,
    ) async {
      await open(tester);
      host.launchRoute = '/paywall';
      await _resume(tester);
      expect(find.byType(PaywallPage), findsOneWidget);
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();
      host.launchRoute = '/txn/$id';
      await _resume(tester);
      expect(find.byType(TransactionPage), findsOneWidget);
    });

    shellTest('a resume with the balance-check route opens Balance checks', (
      tester,
    ) async {
      await open(tester);
      host.launchRoute = '/balance-checks';
      await _resume(tester);
      expect(find.byType(BalanceChecksPage), findsOneWidget);
    });

    shellTest('a second route while the popup shows does not stack another', (
      tester,
    ) async {
      await open(tester);
      host.launchRoute = 'fincy://popup/change/$id';
      await _resume(tester);
      host.launchRoute = 'fincy://popup/split/$id';
      await _resume(tester);
      expect(find.byType(PaymentPopup), findsOneWidget);
    });

    shellTest('closing it with the scrim leaves the app as it was', (
      tester,
    ) async {
      await open(tester);
      host.launchRoute = 'fincy://popup/change/$id';
      await _resume(tester);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.byType(PaymentPopup), findsNothing);
      // A new route after it closed opens a new popup.
      host.launchRoute = 'fincy://popup/change/$id';
      await _resume(tester);
      expect(find.byType(PaymentPopup), findsOneWidget);
    });

    shellTest('a route for a payment that is gone closes quietly', (
      tester,
    ) async {
      await open(tester);
      host.launchRoute = 'fincy://popup/split/987654';
      await _resume(tester);
      expect(find.byType(PaymentPopup), findsNothing);
    });

    shellTest('Go unlimited in the popup opens the paywall in the app', (
      tester,
    ) async {
      host = FakeHostApi();
      await openSplits(
        tester,
        splitsApi()..reply('POST', '/v1/splits', const [
          FakeReply(402, {'error': 'split_limit'}),
        ]),
        messages: todaySms([6]),
        clock: () => alertsNow,
        host: host,
      );
      final engine = ProviderScope.containerOf(
        tester.element(find.byType(Scaffold).first),
      ).read(engineProvider);
      id = (await tester.runAsync(
        () => engine.watchTodayPayments(now: () => alertsNow).first,
      ))!.first.entry.id;
      host.launchRoute = 'fincy://popup/split/$id';
      await _resume(tester);
      await tester.tap(find.byKey(const ValueKey('split-edit-amount')));
      await tester.pumpAndSettle();
      await typeAmount(tester, '100');
      await tester.tap(find.byKey(const ValueKey('split-who-tab-1')));
      await tester.pumpAndSettle();
      final rohan = find.widgetWithText(PersonGridTile, 'Rohan Mehta');
      await tester.ensureVisible(rohan);
      await tester.pumpAndSettle();
      await tester.tap(rohan);
      await tester.pumpAndSettle();
      await splitToDetails(tester);
      final save = find.text('Save split');
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.pumpAndSettle();
      await tester.tap(find.text('See Premium'));
      await tester.pumpAndSettle();
      expect(find.byType(PaymentPopup), findsNothing);
      expect(find.byType(PaywallPage), findsOneWidget);
    });
  });
}
