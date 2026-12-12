import 'package:fincy_engine/fincy_engine.dart' show FincyEngine, Paise;
import 'package:flutter/foundation.dart';

import 'splits_models.dart';
import 'splits_repository.dart';

/// Keeps the payment behind a split in step with it: when the user paid, the
/// payment counts only the user's share; when someone else paid, or the split
/// was deleted, the full payment counts again. Called after every create, edit
/// and delete of a split.
///
/// A split is saved before this runs, so it never throws: the engine refusing
/// (a credit, a share over the amount, an unknown payment) or failing is
/// logged by type only and the split stays as saved. [txnId] is the payment the
/// split started from; without it the payment already linked to the split, if
/// any, is looked up.
Future<void> linkShare(
  FincyEngine engine, {
  int? txnId,
  required Expense saved,
  required String meId,
}) async {
  try {
    final txn = txnId ?? await engine.txnForSplit(saved.id);
    if (txn == null) return;
    if (saved.payerUserId == meId && !saved.deleted) {
      var mine = 0;
      for (final s in saved.shares) {
        if (s.userId == meId) mine = s.paise;
      }
      await engine.setSplitShare(txn, splitId: saved.id, myShare: Paise(mine));
    } else {
      await engine.clearSplitShare(txn);
    }
  } on Object catch (e) {
    // Text of the error is never logged: it can carry amounts.
    if (kDebugMode) debugPrint('split link failed: ${e.runtimeType}');
  }
}

/// Deletes the split, then lets its payment count in full again.
Future<void> deleteSplitLinked(
  SplitsRepository repo,
  FincyEngine engine,
  String splitId,
) async {
  await repo.deleteSplit(splitId);
  try {
    final txn = await engine.txnForSplit(splitId);
    if (txn != null) await engine.clearSplitShare(txn);
  } on Object catch (e) {
    if (kDebugMode) debugPrint('split unlink failed: ${e.runtimeType}');
  }
}
