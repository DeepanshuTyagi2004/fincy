import 'dart:async';

import 'package:fincy/app/premium/in_app_store_service.dart';
import 'package:fincy/app/premium/store_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase_platform_interface/in_app_purchase_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class _Platform extends InAppPurchasePlatform with MockPlatformInterfaceMixin {
  final updates = StreamController<List<PurchaseDetails>>.broadcast();
  final completed = <PurchaseDetails>[];
  final bought = <PurchaseParam>[];
  int restores = 0;
  bool available = true;

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => updates.stream;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> ids) async =>
      ProductDetailsResponse(
        productDetails: [
          for (final id in ids.where((i) => i != 'gone')) _details(id),
        ],
        notFoundIDs: const ['gone'],
      );

  @override
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam}) async {
    bought.add(purchaseParam);
    return true;
  }

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async =>
      completed.add(purchase);

  @override
  Future<void> restorePurchases({String? applicationUserName}) async =>
      restores++;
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
}
