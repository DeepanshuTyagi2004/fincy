import 'package:fincy_engine/fincy_engine.dart'
    show FincyEngine, LedgerEntry, Paise;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart' show ledgerProvider;
import 'splits_models.dart';
import 'splits_repository.dart';

/// The payments on this phone that are linked to a settle-up, by settle-up id.
/// Only the phone that linked a payment has it (#187).
final settlementPaymentsProvider = Provider<Map<String, LedgerEntry>>((ref) {
  final ledger = ref.watch(ledgerProvider).value ?? const <LedgerEntry>[];
  return {
    for (final e in ledger)
      if (e.settlementId != null) e.settlementId!: e,
  };
});

/// Links the payment [txnId] to the saved settle-up [settlementId]: [settled]
/// of it is the settle-up. The settle-up is saved before this runs, so it never
/// throws: a failure is logged by type only (the text of the error can carry
/// amounts) and the settle-up stays as saved.
Future<void> linkSettlement(
  FincyEngine engine, {
  required int txnId,
  required String settlementId,
  required int settledPaise,
}) => _logged('settlement link', () async {
  await engine.setSettlementLink(
    txnId,
    settlementId: settlementId,
    settled: Paise(settledPaise),
  );
});

/// Lets the payment behind [settlementId], if this phone has one, count in
/// full again. Never throws.
Future<void> unlinkSettlement(FincyEngine engine, String settlementId) =>
    _logged('settlement unlink', () async {
      final txn = await engine.txnForSettlement(settlementId);
      if (txn != null) await engine.clearSettlementLink(txn);
    });

/// Deletes [settlement] on the server, then unlinks its payment on this
/// phone. Throws only when the server refuses; the link is then kept.
Future<void> deleteSettlementLinked(
  SplitsRepository repo,
  FincyEngine engine,
  Settlement settlement,
) async {
  await repo.deleteSettlement(settlement.id);
  await unlinkSettlement(engine, settlement.linkId);
}

Future<void> _logged(String what, Future<void> Function() change) async {
  try {
    await change();
  } on Object catch (e) {
    if (kDebugMode) debugPrint('$what failed: ${e.runtimeType}');
  }
}
