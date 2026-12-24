import 'dart:math' show min;

import 'package:fincy_engine/fincy_engine.dart'
    show FincyEngine, LedgerEntry, Paise;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart' show engineProvider, ledgerProvider;
import 'splits_models.dart';
import 'splits_repository.dart';

/// The payments on this phone that are linked to a settle-up, by settle-up id
/// (one of them: for "is anything linked"). Only the phone that linked a
/// payment has it (#187).
final settlementPaymentsProvider = Provider<Map<String, LedgerEntry>>((ref) {
  final ledger = ref.watch(ledgerProvider).value ?? const <LedgerEntry>[];
  return {
    for (final e in ledger)
      for (final MapEntry(:key, :value) in e.settlementLinks.entries)
        if (value.value > 0) key: e,
  };
});

/// Every payment behind one settle-up with the part of it used, oldest first;
/// read again whenever the ledger changes.
final settlementPartsProvider = FutureProvider.autoDispose
    .family<List<({LedgerEntry payment, Paise part})>, String>((ref, id) {
      ref.watch(ledgerProvider);
      return linkedPayments(ref.watch(engineProvider), id);
    }, retry: (_, _) => null);

/// The payments behind [settlementId]. A part of ₹0 (a payment's amount was
/// corrected down) is no part: it is not shown, and never sent back.
Future<List<({LedgerEntry payment, Paise part})>> linkedPayments(
  FincyEngine engine,
  String settlementId,
) async => [
  for (final p in await engine.paymentsForSettlement(settlementId))
    if (p.part.value > 0) p,
];

/// Links the payments in [parts] (payment id to the part used) to the saved
/// settle-up [settlementId]. A part is cut to what the payment still has, and
/// a payment with nothing left is left out. The settle-up is saved before this
/// runs, so it never throws: a failure is logged by type only (the text of the
/// error can carry amounts) and the settle-up stays as saved. False when
/// nothing could be linked.
Future<bool> linkSettlement(
  FincyEngine engine, {
  required String settlementId,
  required Map<int, Paise> parts,
}) => _logged('settlement link', () async {
  final usable = <int, Paise>{};
  for (final MapEntry(key: txnId, value: part) in parts.entries) {
    final left = await engine.settlementLeft(txnId, except: settlementId);
    final paise = min(part.value, left.value);
    if (paise > 0) usable[txnId] = Paise(paise);
  }
  if (usable.isEmpty) return false;
  await engine.setSettlementLinks(settlementId, usable);
  return true;
});

/// Frees the parts of the payments this phone linked to [settlementId]. Never
/// throws.
Future<void> unlinkSettlement(FincyEngine engine, String settlementId) =>
    _logged('settlement unlink', () async {
      await engine.clearSettlementLinks(settlementId);
      return true;
    });

/// Deletes [settlement] on the server, then unlinks its payments on this
/// phone. Throws only when the server refuses; the links are then kept.
Future<void> deleteSettlementLinked(
  SplitsRepository repo,
  FincyEngine engine,
  Settlement settlement,
) async {
  await repo.deleteSettlement(settlement.id);
  await unlinkSettlement(engine, settlement.linkId);
}

Future<bool> _logged(String what, Future<bool> Function() change) async {
  try {
    return await change();
  } on Object catch (e) {
    if (kDebugMode) debugPrint('$what failed: ${e.runtimeType}');
    return false;
  }
}
