/// A subscription the store sells; [price] is the store's own text
/// (`₹99.00`), never built by the app.
class StoreProduct {
  const StoreProduct({required this.id, required this.price});

  final String id;
  final String price;
}

enum StorePurchaseStatus { pending, purchased, restored, cancelled, error }

/// One purchase update from the store. [proof] is what the backend verifies:
/// Google's purchase token or Apple's signed transaction. [handle] is the
/// store's own object, handed back to [StoreService.complete].
class StorePurchase {
  const StorePurchase({
    required this.productId,
    required this.status,
    this.proof = '',
    this.id,
    this.handle,
  });

  /// The store's id for this transaction, when it gives one.
  final String? id;

  final String productId;
  final StorePurchaseStatus status;
  final String proof;
  final Object? handle;
}

/// The store boundary (Google Play Billing / StoreKit through
/// `in_app_purchase`). Tests fake it.
abstract interface class StoreService {
  Future<bool> isAvailable();

  /// The products the store knows among [ids]; empty when it knows none.
  Future<List<StoreProduct>> products(Set<String> ids);

  Stream<StorePurchase> get purchases;

  /// Starts a purchase of [productId] linked to [accountId], the Fincy user
  /// id (a UUID): Play's obfuscated account id, StoreKit's appAccountToken.
  /// The backend refuses a purchase without the link.
  Future<void> buy(String productId, {required String accountId});

  Future<void> restore();

  /// Tells the store the purchase is delivered. Call only after the backend
  /// accepted it, or the store refunds (Google, within 3 days) or redelivers.
  Future<void> complete(StorePurchase purchase);
}
