import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy/app/clock.dart';
import 'package:fincy/app/import_controller.dart';
import 'package:fincy/app/premium/purchase_controller.dart';
import 'package:fincy/app/premium/store_service.dart';
import 'package:fincy/features/premium/premium_lifecycle.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
import '../../support/premium_support.dart';

Future<(PremiumRig, ProviderContainer)> _mount(
  WidgetTester tester, {
  AuthState auth = const Ready(),
  List<StorePurchase> waiting = const [],
  DateTime Function()? clock,
}) async {
  final rig = (await tester.runAsync(PremiumRig.create))!;
  rig.store.waiting = waiting;
  final dev = (await tester.runAsync(rig.deviceId))!;
  rig.serverPremium(
    (await tester.runAsync(
      () => rig.minter.mint(
        deviceId: dev,
        expiresAt: premiumNow.add(const Duration(hours: 24)),
      ),
    ))!,
  );
  rig.api.on(
    'POST',
    '/v1/purchases/google',
    (_) => const FakeReply(200, {'premium': true}),
  );
  final container = ProviderContainer(
    overrides: [
      ...rig.overrides(),
      initialAuthStateProvider.overrideWithValue(auth),
      platformProvider.overrideWithValue(TargetPlatform.android),
      if (clock != null) clockSourceProvider.overrideWithValue(clock),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const PremiumLifecycle(child: SizedBox()),
    ),
  );
  await tester.runAsync(() => pumpEventQueue());
  return (rig, container);
}

void main() {
  testWidgets('refreshes at start and loads Premium', (tester) async {
    final (rig, c) = await _mount(tester);
    expect(rig.api.count('GET', '/v1/entitlements'), 1);
    expect(c.read(entitlementProvider).premium, isTrue);
  });

  testWidgets('a purchase delivered before any paywall is verified', (
    tester,
  ) async {
    final (rig, _) = await _mount(tester);
    rig.store.emit(
      const StorePurchase(
        productId: 'premium_yearly',
        status: StorePurchaseStatus.purchased,
        proof: 'tok',
        id: 'GPA.1',
      ),
    );
    await tester.runAsync(() => pumpEventQueue());
    expect(rig.api.count('POST', '/v1/purchases/google'), 1);
    expect(rig.store.completed, hasLength(1));
  });

  testWidgets('a purchase left unverified is recovered at start', (
    tester,
  ) async {
    final (rig, _) = await _mount(
      tester,
      waiting: const [
        StorePurchase(
          productId: 'premium_yearly',
          status: StorePurchaseStatus.purchased,
          proof: 'tok',
          id: 'GPA.1',
        ),
      ],
    );
    expect(rig.api.count('POST', '/v1/purchases/google'), 1);
    expect(rig.store.completed, hasLength(1));
  });

  testWidgets('resume looks for unverified purchases again', (tester) async {
    var now = premiumNow;
    final (rig, _) = await _mount(tester, clock: () => now);
    expect(rig.store.queries, 1);
    now = now.add(const Duration(minutes: 1));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.runAsync(() => pumpEventQueue());
    expect(rig.store.queries, 2);
  });

  testWidgets('resume refreshes again; other states do not', (tester) async {
    final (rig, _) = await _mount(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.runAsync(() => pumpEventQueue());
    expect(rig.api.count('GET', '/v1/entitlements'), 1);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.runAsync(() => pumpEventQueue());
    expect(rig.api.count('GET', '/v1/entitlements'), 2);
  });

  testWidgets('signed out: no refresh until sign-in', (tester) async {
    final (rig, c) = await _mount(tester, auth: const SignedOut());
    expect(rig.api.count('GET', '/v1/entitlements'), 0);
    // Signed out at start: a leftover cached token is wiped (retry of a
    // failed wipe), on every start and resume.
    rig.keys.values['entitlement_token'] = const [1, 2, 3];
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.runAsync(() => pumpEventQueue());
    expect(rig.keys.values['entitlement_token'], isEmpty);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.runAsync(() => pumpEventQueue());
    expect(rig.api.count('GET', '/v1/entitlements'), 0);

    c.read(authStateProvider.notifier).ready();
    await tester.pump();
    await tester.runAsync(() => pumpEventQueue());
    expect(rig.api.count('GET', '/v1/entitlements'), 1);
    expect(c.read(purchaseControllerProvider).progress, PurchaseProgress.idle);

    // Locking and unlocking is not a sign-in.
    c.read(authStateProvider.notifier).lock();
    c.read(authStateProvider.notifier).ready();
    await tester.pump();
    await tester.runAsync(() => pumpEventQueue());
    expect(rig.api.count('GET', '/v1/entitlements'), 1);
  });
}
