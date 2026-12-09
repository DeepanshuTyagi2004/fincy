import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';

/// The payments Fincy asks about, in the order to show them (engine order:
/// recent first, snoozed last). Empty during the first read, and it never
/// shows rows from a read that is still going (#115).
///
/// It watches [ledgerProvider] like its siblings, so the read at the end of a
/// read shows what changed meanwhile ([whileSettled] drops what the engine
/// emits during it). A snooze or a custom category refreshes it through the
/// engine stream itself.
final categoryQuestionsProvider = StreamProvider<List<CategoryQuestion>>((ref) {
  if (ref.watch(firstReadProvider)) {
    return Stream.value(const <CategoryQuestion>[]);
  }
  ref.watch(ledgerProvider);
  return whileSettled(ref, ref.watch(engineProvider).watchCategoryQuestions());
}, retry: (_, _) => null);
