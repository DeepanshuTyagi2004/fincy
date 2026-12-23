import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy/app/premium/store_service.dart';
import 'package:fincy/app/premium/purchase_controller.dart';
import 'package:fincy/features/premium/paywall_page.dart';
import 'package:fincy/features/premium/trends_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
import '../../support/premium_support.dart';
import '../../support/shell_harness.dart';

Future<PremiumRig> _open(
  WidgetTester tester,
  String path, {
  bool premium = false,
}) async {
  final rig = await PremiumRig.create();
  final engine = await openEngine(tester, messages: sampleMessages);
  await pumpApp(
    tester,
    engine,
    initialLocation: path,
    reducedMotion: true,
    keys: rig.keys,
    overrides: [
      ...rig.screenOverrides(),
      if (premium)
        entitlementProvider.overrideWithValue(const Entitlement(premium: true)),
    ],
  );
  return rig;
}

void main() {
  group('PremiumGate on Insights', () {
    shellTest('Free: the Trends card opens the paywall', (tester) async {
      await _open(tester, '/insights');
      // The card is below the fold.
      final card = find.byKey(const ValueKey('entry-trends'));
      await tester.scrollUntilVisible(
        card,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(card);
      await tester.pumpAndSettle();
      expect(find.byType(PaywallPage), findsOneWidget);
      expect(find.byType(TrendsPage), findsNothing);
    });

    shellTest('Premium: the Trends card opens Trends', (tester) async {
      await _open(tester, '/insights', premium: true);
      // The card is below the fold.
      final card = find.byKey(const ValueKey('entry-trends'));
      await tester.scrollUntilVisible(
        card,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(card);
      await tester.pumpAndSettle();
      expect(find.byType(TrendsPage), findsOneWidget);
      expect(find.byType(PaywallPage), findsNothing);
    });
  });

  shellTest('a purchase from a pushed paywall ends with Done going back', (
    tester,
  ) async {
    final rig = await _open(tester, '/trends');
    await tester.tap(find.text('Unlock with Premium'));
    await tester.pumpAndSettle();
    expect(find.byType(PaywallPage), findsOneWidget);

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
    // The page reads the controller's entitlement, which the purchase flips.
    rig.store.emit(
      StorePurchase(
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
    // Trends now shows real data, not the locked card.
    expect(find.text('Trends are on Premium'), findsNothing);
  });

  test('the default store service is the plugin wrapper', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect(c.read(storeServiceProvider), isA<StoreService>());
  });
}
