import 'package:in_app_purchase/in_app_purchase.dart';

import 'store_service.dart';

/// [StoreService] on the `in_app_purchase` plugin. Thin by design: it needs a
/// device and a store account, so it is left out of the coverage gate and the
/// logic lives in `PurchaseController`.
class InAppStoreService implements StoreService {
  InAppStoreService([InAppPurchase? iap])
    : _iap = iap ?? InAppPurchase.instance;

  final InAppPurchase _iap;
  final Map<String, ProductDetails> _details = {};

  @override
  Future<bool> isAvailable() => _iap.isAvailable();

  @override
  Future<List<StoreProduct>> products(Set<String> ids) async {
    final response = await _iap.queryProductDetails(ids);
    for (final d in response.productDetails) {
      _details[d.id] = d;
    }
    return [
      for (final d in response.productDetails)
        StoreProduct(id: d.id, price: d.price),
    ];
  }

  @override
  Stream<StorePurchase> get purchases => _iap.purchaseStream.expand(
    (list) => list.map(
      (d) => StorePurchase(
        productId: d.productID,
        status: switch (d.status) {
          PurchaseStatus.pending => StorePurchaseStatus.pending,
          PurchaseStatus.purchased => StorePurchaseStatus.purchased,
          PurchaseStatus.restored => StorePurchaseStatus.restored,
          PurchaseStatus.canceled => StorePurchaseStatus.cancelled,
          PurchaseStatus.error => StorePurchaseStatus.error,
        },
        proof: d.verificationData.serverVerificationData,
        handle: d,
      ),
    ),
  );

  @override
  Future<void> buy(String productId, {required String accountId}) async {
    final details = _details[productId];
    if (details == null) throw StateError('unknown product $productId');
    await _iap.buyNonConsumable(
      // applicationUserName is Play's obfuscatedAccountId, and on StoreKit 2
      // (the plugin default) the appAccountToken.
      purchaseParam: PurchaseParam(
        productDetails: details,
        applicationUserName: accountId,
      ),
    );
  }

  @override
  Future<void> restore() => _iap.restorePurchases();

  @override
  Future<void> complete(StorePurchase purchase) async {
    final handle = purchase.handle;
    if (handle is PurchaseDetails && handle.pendingCompletePurchase) {
      await _iap.completePurchase(handle);
    }
  }
}
