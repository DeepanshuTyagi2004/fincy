import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_exception.dart';
import '../api/api_providers.dart';
import '../import_controller.dart';
import 'entitlement_controller.dart';
import 'in_app_store_service.dart';
import 'store_service.dart';

enum PremiumPlan {
  yearly('premium_yearly', '₹799'),
  monthly('premium_monthly', '₹99');

  const PremiumPlan(this.productId, this.fallbackPrice);

  final String productId;

  /// Shown while the store gives no price (offline, store missing).
  final String fallbackPrice;
}

/// Where a buy or restore stands.
enum PurchaseProgress {
  idle,
  pending,
  verifying,
  success,
  cancelled,
  error,

  /// The backend answered 409 `purchase_owned`: another Fincy account holds it.
  owned,
}

@immutable
class PurchaseState {
  const PurchaseState({
    this.plan = PremiumPlan.yearly,
    this.storePrices = const {},
    this.progress = PurchaseProgress.idle,
  });

  final PremiumPlan plan;

  /// Prices the store reported, by plan. Missing plans show the fallback.
  final Map<PremiumPlan, String> storePrices;
  final PurchaseProgress progress;

  String priceOf(PremiumPlan p) => storePrices[p] ?? p.fallbackPrice;

  bool get busy =>
      progress == PurchaseProgress.pending ||
      progress == PurchaseProgress.verifying;

  PurchaseState copyWith({
    PremiumPlan? plan,
    Map<PremiumPlan, String>? storePrices,
    PurchaseProgress? progress,
  }) => PurchaseState(
    plan: plan ?? this.plan,
    storePrices: storePrices ?? this.storePrices,
    progress: progress ?? this.progress,
  );
}

final storeServiceProvider = Provider<StoreService>(
  (ref) => InAppStoreService(),
);

/// Drives the paywall: store prices, the buy and restore calls, and the
/// hand-over of each purchase to the backend. A purchase is completed with
/// the store only after the backend accepted it (SECURITY.md §4).
class PurchaseController extends Notifier<PurchaseState> {
  StoreService get _store => ref.read(storeServiceProvider);

  @override
  PurchaseState build() {
    final sub = _store.purchases.listen(_onPurchase);
    ref.onDispose(sub.cancel);
    return const PurchaseState();
  }

  void select(PremiumPlan plan) => state = state.copyWith(plan: plan);

  /// Reads the store's prices; any failure keeps the fallback prices.
  Future<void> load() async {
    if (!state.busy) state = state.copyWith(progress: PurchaseProgress.idle);
    try {
      if (!await _store.isAvailable()) return;
      final found = await _store.products({
        for (final p in PremiumPlan.values) p.productId,
      });
      state = state.copyWith(
        storePrices: {
          for (final p in PremiumPlan.values)
            for (final f in found)
              if (f.id == p.productId) p: f.price,
        },
      );
    } on Object {
      // The fallback prices stay.
    }
  }

  Future<void> buy() async {
    if (state.busy) return;
    state = state.copyWith(progress: PurchaseProgress.pending);
    try {
      final me = await ref.read(apiClientProvider).get('/v1/me');
      final id = (me as Map<String, Object?>)['id'] as String;
      await _store.buy(state.plan.productId, accountId: id);
    } on Object {
      // Includes /v1/me failing, so no purchase starts unlinked.
      state = state.copyWith(progress: PurchaseProgress.error);
    }
  }

  Future<void> restore() async {
    if (state.busy) return;
    try {
      await _store.restore();
    } on Object {
      state = state.copyWith(progress: PurchaseProgress.error);
    }
  }

  Future<void> _onPurchase(StorePurchase p) async {
    switch (p.status) {
      case StorePurchaseStatus.pending:
        state = state.copyWith(progress: PurchaseProgress.pending);
      case StorePurchaseStatus.cancelled:
        state = state.copyWith(progress: PurchaseProgress.cancelled);
        await _complete(p);
      case StorePurchaseStatus.error:
        state = state.copyWith(progress: PurchaseProgress.error);
        await _complete(p);
      case StorePurchaseStatus.purchased:
      case StorePurchaseStatus.restored:
        await _verify(p);
    }
  }

  Future<void> _verify(StorePurchase p) async {
    state = state.copyWith(progress: PurchaseProgress.verifying);
    final api = ref.read(apiClientProvider);
    try {
      if (ref.read(platformProvider) == TargetPlatform.iOS) {
        await api.post(
          '/v1/purchases/apple',
          body: {'signedTransactionInfo': p.proof},
        );
      } else {
        await api.post(
          '/v1/purchases/google',
          body: {'productId': p.productId, 'purchaseToken': p.proof},
        );
      }
    } on Object catch (e) {
      // Not completed: the store redelivers it on a later start.
      state = state.copyWith(
        progress:
            e is ApiException && e.status == 409 && e.code == 'purchase_owned'
            ? PurchaseProgress.owned
            : PurchaseProgress.error,
      );
      return;
    }
    await ref.read(entitlementControllerProvider.notifier).refresh();
    await _complete(p);
    state = state.copyWith(
      progress: ref.read(entitlementControllerProvider).premium
          ? PurchaseProgress.success
          : PurchaseProgress.error,
    );
  }

  Future<void> _complete(StorePurchase p) async {
    try {
      await _store.complete(p);
    } on Object {
      // The store redelivers; the backend treats a repeat as the same purchase.
    }
  }
}

final purchaseControllerProvider =
    NotifierProvider<PurchaseController, PurchaseState>(PurchaseController.new);
