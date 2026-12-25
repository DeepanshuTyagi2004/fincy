import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import 'store_service.dart';

/// [StoreService] on the `in_app_purchase` plugin. Tests inject the platform
/// through `InAppPurchasePlatform.instance`.
class InAppStoreService implements StoreService {
  InAppStoreService([InAppPurchase? iap])
    : _iap = iap ?? InAppPurchase.instance;

  final InAppPurchase _iap;

  /// The plan itself, by product id: what is bought without a trial.
  final Map<String, ProductDetails> _details = {};

  /// Play's free-trial offer, by product id, when the user may have it.
  final Map<String, GooglePlayProductDetails> _trials = {};

  @override
  Future<bool> isAvailable() => _iap.isAvailable();

  /// Play lists a subscription once per offer (base plan and each offer share
  /// the id, and `price` is the offer's first phase, "Free" for a trial). The
  /// plan is the offer without an offer id, shown at its recurring price; the
  /// trial is an offer that starts with a free phase.
  @override
  Future<List<StoreProduct>> products(Set<String> ids) async {
    final response = await _iap.queryProductDetails(ids);
    final found = <StoreProduct>[];
    final seen = <String>{};
    _details.clear();
    _trials.clear();
    for (final d in response.productDetails) {
      if (d is! GooglePlayProductDetails) {
        // StoreKit: one entry per product, unchanged.
        _details[d.id] = d;
        found.add(StoreProduct(id: d.id, price: d.price));
        continue;
      }
      final offer = _offerOf(d);
      if (offer == null) continue;
      if (offer.offerId == null) {
        if (!seen.add(d.id)) continue;
        _details[d.id] = d;
        final phases = offer.pricingPhases;
        final recurring = phases.lastWhere(
          (p) => p.recurrenceMode == RecurrenceMode.infiniteRecurring,
          orElse: () => phases.last,
        );
        found.add(StoreProduct(id: d.id, price: recurring.formattedPrice));
      } else if (offer.pricingPhases.first.priceAmountMicros == 0) {
        _trials.putIfAbsent(d.id, () => d);
      }
    }
    return [
      for (final p in found)
        StoreProduct(
          id: p.id,
          price: p.price,
          trial: _details[p.id] is! GooglePlayProductDetails
              ? true
              : _trials.containsKey(p.id),
        ),
    ];
  }

  SubscriptionOfferDetailsWrapper? _offerOf(GooglePlayProductDetails d) {
    final index = d.subscriptionIndex;
    final offers = d.productDetails.subscriptionOfferDetails;
    if (index == null || offers == null || index >= offers.length) return null;
    return offers[index];
  }

  @override
  Stream<StorePurchase> get purchases =>
      _iap.purchaseStream.expand((list) => list.map(_toStorePurchase));

  StorePurchase _toStorePurchase(PurchaseDetails d) => StorePurchase(
    productId: d.productID,
    status: switch (d.status) {
      // Play's restore marks every held purchase as restored, unpaid ones too.
      _
          when d is GooglePlayPurchaseDetails &&
              d.billingClientPurchase.purchaseState ==
                  PurchaseStateWrapper.pending =>
        StorePurchaseStatus.pending,
      PurchaseStatus.pending => StorePurchaseStatus.pending,
      PurchaseStatus.purchased => StorePurchaseStatus.purchased,
      PurchaseStatus.restored => StorePurchaseStatus.restored,
      PurchaseStatus.canceled => StorePurchaseStatus.cancelled,
      PurchaseStatus.error => StorePurchaseStatus.error,
    },
    proof: d.verificationData.serverVerificationData,
    id: d.purchaseID,
    handle: d,
  );

  @override
  Future<void> buy(
    String productId, {
    required String accountId,
    bool trial = false,
  }) async {
    final plan = _details[productId];
    if (plan == null) throw StateError('unknown product $productId');
    // applicationUserName is Play's obfuscatedAccountId, and on StoreKit 2
    // (the plugin default) the appAccountToken.
    final PurchaseParam param;
    if (plan is GooglePlayProductDetails) {
      final chosen = trial ? (_trials[productId] ?? plan) : plan;
      param = GooglePlayPurchaseParam(
        productDetails: chosen,
        applicationUserName: accountId,
        offerToken: _offerOf(chosen)?.offerIdToken,
      );
    } else {
      param = PurchaseParam(
        productDetails: plan,
        applicationUserName: accountId,
      );
    }
    // `false`: the sheet never opened, so no purchase update will follow.
    if (!await _iap.buyNonConsumable(purchaseParam: param)) {
      throw StateError('purchase sheet did not open');
    }
  }

  @override
  Future<void> restore() => _iap.restorePurchases();

  @override
  Future<List<StorePurchase>> unacknowledged() async {
    final held = await _iap
        .getPlatformAddition<InAppPurchaseAndroidPlatformAddition>()
        .queryPastPurchases();
    // A failed query is not "the store holds nothing".
    if (held.error != null && held.pastPurchases.isEmpty) throw held.error!;
    return [
      for (final d in held.pastPurchases)
        if (d.status == PurchaseStatus.pending ||
            d.status == PurchaseStatus.purchased && d.pendingCompletePurchase)
          _toStorePurchase(d),
    ];
  }

  @override
  Future<void> complete(StorePurchase purchase) async {
    final handle = purchase.handle;
    if (handle is PurchaseDetails && handle.pendingCompletePurchase) {
      await _iap.completePurchase(handle);
    }
  }
}
