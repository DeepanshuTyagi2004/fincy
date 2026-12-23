import 'package:fincy_engine/fincy_engine.dart' show FincyEngine, Paise;
import 'package:flutter/foundation.dart';

import 'splits_models.dart';
import 'splits_repository.dart';

/// The newest answer applied so far, per engine and split.
final _applied = Expando<Map<String, DateTime>>();

/// False when [saved] is older than what [engine] already holds for it.
bool _isLatest(FincyEngine engine, Expense saved) {
  final at = saved.updatedAt;
  if (at == null || saved.deleted) return true;
  final seen = _applied[engine] ??= {};
  if (seen[saved.id]?.isAfter(at) ?? false) return false;
  seen[saved.id] = at;
  return true;
}

/// Keeps the payment behind a split in step with it: when the user paid, the
/// payment counts only the user's share, plus whatever part of the payment was
/// not split, and never more than the payment (one split can be paid partly
/// some other way); when someone else paid, or the split was deleted, the full
/// payment counts again. Called after every create, edit
/// and delete of a split.
///
/// Reads of one split can finish out of order (a sheet, a push, a resume), so
/// an answer older than one already applied is dropped. A delete is final.
///
/// A split is saved before this runs, so it never throws: the engine refusing
/// (a credit, a settled or unknown payment) or failing is
/// logged by type only and the split stays as saved. [txnId] is the payment the
/// split started from; without it the payment already linked to the split, if
/// any, is looked up.
Future<void> linkShare(
  FincyEngine engine, {
  int? txnId,
  required Expense saved,
  required String meId,
}) async {
  await _logged('split link', () async {
    final txn = txnId ?? await engine.txnForSplit(saved.id);
    if (txn == null || !_isLatest(engine, saved)) return;
    if (saved.payerUserId == meId && !saved.deleted) {
      var mine = 0;
      for (final s in saved.shares) {
        if (s.userId == meId) mine = s.paise;
      }
      await engine.setSplitShare(
        txn,
        splitId: saved.id,
        myShare: Paise(mine),
        splitAmount: Paise(saved.paise),
      );
    } else {
      await engine.clearSplitShare(txn);
    }
  });
}

/// Runs a payment change that must never throw: a failure is logged by type
/// only (the text of the error can carry amounts).
Future<void> _logged(String what, Future<void> Function() change) async {
  try {
    await change();
  } on Object catch (e) {
    if (kDebugMode) debugPrint('$what failed: ${e.runtimeType}');
  }
}

/// Deletes the split, then lets its payment count in full again.
Future<void> deleteSplitLinked(
  SplitsRepository repo,
  FincyEngine engine,
  String splitId,
) async {
  await repo.deleteSplit(splitId);
  await _logged('split unlink', () async {
    final txn = await engine.txnForSplit(splitId);
    if (txn != null) await engine.clearSplitShare(txn);
  });
}
