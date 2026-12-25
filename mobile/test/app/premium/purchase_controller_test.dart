import 'dart:async';
import 'dart:io';

import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy/app/clock.dart';
import 'package:fincy/app/import_controller.dart';
import 'package:fincy/app/premium/purchase_controller.dart';
import 'package:fincy/app/premium/store_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';

import '../../support/fake_api.dart';
import '../../support/premium_support.dart';

StorePurchase _bought(
  StorePurchaseStatus status, {
  String id = 'premium_yearly',
  String proof = 'tok-1',
}) => StorePurchase(productId: id, status: status, proof: proof);

class _Rig {
  _Rig(this.rig, this.c);
  final PremiumRig rig;
  final ProviderContainer c;

  PurchaseController get ctl => c.read(purchaseControllerProvider.notifier);
  PurchaseState get state => c.read(purchaseControllerProvider);
  FakeStore get store => rig.store;
}

Future<_Rig> _make({
  TargetPlatform platform = TargetPlatform.android,
  bool premiumAfter = true,
  AuthState auth = const Ready(),
  DateTime Function()? clock,
}) async {
  final rig = await PremiumRig.create();
  final dev = await rig.deviceId();
  if (premiumAfter) {
    rig.serverPremium(
      await rig.minter.mint(
        deviceId: dev,
        expiresAt: premiumNow.add(const Duration(hours: 24)),
      ),
    );
  } else {
    rig.serverFree();
  }
  final c = ProviderContainer(
    overrides: [
      ...rig.overrides(),
      platformProvider.overrideWithValue(platform),
      initialAuthStateProvider.overrideWithValue(auth),
      if (clock != null) clockSourceProvider.overrideWithValue(clock),
    ],
  );
  addTearDown(c.dispose);
  c.read(purchaseControllerProvider); // starts listening to the store
  return _Rig(rig, c);
}

void main() {
  group('free trial', () {
    test('is offered unless the store says this user has none', () async {
      final r = await _make();
      expect(r.state.trialOffered, isTrue);
      r.store.catalogue = [
        const StoreProduct(
          id: 'premium_yearly',
          price: '₹749.00',
          trial: false,
        ),
        const StoreProduct(id: 'premium_monthly', price: '₹95.00'),
      ];
      await r.ctl.load();
      expect(r.state.trialOffered, isFalse);
      r.ctl.select(PremiumPlan.monthly);
      expect(r.state.trialOffered, isTrue);
    });

    test('buy asks the store for the trial only when it is offered', () async {
      final r = await _make();
      r.store.catalogue = [
        const StoreProduct(
          id: 'premium_yearly',
          price: '₹749.00',
          trial: false,
        ),
        const StoreProduct(id: 'premium_monthly', price: '₹95.00'),
      ];
      await r.ctl.load();
      await r.ctl.buy();
      // The first sheet was dismissed.
      r.store.emit(_bought(StorePurchaseStatus.cancelled));
      await pumpEventQueue();
      r.ctl.select(PremiumPlan.monthly);
      await r.ctl.buy();
      expect(r.store.trials, [false, true]);
    });
  });

  group('prices', () {
    test('come from the store', () async {
      final r = await _make();
      await r.ctl.load();
      expect(r.state.priceOf(PremiumPlan.yearly), '₹749');
      expect(r.state.priceOf(PremiumPlan.monthly), '₹95');
    });

    test('fall back to 799 and 99 when the store is unavailable', () async {
      final r = await _make();
      r.store.available = false;
      await r.ctl.load();
      expect(r.state.priceOf(PremiumPlan.yearly), '₹799');
      expect(r.state.priceOf(PremiumPlan.monthly), '₹99');
    });

    test('fall back when the store errors or lacks a product', () async {
      final r = await _make();
      r.store.productsThrow = true;
      await r.ctl.load();
      expect(r.state.priceOf(PremiumPlan.yearly), '₹799');
      r.store
        ..productsThrow = false
        ..catalogue = const [StoreProduct(id: 'premium_monthly', price: '₹95')];
      await r.ctl.load();
      expect(r.state.priceOf(PremiumPlan.monthly), '₹95');
      expect(r.state.priceOf(PremiumPlan.yearly), '₹799');
    });

    test('plan selection', () async {
      final r = await _make();
      expect(r.state.plan, PremiumPlan.yearly);
      r.ctl.select(PremiumPlan.monthly);
      expect(r.state.plan, PremiumPlan.monthly);
    });
  });

  group('buying', () {
    test('Android: token goes to /purchases/google, then entitlement, '
        'then the store is told', () async {
      final r = await _make();
      r.rig.api.on('POST', '/v1/purchases/google', (_) {
        expect(r.store.completed, isEmpty);
        return const FakeReply(200, {'premium': true});
      });
      r.ctl.select(PremiumPlan.monthly);
      await r.ctl.buy();
      expect(r.store.bought, ['premium_monthly']);
      expect(r.store.accounts, ['uid-1']);
      expect(r.state.progress, PurchaseProgress.pending);

      r.store.emit(
        _bought(StorePurchaseStatus.purchased, id: 'premium_monthly'),
      );
      await pumpEventQueue();

      expect(
        r.rig.api.requests.firstWhere((q) => q.path.contains('google')).body,
        {'productId': 'premium_monthly', 'purchaseToken': 'tok-1'},
      );
      expect(r.rig.api.count('GET', '/v1/entitlements'), 1);
      expect(r.store.completed, hasLength(1));
      expect(r.state.progress, PurchaseProgress.success);
      expect(r.c.read(entitlementProvider).premium, isTrue);
    });

    test('iPhone: signed transaction goes to /purchases/apple', () async {
      final r = await _make(platform: TargetPlatform.iOS);
      r.rig.api.on(
        'POST',
        '/v1/purchases/apple',
        (_) => const FakeReply(200, {'premium': true}),
      );
      r.store.emit(_bought(StorePurchaseStatus.restored, proof: 'jws'));
      await pumpEventQueue();
      expect(
        r.rig.api.requests.firstWhere((q) => q.path.contains('apple')).body,
        {'signedTransactionInfo': 'jws'},
      );
      expect(r.state.progress, PurchaseProgress.success);
      expect(r.rig.api.count('POST', '/v1/purchases/google'), 0);
    });

    test('409 purchase_owned on iPhone shows owned and finishes it', () async {
      final r = await _make(platform: TargetPlatform.iOS);
      r.rig.api.on(
        'POST',
        '/v1/purchases/apple',
        (_) => const FakeReply(409, {'error': 'purchase_owned'}),
      );
      r.store.emit(_bought(StorePurchaseStatus.restored));
      await pumpEventQueue();
      expect(r.state.progress, PurchaseProgress.owned);
      expect(r.store.completed, hasLength(1));
    });

    test('409 purchase_owned on Android shows owned and does not acknowledge '
        "another account's purchase", () async {
      final r = await _make();
      r.rig.api.on(
        'POST',
        '/v1/purchases/google',
        (_) => const FakeReply(409, {'error': 'purchase_owned'}),
      );
      r.store.emit(_bought(StorePurchaseStatus.restored));
      await pumpEventQueue();
      expect(r.state.progress, PurchaseProgress.owned);
      expect(r.store.completed, isEmpty);
    });

    test('another 409 or a server or network error is a plain error', () async {
      final r = await _make();
      r.rig.api.on(
        'POST',
        '/v1/purchases/google',
        (_) => const FakeReply(409, {'error': 'other'}),
      );
      r.store.emit(_bought(StorePurchaseStatus.purchased));
      await pumpEventQueue();
      expect(r.state.progress, PurchaseProgress.error);

      r.rig.api.on(
        'POST',
        '/v1/purchases/google',
        (_) => const FakeReply(500, {'error': 'x'}),
      );
      r.store.emit(_bought(StorePurchaseStatus.purchased));
      await pumpEventQueue();
      expect(r.state.progress, PurchaseProgress.error);
      expect(r.store.completed, isEmpty);
    });

    test(
      'accepted but no token yet: error shown, purchase completed',
      () async {
        final r = await _make(premiumAfter: false);
        r.rig.api.on(
          'POST',
          '/v1/purchases/google',
          (_) => const FakeReply(200, {'premium': true}),
        );
        r.store.emit(_bought(StorePurchaseStatus.purchased));
        await pumpEventQueue();
        expect(r.state.progress, PurchaseProgress.error);
        expect(r.store.completed, hasLength(1));
      },
    );

    test('a store complete() failure is swallowed', () async {
      final r = await _make();
      r.store.completeThrows = true;
      r.rig.api.on(
        'POST',
        '/v1/purchases/google',
        (_) => const FakeReply(200, {'premium': true}),
      );
      r.store.emit(_bought(StorePurchaseStatus.purchased));
      await pumpEventQueue();
      expect(r.state.progress, PurchaseProgress.success);
    });

    test('pending, cancelled and error updates', () async {
      final r = await _make();
      r.store.emit(_bought(StorePurchaseStatus.pending));
      await pumpEventQueue();
      expect(r.state.progress, PurchaseProgress.idle);
      expect(r.state.awaiting, {PremiumPlan.yearly});
      expect(r.state.busy, isFalse);
      expect(r.state.canBuy, isFalse);

      r.store.emit(_bought(StorePurchaseStatus.cancelled));
      await pumpEventQueue();
      expect(r.state.progress, PurchaseProgress.cancelled);
      expect(r.state.awaiting, isEmpty);

      r.store.emit(_bought(StorePurchaseStatus.error));
      await pumpEventQueue();
      expect(r.state.progress, PurchaseProgress.error);
      expect(r.store.completed, hasLength(2));
      expect(r.rig.api.count('POST', '/v1/purchases/google'), 0);
    });

    test('offline: buy says offline and starts no purchase', () async {
      final rig = await PremiumRig.create(
        client: MockClient((_) async => throw const SocketException('off')),
      );
      final c = ProviderContainer(overrides: rig.overrides());
      addTearDown(c.dispose);
      c.read(purchaseControllerProvider);
      await c.read(purchaseControllerProvider.notifier).buy();
      expect(rig.store.bought, isEmpty);
      expect(
        c.read(purchaseControllerProvider).progress,
        PurchaseProgress.offline,
      );
    });

    test('offline: a restored purchase that cannot reach the backend says '
        'offline and is not completed', () async {
      final rig = await PremiumRig.create(
        client: MockClient((_) async => throw const SocketException('off')),
      );
      final c = ProviderContainer(overrides: rig.overrides());
      addTearDown(c.dispose);
      c.read(purchaseControllerProvider);
      rig.store.emit(_bought(StorePurchaseStatus.restored));
      await pumpEventQueue();
      expect(
        c.read(purchaseControllerProvider).progress,
        PurchaseProgress.offline,
      );
      expect(rig.store.completed, isEmpty);
    });

    test('no purchase starts when /v1/me fails', () async {
      final r = await _make();
      r.rig.api.on('GET', '/v1/me', (_) => const FakeReply(500));
      await r.ctl.buy();
      expect(r.store.bought, isEmpty);
      expect(r.state.progress, PurchaseProgress.error);
    });

    test('400 account_link_missing: own state, not completed, once per '
        'transaction id per session, again at the next launch', () async {
      final r = await _make();
      r.rig.api.on(
        'POST',
        '/v1/purchases/google',
        (_) => const FakeReply(400, {'error': 'account_link_missing'}),
      );
      StorePurchase p() => const StorePurchase(
        productId: 'premium_yearly',
        status: StorePurchaseStatus.purchased,
        proof: 'tok-1',
        id: 'GPA.1',
      );
      r.store.emit(p());
      await pumpEventQueue();
      expect(r.state.progress, PurchaseProgress.accountLinkMissing);
      expect(r.store.completed, isEmpty);
      expect(r.rig.api.count('POST', '/v1/purchases/google'), 1);

      // Redelivered in the same session: no post, no message again.
      r.ctl.select(PremiumPlan.monthly); // any state change
      await r.ctl.load(); // clears the message
      expect(r.state.progress, PurchaseProgress.idle);
      r.store.emit(p());
      await pumpEventQueue();
      expect(r.state.progress, PurchaseProgress.idle);
      expect(r.rig.api.count('POST', '/v1/purchases/google'), 1);

      // A new launch (new controller) shows it once more.
      final next = ProviderContainer(
        overrides: [
          ...r.rig.overrides(),
          platformProvider.overrideWithValue(TargetPlatform.android),
        ],
      );
      addTearDown(next.dispose);
      next.read(purchaseControllerProvider);
      r.store.emit(p());
      await pumpEventQueue();
      expect(
        next.read(purchaseControllerProvider).progress,
        PurchaseProgress.accountLinkMissing,
      );
      expect(r.rig.api.count('POST', '/v1/purchases/google'), 2);
    });

    test(
      'an owned purchase seen again is still not acknowledged on Android',
      () async {
        final r = await _make();
        r.rig.api.on(
          'POST',
          '/v1/purchases/google',
          (_) => const FakeReply(409, {'error': 'purchase_owned'}),
        );
        r.store.emit(_bought(StorePurchaseStatus.purchased));
        await pumpEventQueue();
        expect(r.store.completed, isEmpty);
      },
    );

    test('buy that throws is an error; buy while busy does nothing', () async {
      final r = await _make();
      r.store.buyThrows = true;
      await r.ctl.buy();
      expect(r.state.progress, PurchaseProgress.error);

      r.store.buyThrows = false;
      await r.ctl.buy(); // the sheet is open
      await r.ctl.buy();
      expect(r.store.bought, hasLength(1));
      await r.ctl.restore();
      expect(r.store.restores, 0);
    });

    test(
      'a pending payment keeps Buy off for both plans, not Restore',
      () async {
        final r = await _make();
        r.store.emit(_bought(StorePurchaseStatus.pending));
        await pumpEventQueue();
        await r.ctl.buy();
        expect(r.store.bought, isEmpty);
        await r.ctl.restore();
        expect(r.store.restores, 1);
        r.ctl.select(PremiumPlan.monthly);
        await r.ctl.buy();
        expect(r.store.bought, isEmpty);
      },
    );

    test('load resets a finished state but not a busy one', () async {
      final r = await _make();
      r.store.emit(_bought(StorePurchaseStatus.cancelled));
      await pumpEventQueue();
      await r.ctl.load();
      expect(r.state.progress, PurchaseProgress.idle);
      await r.ctl.buy();
      await r.ctl.load();
      expect(r.state.progress, PurchaseProgress.pending);
      r.store.emit(_bought(StorePurchaseStatus.pending));
      await pumpEventQueue();
      await r.ctl.load();
      expect(r.state.awaiting, {PremiumPlan.yearly});
    });
  });

  group('recovering an unverified purchase', () {
    const waiting = StorePurchase(
      productId: 'premium_yearly',
      status: StorePurchaseStatus.purchased,
      proof: 'tok-1',
      id: 'GPA.1',
    );

    void accepts(_Rig r) => r.rig.api.on(
      'POST',
      '/v1/purchases/google',
      (_) => const FakeReply(200, {'premium': true}),
    );

    int posts(_Rig r) => r.rig.api.count('POST', '/v1/purchases/google');

    test('is verified, then completed, with nothing shown', () async {
      final r = await _make();
      r.store.waiting = [waiting];
      r.rig.api.on('POST', '/v1/purchases/google', (_) {
        expect(r.store.completed, isEmpty);
        return const FakeReply(200, {'premium': true});
      });
      final shown = <PurchaseProgress>[];
      r.c.listen(
        purchaseControllerProvider,
        (_, next) => shown.add(next.progress),
      );

      await r.ctl.recover();

      expect(posts(r), 1);
      expect(r.store.completed, [waiting]);
      expect(r.c.read(entitlementProvider).premium, isTrue);
      expect(shown, isEmpty);
    });

    for (final (name, reply) in const [
      ('another account owns', FakeReply(409, {'error': 'purchase_owned'})),
      ('with no link', FakeReply(400, {'error': 'account_link_missing'})),
      ('the server fails on', FakeReply(500, {'error': 'x'})),
    ]) {
      test('one $name is left unfinished, with no message', () async {
        final r = await _make();
        r.store.waiting = [waiting];
        r.rig.api.on('POST', '/v1/purchases/google', (_) => reply);
        await r.ctl.recover();
        expect(posts(r), 1);
        expect(r.store.completed, isEmpty);
        expect(r.state.progress, PurchaseProgress.idle);
        expect(r.rig.api.count('GET', '/v1/entitlements'), 0);
      });
    }

    test('runs again only after a minute', () async {
      var now = premiumNow;
      final r = await _make(clock: () => now);
      r.store.waiting = [waiting];
      r.rig.api.on('POST', '/v1/purchases/google', (_) => const FakeReply(500));
      await r.ctl.recover();
      now = now.add(const Duration(seconds: 59));
      await r.ctl.recover();
      expect(r.store.queries, 1);
      expect(posts(r), 1);

      accepts(r);
      now = now.add(const Duration(seconds: 1));
      await r.ctl.recover();
      expect(posts(r), 2);
      expect(r.store.completed, hasLength(1));
    });

    test('does nothing on iPhone or while signed out', () async {
      for (final r in [
        await _make(platform: TargetPlatform.iOS),
        await _make(auth: const SignedOut()),
      ]) {
        r.store.waiting = [waiting];
        await r.ctl.recover();
        expect(r.store.queries, 0);
        expect(posts(r), 0);
      }
    });

    test('does nothing while a purchase is in progress', () async {
      final r = await _make();
      await r.ctl.buy();
      await r.ctl.recover();
      expect(r.store.queries, 0);
    });

    test('a paid UPI purchase is verified on resume after pending', () async {
      final r = await _make();
      accepts(r);
      await r.ctl.buy();
      r.store.emit(_bought(StorePurchaseStatus.pending));
      await pumpEventQueue();
      // The user pays in the UPI app; the store now holds a paid purchase.
      r.store.waiting = [waiting];
      await r.ctl.recover();
      expect(posts(r), 1);
      expect(r.state.awaiting, isEmpty);
    });

    test('keeps a payment the store still holds as pending, also after a '
        'restart, and never posts it', () async {
      final r = await _make();
      r.store.waiting = [_bought(StorePurchaseStatus.pending)];
      await r.ctl.recover();
      expect(r.state.awaiting, {PremiumPlan.yearly});
      expect(r.state.canBuy, isFalse);
      expect(posts(r), 0);
    });

    test('turns Buy on again once the pending purchase is gone', () async {
      final r = await _make();
      r.store.emit(_bought(StorePurchaseStatus.pending));
      await pumpEventQueue();
      await r.ctl.recover();
      expect(r.state.awaiting, isEmpty);
      expect(r.state.canBuy, isTrue);
    });

    test('keeps a pending payment the store query missed', () async {
      final r = await _make();
      final gate = r.store.gate = Completer<void>();
      final recovering = r.ctl.recover();
      r.store.emit(_bought(StorePurchaseStatus.pending));
      await pumpEventQueue();
      gate.complete();
      await recovering;
      expect(r.state.awaiting, {PremiumPlan.yearly});
    });

    test('does nothing while a restore is in progress', () async {
      final r = await _make();
      final gate = r.store.gate = Completer<void>();
      final restoring = r.ctl.restore();
      await r.ctl.recover();
      expect(r.store.queries, 0);
      gate.complete();
      await restoring;
      await r.ctl.recover();
      expect(r.store.queries, 1);
    });

    test('gives way to a purchase started during the store query', () async {
      final r = await _make();
      r.store.waiting = [waiting];
      final gate = r.store.gate = Completer<void>();
      final recovering = r.ctl.recover();
      await r.ctl.buy();
      gate.complete();
      await recovering;
      expect(posts(r), 0);
    });

    test('a failing store query is swallowed', () async {
      final r = await _make();
      r.store.queryThrows = true;
      await r.ctl.recover();
      expect(r.state.progress, PurchaseProgress.idle);
      expect(posts(r), 0);
    });
  });

  group('restore', () {
    test('asks the store', () async {
      final r = await _make();
      await r.ctl.restore();
      expect(r.store.restores, 1);
    });

    test('a failing store is an error', () async {
      final r = await _make();
      r.store.restoreThrows = true;
      await r.ctl.restore();
      expect(r.state.progress, PurchaseProgress.error);
    });
  });
}
