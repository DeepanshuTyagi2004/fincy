import 'dart:async';

import 'package:fincy/app/premium/in_app_store_service.dart';
import 'package:fincy/app/premium/store_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase_platform_interface/in_app_purchase_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class _Platform extends InAppPurchasePlatform with MockPlatformInterfaceMixin {
  final updates = StreamController<List<PurchaseDetails>>.broadcast();
  final completed = <PurchaseDetails>[];
  final bought = <PurchaseParam>[];
  int restores = 0;
  bool available = true;
  bool launches = true;

  /// When set, products come back as Play lists them: one per offer.
  List<ProductDetails>? catalogue;

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => updates.stream;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> ids) async {
    final listed = catalogue;
    if (listed != null) {
      return ProductDetailsResponse(
        productDetails: listed,
        notFoundIDs: const [],
      );
    }
    return ProductDetailsResponse(
      productDetails: [
        for (final id in ids.where((i) => i != 'gone')) _details(id),
      ],
      notFoundIDs: const ['gone'],
    );
  }

  @override
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam}) async {
    bought.add(purchaseParam);
    return launches;
  }

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async =>
      completed.add(purchase);

  @override
  Future<void> restorePurchases({String? applicationUserName}) async =>
      restores++;
}

class _Addition implements InAppPurchaseAndroidPlatformAddition {
  _Addition(this.held, {this.error});
  final List<GooglePlayPurchaseDetails> held;
  final IAPError? error;

  @override
  Future<QueryPurchaseDetailsResponse> queryPastPurchases({
    String? applicationUserName,
  }) async => QueryPurchaseDetailsResponse(pastPurchases: held, error: error);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

ProductDetails _details(String id) => ProductDetails(
  id: id,
  title: id,
  description: '',
  price: '₹99.00',
  rawPrice: 99,
  currencyCode: 'INR',
);

PurchaseDetails _purchase(PurchaseStatus status, {bool pending = false}) =>
    PurchaseDetails(
      purchaseID: 'GPA.1',
      productID: 'premium_monthly',
      verificationData: PurchaseVerificationData(
        localVerificationData: 'local',
        serverVerificationData: 'server-proof',
        source: 'google_play',
      ),
      transactionDate: null,
      status: status,
    )..pendingCompletePurchase = pending;

void main() {
  late _Platform platform;
  late InAppStoreService service;

  setUp(() {
    platform = _Platform();
    InAppPurchasePlatform.instance = platform;
    service = InAppStoreService();
  });

  test('availability and products come from the platform', () async {
    expect(await service.isAvailable(), isTrue);
    final found = await service.products({'premium_monthly', 'gone'});
    expect(found.map((p) => (p.id, p.price)), [('premium_monthly', '₹99.00')]);
  });

  test('every plugin status maps to ours, with proof, id and handle', () async {
    final got = <StorePurchase>[];
    final sub = service.purchases.listen(got.add);
    platform.updates.add([for (final s in PurchaseStatus.values) _purchase(s)]);
    await pumpEventQueue();
    await sub.cancel();
    expect(got.map((p) => p.status), [
      StorePurchaseStatus.pending,
      StorePurchaseStatus.purchased,
      StorePurchaseStatus.error,
      StorePurchaseStatus.restored,
      StorePurchaseStatus.cancelled,
    ]);
    expect(got.first.productId, 'premium_monthly');
    expect(got.first.proof, 'server-proof');
    expect(got.first.id, 'GPA.1');
    expect(got.first.handle, isA<PurchaseDetails>());
  });

  test('buy links the purchase to the account', () async {
    await service.products({'premium_monthly'});
    await service.buy('premium_monthly', accountId: 'uid-1');
    expect(platform.bought.single.productDetails.id, 'premium_monthly');
    expect(platform.bought.single.applicationUserName, 'uid-1');
  });

  test('buying an unknown product throws', () async {
    expect(
      () => service.buy('premium_monthly', accountId: 'uid-1'),
      throwsStateError,
    );
  });

  test('a purchase sheet that fails to launch throws', () async {
    platform.launches = false;
    await service.products({'premium_monthly'});
    await expectLater(
      service.buy('premium_monthly', accountId: 'uid-1'),
      throwsStateError,
    );
  });

  test('restore asks the platform', () async {
    await service.restore();
    expect(platform.restores, 1);
  });

  test('complete finishes only what the store still waits on', () async {
    final waiting = _purchase(PurchaseStatus.purchased, pending: true);
    await service.complete(
      StorePurchase(
        productId: 'p',
        status: StorePurchaseStatus.purchased,
        handle: waiting,
      ),
    );
    expect(platform.completed, [waiting]);

    await service.complete(
      StorePurchase(
        productId: 'p',
        status: StorePurchaseStatus.purchased,
        handle: _purchase(PurchaseStatus.purchased),
      ),
    );
    await service.complete(
      const StorePurchase(productId: 'p', status: StorePurchaseStatus.error),
    );
    expect(platform.completed, hasLength(1));
  });

  test('unacknowledged lists unpaid and unacknowledged purchases', () async {
    GooglePlayPurchaseDetails held(
      String token, {
      bool acknowledged = false,
      PurchaseStateWrapper state = PurchaseStateWrapper.purchased,
    }) => GooglePlayPurchaseDetails.fromPurchase(
      PurchaseWrapper(
        orderId: 'GPA.$token',
        packageName: 'p',
        purchaseTime: 0,
        purchaseToken: token,
        signature: '',
        products: const ['premium_yearly'],
        isAutoRenewing: true,
        originalJson: '{}',
        isAcknowledged: acknowledged,
        purchaseState: state,
      ),
    ).single;
    InAppPurchasePlatformAddition.instance = _Addition([
      held('new'),
      held('acked', acknowledged: true),
      held('unpaid', state: PurchaseStateWrapper.pending),
    ]);
    addTearDown(() => InAppPurchasePlatformAddition.instance = null);

    final got = await service.unacknowledged();

    expect(got.map((p) => (p.proof, p.status, p.id)), [
      ('new', StorePurchaseStatus.purchased, 'GPA.new'),
      ('unpaid', StorePurchaseStatus.pending, 'GPA.unpaid'),
    ]);
    expect(got.first.handle, isA<GooglePlayPurchaseDetails>());
  });

  test('a failed store query throws instead of listing nothing', () async {
    InAppPurchasePlatformAddition.instance = _Addition(
      const [],
      error: IAPError(source: 'google_play', code: 'x', message: ''),
    );
    addTearDown(() => InAppPurchasePlatformAddition.instance = null);
    await expectLater(service.unacknowledged(), throwsA(isA<IAPError>()));
  });

  test(
    'an unpaid purchase that restore marks restored stays pending',
    () async {
      final unpaid = GooglePlayPurchaseDetails.fromPurchase(
        const PurchaseWrapper(
          orderId: 'GPA.1',
          packageName: 'p',
          purchaseTime: 0,
          purchaseToken: 'tok',
          signature: '',
          products: ['premium_yearly'],
          isAutoRenewing: true,
          originalJson: '{}',
          isAcknowledged: false,
          purchaseState: PurchaseStateWrapper.pending,
        ),
      ).single..status = PurchaseStatus.restored;
      final got = <StorePurchase>[];
      final sub = service.purchases.listen(got.add);
      platform.updates.add([unpaid]);
      await pumpEventQueue();
      await sub.cancel();
      expect(got.single.status, StorePurchaseStatus.pending);
    },
  );

  group('Play offers', () {
    PricingPhaseWrapper phase(
      String price,
      int micros,
      RecurrenceMode mode, {
      int cycles = 0,
    }) => PricingPhaseWrapper(
      billingCycleCount: cycles,
      billingPeriod: 'P1Y',
      formattedPrice: price,
      priceAmountMicros: micros,
      priceCurrencyCode: 'INR',
      recurrenceMode: mode,
    );

    SubscriptionOfferDetailsWrapper offer(
      String token,
      List<PricingPhaseWrapper> phases, {
      String? offerId,
    }) => SubscriptionOfferDetailsWrapper(
      basePlanId: 'base',
      offerId: offerId,
      offerTags: const [],
      offerIdToken: token,
      pricingPhases: phases,
    );

    /// The product as the plugin lists it: one entry per offer, in [order].
    List<GooglePlayProductDetails> listed(
      String id,
      List<SubscriptionOfferDetailsWrapper> offers,
    ) => GooglePlayProductDetails.fromProductDetails(
      ProductDetailsWrapper(
        description: '',
        name: id,
        productId: id,
        productType: ProductType.subs,
        title: id,
        subscriptionOfferDetails: offers,
      ),
    );

    final basePlan = offer('base-token', [
      phase('₹799.00', 799000000, RecurrenceMode.infiniteRecurring),
    ]);
    final trialOffer = offer('trial-token', [
      phase('Free', 0, RecurrenceMode.finiteRecurring, cycles: 1),
      phase('₹799.00', 799000000, RecurrenceMode.infiniteRecurring),
    ], offerId: 'trial');

    for (final order in ['base first', 'trial first']) {
      test('shows the recurring price, never Free ($order)', () async {
        platform.catalogue = listed('premium_yearly', [
          if (order == 'base first') ...[
            basePlan,
            trialOffer,
          ] else ...[
            trialOffer,
            basePlan,
          ],
        ]);
        final found = await service.products({'premium_yearly'});
        expect(found.single.price, '₹799.00');
        expect(found.single.trial, isTrue);
      });
    }

    test('without an eligible trial offer there is no trial', () async {
      platform.catalogue = listed('premium_yearly', [basePlan]);
      final found = await service.products({'premium_yearly'});
      expect(found.single.trial, isFalse);
    });

    test('a base plan with no open-ended phase shows its last phase', () async {
      platform.catalogue = listed('premium_yearly', [
        offer('t', [phase('₹99.00', 99000000, RecurrenceMode.finiteRecurring)]),
      ]);
      final found = await service.products({'premium_yearly'});
      expect(found.single.price, '₹99.00');
    });

    test('a product with no base plan is not offered', () async {
      platform.catalogue = [
        ...listed('premium_monthly', [trialOffer]),
        ...listed('premium_yearly', [basePlan]),
      ];
      final found = await service.products({
        'premium_yearly',
        'premium_monthly',
      });
      expect(found.map((p) => p.id), ['premium_yearly']);
    });

    test('a trial buy uses the trial offer token', () async {
      platform.catalogue = listed('premium_yearly', [basePlan, trialOffer]);
      await service.products({'premium_yearly'});
      await service.buy('premium_yearly', accountId: 'uid', trial: true);
      final param = platform.bought.single as GooglePlayPurchaseParam;
      expect(param.offerToken, 'trial-token');
      expect(param.applicationUserName, 'uid');
    });

    test('a plain buy uses the base plan, even when a trial exists', () async {
      platform.catalogue = listed('premium_yearly', [trialOffer, basePlan]);
      await service.products({'premium_yearly'});
      await service.buy('premium_yearly', accountId: 'uid');
      expect(
        (platform.bought.single as GooglePlayPurchaseParam).offerToken,
        'base-token',
      );
    });

    test('a trial buy without a trial offer falls back to the plan', () async {
      platform.catalogue = listed('premium_yearly', [basePlan]);
      await service.products({'premium_yearly'});
      await service.buy('premium_yearly', accountId: 'uid', trial: true);
      expect(
        (platform.bought.single as GooglePlayPurchaseParam).offerToken,
        'base-token',
      );
    });
  });
}
