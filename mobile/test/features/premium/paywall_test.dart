import 'dart:async';
import 'dart:io';

import 'package:fincy/features/profile/settings_pages.dart';
import 'package:fincy/features/budgets/budgets_page.dart';
import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy/app/premium/store_service.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/features/home/home_page.dart';
import 'package:fincy/features/premium/paywall_page.dart';
import 'package:fincy/features/premium/terms_page.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../support/fake_api.dart';
import '../../support/premium_support.dart';
import '../../support/pump_fincy.dart' show smallPhone;
import '../../support/shell_harness.dart';

const _premium = Entitlement(premium: true);

Future<PremiumRig> _open(
  WidgetTester tester, {
  bool storeUp = true,
  bool premium = false,
  Entitlement? plan,
  http.Client? client,
  bool dark = true,
  bool reduced = true,
  double textScale = 1,
  Size size = const Size(390, 844),
}) async {
  final rig = await PremiumRig.create(client: client);
  rig.store.available = storeUp;
  final engine = await openEngine(tester);
  await pumpApp(
    tester,
    engine,
    initialLocation: '/paywall',
    reducedMotion: reduced,
    settle: reduced,
    keys: rig.keys,
    dark: dark,
    textScale: textScale,
    size: size,
    overrides: [
      ...rig.screenOverrides(),
      if (premium) entitlementProvider.overrideWithValue(_premium),
      if (plan != null) entitlementProvider.overrideWithValue(plan),
    ],
  );
  return rig;
}

/// Opens the paywall again, this time over [location].
Future<void> _reopenFrom(WidgetTester tester, String location) async {
  final router = GoRouter.of(tester.element(find.byType(Navigator).last))
    ..go(location);
  await tester.pumpAndSettle();
  unawaited(router.push<void>(Routes.paywall));
  await tester.pumpAndSettle();
}

void main() {
  group('paywall', () {
    shellTest('the close button scrolls away with the cover', (tester) async {
      await _open(tester);
      final back = find.byKey(const ValueKey('premium-back'));
      final top = tester.getTopLeft(back).dy;
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -150));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(back).dy, lessThan(top));
    });

    shellTest('Terms opens the in-app terms page, labelled as a placeholder', (
      tester,
    ) async {
      await _open(tester);
      await tester.ensureVisible(find.byKey(const ValueKey('paywall-terms')));
      await tester.tap(find.byKey(const ValueKey('paywall-terms')));
      await tester.pumpAndSettle();
      expect(find.byType(TermsPage), findsOneWidget);
      expect(find.textContaining('Placeholder text'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('premium-back')));
      await tester.pumpAndSettle();
      expect(find.byType(PaywallPage), findsOneWidget);
    });

    shellTest('shows store prices, features and the trial button', (
      tester,
    ) async {
      await _open(tester);
      expect(find.byType(PaywallPage), findsOneWidget);
      expect(find.text('Fincy Premium'), findsOneWidget);
      expect(find.text('₹749.00'), findsOneWidget);
      expect(find.text('₹95.00'), findsOneWidget);
      expect(find.text('History beyond 3 months'), findsOneWidget);
      expect(find.text('Start 7-day free trial'), findsOneWidget);
      expect(find.text('Restore purchases'), findsOneWidget);
      expect(
        find.text('Cancel anytime in your store account.'),
        findsOneWidget,
      );
    });

    shellTest('busy purchase shows its message above the button', (
      tester,
    ) async {
      final rig = await _open(tester);
      rig.store.emit(
        StorePurchase(
          productId: 'premium_yearly',
          status: StorePurchaseStatus.pending,
        ),
      );
      await tester.pumpAndSettle();
      final msg = tester.getBottomLeft(
        find.byKey(const ValueKey('paywall-message')),
      );
      final buy = tester.getTopLeft(find.byKey(const ValueKey('paywall-buy')));
      expect(msg.dy, lessThan(buy.dy));
      expect(find.byIcon(Icons.hourglass_top_rounded), findsOneWidget);
    });

    shellTest('with motion on, a busy purchase shows a spinner', (
      tester,
    ) async {
      final rig = await _open(tester, reduced: false);
      await tester.pump(const Duration(milliseconds: 500));
      rig.store.emit(
        StorePurchase(
          productId: 'premium_yearly',
          status: StorePurchaseStatus.pending,
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byIcon(Icons.hourglass_top_rounded), findsNothing);
    });

    shellTest('lists only features that are built', (tester) async {
      await _open(tester);
      for (final built in [
        'History beyond 3 months',
        'Trends, cash flow and year view',
        'Per-category budgets',
        'Recurring and subscription detection',
        'Unlimited splits',
      ]) {
        expect(find.text(built), findsWidgets);
      }
      for (final notBuilt in [
        'Unusual-spend alerts',
        'Custom categories',
        'CSV and PDF export',
      ]) {
        expect(find.text(notBuilt), findsNothing);
      }
      expect(find.textContaining('savings goals'), findsNothing);
    });

    shellTest('without an eligible trial the button says Subscribe', (
      tester,
    ) async {
      final rig = await PremiumRig.create();
      rig.store.catalogue = [
        const StoreProduct(
          id: 'premium_yearly',
          price: '₹749.00',
          trial: false,
        ),
        const StoreProduct(
          id: 'premium_monthly',
          price: '₹95.00',
          trial: false,
        ),
      ];
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/paywall',
        reducedMotion: true,
        keys: rig.keys,
        overrides: rig.screenOverrides(),
      );
      expect(find.text('Subscribe'), findsOneWidget);
      expect(find.text('Start 7-day free trial'), findsNothing);
    });

    shellTest('falls back to 799 and 99 without the store', (tester) async {
      await _open(tester, storeUp: false);
      expect(find.text('₹799'), findsOneWidget);
      expect(find.text('₹99'), findsOneWidget);
      expect(
        find.textContaining('Standard prices. Your store shows'),
        findsOneWidget,
      );
    });

    shellTest('plan choice decides the product that is bought', (tester) async {
      final rig = await _open(tester);
      await tester.tap(find.byKey(const ValueKey('plan-monthly')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('paywall-buy')));
      await tester.pumpAndSettle();
      expect(rig.store.bought, ['premium_monthly']);
      expect(find.text('Waiting for the store.'), findsOneWidget);

      await tester.ensureVisible(find.byKey(const ValueKey('plan-yearly')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('plan-yearly')));
      await tester.pumpAndSettle();
    });

    shellTest('selected plan is announced', (tester) async {
      final handle = tester.ensureSemantics();
      await _open(tester);
      expect(
        tester.getSemantics(find.byKey(const ValueKey('plan-yearly'))),
        matchesSemantics(
          isButton: true,
          isSelected: true,
          hasSelectedState: true,
          isInMutuallyExclusiveGroup: true,
          hasTapAction: true,
          hasEnabledState: false,
          label: 'Yearly ₹749.00 · Save 33%. Billed once a year',
        ),
      );
      handle.dispose();
    });

    shellTest('every purchase state has its message', (tester) async {
      final rig = await _open(tester);
      Future<void> shows(StorePurchaseStatus s, String text) async {
        rig.store.emit(StorePurchase(productId: 'premium_yearly', status: s));
        await tester.pumpAndSettle();
        expect(find.text(text), findsOneWidget);
      }

      await shows(StorePurchaseStatus.pending, 'Waiting for the store.');
      expect(
        tester
            .widget<FincyButton>(find.byKey(const ValueKey('paywall-buy')))
            .onPressed,
        isNull,
      );
      await shows(
        StorePurchaseStatus.cancelled,
        'Purchase cancelled. You were not charged.',
      );
      await shows(
        StorePurchaseStatus.error,
        'The purchase did not go through. Try again, or restore purchases.',
      );
    });

    shellTest('offline buy says No internet', (tester) async {
      final rig = await _open(
        tester,
        client: MockClient((_) async => throw const SocketException('off')),
      );
      await tester.tap(find.byKey(const ValueKey('paywall-buy')));
      await tester.pumpAndSettle();
      expect(
        find.text('No internet. Connect to the internet and try again.'),
        findsOneWidget,
      );
      expect(rig.store.bought, isEmpty);
    });

    shellTest('Free only because Premium cannot be confirmed says so', (
      tester,
    ) async {
      await _open(tester, plan: Entitlement.unconfirmedFree);
      expect(
        find.text(
          "Fincy can't confirm your Premium right now. "
          'Connect to the internet to check.',
        ),
        findsOneWidget,
      );
    });

    shellTest('Done after a purchase goes back where it opened', (
      tester,
    ) async {
      final rig = await _open(tester);
      await _reopenFrom(tester, Routes.budgets);
      final dev = await tester.runAsync(rig.deviceId);
      rig.serverPremium(
        (await tester.runAsync(
          () => rig.minter.mint(
            deviceId: dev!,
            expiresAt: DateTime.utc(2026, 12, 10, 6),
          ),
        ))!,
      );
      rig.api.on(
        'POST',
        '/v1/purchases/google',
        (_) => const FakeReply(200, {'premium': true}),
      );
      rig.store.emit(
        const StorePurchase(
          productId: 'premium_yearly',
          status: StorePurchaseStatus.purchased,
          proof: 't',
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('paywall-done')));
      await tester.pumpAndSettle();
      expect(find.byType(PaywallPage), findsNothing);
      expect(find.byType(BudgetsPage), findsOneWidget);
    });

    shellTest('Done after a purchase with no page behind goes Home', (
      tester,
    ) async {
      final rig = await _open(tester);
      final dev = await tester.runAsync(rig.deviceId);
      rig.serverPremium(
        (await tester.runAsync(
          () => rig.minter.mint(
            deviceId: dev!,
            expiresAt: DateTime.utc(2026, 12, 10, 6),
          ),
        ))!,
      );
      rig.api.on(
        'POST',
        '/v1/purchases/google',
        (_) => const FakeReply(200, {'premium': true}),
      );
      rig.store.emit(
        const StorePurchase(
          productId: 'premium_yearly',
          status: StorePurchaseStatus.purchased,
          proof: 't',
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('paywall-done')));
      await tester.pumpAndSettle();
      expect(find.byType(PaywallPage), findsNothing);
      expect(find.byType(HomePage), findsOneWidget);
    });

    shellTest('Done for someone already on Premium goes Home', (tester) async {
      await _open(tester, premium: true);
      expect(find.text('You have Premium.'), findsOneWidget);
      expect(find.byKey(const ValueKey('plan-yearly')), findsNothing);
      expect(find.byKey(const ValueKey('plan-monthly')), findsNothing);
      final done = find.byKey(const ValueKey('paywall-done'));
      await tester.ensureVisible(done);
      await tester.pumpAndSettle();
      await tester.tap(done);
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
      // Opened over another page, it goes back there.
      await _reopenFrom(tester, Routes.budgets);
      await tester.ensureVisible(done);
      await tester.pumpAndSettle();
      await tester.tap(done);
      await tester.pumpAndSettle();
      expect(find.byType(BudgetsPage), findsOneWidget);
    });

    shellTest('accepted purchase turns the screen into Done', (tester) async {
      final rig = await _open(tester);
      final dev = await tester.runAsync(rig.deviceId);
      rig.serverPremium(
        (await tester.runAsync(
          () => rig.minter.mint(
            deviceId: dev!,
            expiresAt: DateTime.utc(2026, 12, 10, 6),
          ),
        ))!,
      );
      rig.api.on(
        'POST',
        '/v1/purchases/google',
        (_) => const FakeReply(200, {'premium': true}),
      );
      rig.store.emit(
        const StorePurchase(
          productId: 'premium_yearly',
          status: StorePurchaseStatus.purchased,
          proof: 't',
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      expect(find.text('Premium is on.'), findsOneWidget);
      expect(find.byKey(const ValueKey('paywall-done')), findsOneWidget);
      // What is now on, and the way to the subscription.
      expect(find.text('Unlimited splits'), findsOneWidget);
      expect(find.byKey(const ValueKey('paywall-buy')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('paywall-manage')));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsSectionPage), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Per-category budgets'));
      await tester.pumpAndSettle();
      expect(find.byType(BudgetsPage), findsOneWidget);
    });

    shellTest('a purchase without the account link says so', (tester) async {
      final rig = await _open(tester);
      rig.api.on(
        'POST',
        '/v1/purchases/google',
        (_) => const FakeReply(400, {'error': 'account_link_missing'}),
      );
      rig.store.emit(
        const StorePurchase(
          productId: 'premium_yearly',
          status: StorePurchaseStatus.purchased,
          proof: 't',
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      expect(find.textContaining('did not link this purchase'), findsOneWidget);
    });

    shellTest('owned purchase says so', (tester) async {
      final rig = await _open(tester);
      rig.api.on(
        'POST',
        '/v1/purchases/google',
        (_) => const FakeReply(409, {'error': 'purchase_owned'}),
      );
      rig.store.emit(
        const StorePurchase(
          productId: 'premium_yearly',
          status: StorePurchaseStatus.purchased,
          proof: 't',
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      expect(
        find.text('This purchase belongs to another Fincy account.'),
        findsOneWidget,
      );
    });

    shellTest('Restore asks the store', (tester) async {
      final rig = await _open(tester);
      await tester.tap(find.byKey(const ValueKey('paywall-restore')));
      await tester.pumpAndSettle();
      expect(rig.store.restores, 1);
      expect(
        find.text('No purchases found for this store account.'),
        findsOneWidget,
      );
    });

    shellTest('Restore drops an earlier buy\'s result', (tester) async {
      final rig = await _open(tester);
      rig.store.emit(
        StorePurchase(
          productId: 'premium_yearly',
          status: StorePurchaseStatus.cancelled,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('paywall-restore')));
      await tester.pumpAndSettle();
      expect(
        find.text('No purchases found for this store account.'),
        findsOneWidget,
      );
    });

    shellTest('on Premium the button is Done and goes home', (tester) async {
      await _open(tester, premium: true);
      expect(find.byKey(const ValueKey('paywall-buy')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('paywall-done')));
      await tester.pumpAndSettle();
      expect(find.byType(PaywallPage), findsNothing);
    });

    shellTest('back goes home when nothing is below', (tester) async {
      await _open(tester);
      await tester.tap(find.byKey(const ValueKey('premium-back')));
      await tester.pumpAndSettle();
      expect(find.byType(PaywallPage), findsNothing);
    });

    for (final dark in [true, false]) {
      shellTest('fits 320 dp at 200% text, ${dark ? 'dark' : 'light'}', (
        tester,
      ) async {
        await _open(tester, dark: dark, textScale: 2, size: smallPhone);
        expect(tester.takeException(), isNull);
        expect(find.text('Start 7-day free trial'), findsOneWidget);
      });
    }
  });
}
