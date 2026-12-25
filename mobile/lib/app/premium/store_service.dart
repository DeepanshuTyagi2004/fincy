/// A subscription the store sells; [price] is the store's own text
/// (`₹99.00`), never built by the app.
class StoreProduct {
  const StoreProduct({
    required this.id,
    required this.price,
    this.trial = true,
  });

  final String id;

  /// The recurring price of the plan, never a trial price.
  final String price;

  /// Whether buying starts a free trial. Play lists a trial offer only for a
  /// user who is eligible; StoreKit applies its introductory offer by itself.
  final bool trial;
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
  /// The backend refuses a purchase without the link. With [trial], the
  /// store's free-trial offer is bought when it has one, else the plan itself.
  /// Throws when the purchase sheet does not open.
  Future<void> buy(
    String productId, {
    required String accountId,
    bool trial = false,
  });

  Future<void> restore();

  /// Android only: paid purchases the store holds unacknowledged, which means
  /// the backend has not verified them, and pending (unpaid) ones. Shows
  /// nothing and emits nothing on [purchases]. Throws when the store cannot
  /// be asked.
  Future<List<StorePurchase>> unacknowledged();

  /// Tells the store the purchase is delivered. Call only after the backend
  /// accepted it, or the store refunds (Google, within 3 days) or redelivers.
  Future<void> complete(StorePurchase purchase);
}
