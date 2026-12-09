import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';

/// The payments Fincy asks about, in the order to show them (engine order:
/// recent first, snoozed last). Empty during the first read, and it never
/// shows rows from a read that is still going (#115).
///
/// It rebuilds when the ledger settles, so the read at the end of a read
/// shows what changed meanwhile ([whileSettled] drops what the engine emits
/// during it). It does not watch [ledgerProvider] for this: with that watch a
/// snooze (a write the ledger does not see) stopped refreshing the list.
final categoryQuestionsProvider = StreamProvider<List<CategoryQuestion>>((ref) {
  if (ref.watch(firstReadProvider)) {
    return Stream.value(const <CategoryQuestion>[]);
  }
  ref.watch(settledProvider.select((settled) => settled.value));
  return whileSettled(ref, ref.watch(engineProvider).watchCategoryQuestions());
}, retry: (_, _) => null);
