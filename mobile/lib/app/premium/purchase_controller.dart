import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_exception.dart';
import '../api/api_providers.dart';
import '../auth/auth_state.dart';
import '../clock.dart';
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

  /// The store sheet is open.
  pending,
  verifying,
  success,
  cancelled,
  error,

  /// The purchase or its hand-over failed because the phone has no internet.
  offline,

  /// The backend answered 409 `purchase_owned`: another Fincy account holds it.
  owned,

  /// The backend answered 400 `account_link_missing`: the store did not carry
  /// the Fincy user id. The purchase stays unfinished; support sorts it out.
  accountLinkMissing,
}

@immutable
class PurchaseState {
  const PurchaseState({
    this.plan = PremiumPlan.yearly,
    this.storePrices = const {},
    this.trials = const {},
    this.progress = PurchaseProgress.idle,
    this.awaiting = const {},
  });

  final PremiumPlan plan;

  /// Prices the store reported, by plan. Missing plans show the fallback.
  final Map<PremiumPlan, String> storePrices;

  /// Plans the store says start with a free trial for this user.
  final Map<PremiumPlan, bool> trials;
  final PurchaseProgress progress;

  /// Plans the store holds as pending: it waits for the money (UPI, cash).
  /// Not [busy], so Restore and [PurchaseController.recover] still run.
  final Set<PremiumPlan> awaiting;

  /// Buy is off for every plan while one waits for the money: nobody pays twice.
  bool get canBuy => !busy && awaiting.isEmpty;

  /// Whether buying the chosen plan starts a trial. Unknown (no store answer)
  /// counts as yes, as before.
  bool get trialOffered => trials[plan] ?? true;

  /// The store writes a whole price as "₹749.00"; the app shows no decimals. A
  /// price with paise stays as it is: it is what will be charged.
  String priceOf(PremiumPlan p) =>
      storePrices[p]?.replaceFirst(RegExp(r'\.00(?!\d)'), '') ??
      p.fallbackPrice;

  bool get busy =>
      progress == PurchaseProgress.pending ||
      progress == PurchaseProgress.verifying;

  PurchaseState copyWith({
    PremiumPlan? plan,
    Map<PremiumPlan, String>? storePrices,
    Map<PremiumPlan, bool>? trials,
    PurchaseProgress? progress,
    Set<PremiumPlan>? awaiting,
  }) => PurchaseState(
    plan: plan ?? this.plan,
    storePrices: storePrices ?? this.storePrices,
    trials: trials ?? this.trials,
    progress: progress ?? this.progress,
    awaiting: awaiting ?? this.awaiting,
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

  /// Transactions already shown as `accountLinkMissing` this session, so a
  /// redelivery does not post or flash the message again.
  final _linkMissingSeen = <String>{};

  static const _recoveryGap = Duration(minutes: 1);
  DateTime? _lastRecovery;
  bool _restoring = false;

  bool get _inProgress => state.busy || _restoring;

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
        trials: {
          for (final p in PremiumPlan.values)
            for (final f in found)
              if (f.id == p.productId) p: f.trial,
        },
      );
    } on Object {
      // The fallback prices stay.
    }
  }

  Future<void> buy() async {
    if (!state.canBuy) return;
    state = state.copyWith(progress: PurchaseProgress.pending);
    try {
      final me = await ref.read(apiClientProvider).get('/v1/me');
      final id = (me as Map<String, Object?>)['id'] as String;
      await _store.buy(
        state.plan.productId,
        accountId: id,
        trial: state.trialOffered,
      );
    } on Object catch (e) {
      // Includes /v1/me failing, so no purchase starts unlinked.
      state = state.copyWith(progress: _failureOf(e));
    }
  }

  Future<void> restore() async {
    if (state.busy) return;
    // An earlier buy's result must not read as this restore's.
    state = state.copyWith(progress: PurchaseProgress.idle);
    _restoring = true;
    try {
      await _store.restore();
    } on Object {
      state = state.copyWith(progress: PurchaseProgress.error);
    } finally {
      _restoring = false;
    }
  }

  /// Android: sends the backend any paid purchase it has not verified (the app
  /// closed, or the server was unreachable), which Play would otherwise refund
  /// after 3 days. Called at start and on resume; shows no result. It also
  /// brings [PurchaseState.awaiting] in line with what the store still holds
  /// as pending. iPhone needs none: StoreKit redelivers unfinished
  /// transactions on [purchases].
  Future<void> recover() async {
    if (ref.read(platformProvider) != TargetPlatform.android) return;
    if (ref.read(authStateProvider) is SignedOut || _inProgress) return;
    final now = ref.read(clockSourceProvider)();
    final last = _lastRecovery;
    if (last != null && now.difference(last) < _recoveryGap) return;
    _lastRecovery = now;
    final awaited = state.awaiting;
    final List<StorePurchase> waiting;
    try {
      waiting = await _store.unacknowledged();
    } on Object {
      return; // The next start or resume asks again.
    }
    // An update that arrived during the query is newer than its answer.
    if (!_inProgress && identical(state.awaiting, awaited)) {
      final held = {
        for (final p in waiting)
          if (p.status == StorePurchaseStatus.pending) ?_planOf(p),
      };
      if (!setEquals(held, awaited)) state = state.copyWith(awaiting: held);
    }
    for (final p in waiting) {
      if (p.status == StorePurchaseStatus.pending) continue;
      // A buy or restore started meanwhile: its own updates take over.
      if (_inProgress) return;
      try {
        await _post(p);
      } on Object {
        // Not accepted (offline, another account's, no link): left
        // unacknowledged, so its owner can still verify it or Play refunds it.
        continue;
      }
      await ref.read(entitlementControllerProvider.notifier).refresh();
      await _complete(p);
    }
  }

  static PremiumPlan? _planOf(StorePurchase p) =>
      PremiumPlan.values.where((v) => v.productId == p.productId).firstOrNull;

  Future<void> _onPurchase(StorePurchase p) async {
    final plan = _planOf(p);
    if (p.status != StorePurchaseStatus.pending &&
        state.awaiting.contains(plan)) {
      state = state.copyWith(awaiting: {...state.awaiting}..remove(plan));
    }
    switch (p.status) {
      case StorePurchaseStatus.pending:
        state = state.copyWith(
          progress: PurchaseProgress.idle,
          awaiting: {...state.awaiting, ?plan},
        );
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
    final key = p.id ?? p.proof;
    if (_linkMissingSeen.contains(key)) return;
    state = state.copyWith(progress: PurchaseProgress.verifying);
    try {
      await _post(p);
    } on Object catch (e) {
      final status = e is ApiException ? e.status : 0;
      final code = e is ApiException ? e.code : null;
      if (status == 409 && code == 'purchase_owned') {
        // Another Fincy account already holds it. iPhone: finish it so the
        // store stops redelivering. Android: finishing is acknowledging, which
        // is for its owner (or Play's refund), and Play does not redeliver.
        state = state.copyWith(progress: PurchaseProgress.owned);
        if (ref.read(platformProvider) == TargetPlatform.iOS) {
          await _complete(p);
        }
      } else if (status == 400 && code == 'account_link_missing') {
        // Not completed: Play refunds an unacknowledged purchase after 3
        // days and StoreKit redelivers it at the next launch.
        _linkMissingSeen.add(key);
        state = state.copyWith(progress: PurchaseProgress.accountLinkMissing);
      } else {
        // Not completed: the store redelivers it on a later start.
        state = state.copyWith(progress: _failureOf(e));
      }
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

  /// The backend's verify call; returns only when it accepted the purchase.
  Future<void> _post(StorePurchase p) async {
    final api = ref.read(apiClientProvider);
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
  }

  /// "No internet" when the phone is offline, the generic failure otherwise.
  static PurchaseProgress _failureOf(Object e) =>
      e is ApiException && e.kind == ApiErrorKind.offline
      ? PurchaseProgress.offline
      : PurchaseProgress.error;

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
