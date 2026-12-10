import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';

/// The payments Fincy asks about, in the order to show them (engine order:
/// recent first, snoozed last). Empty during the first read, and it never
/// shows rows from a read that is still going (#115).
///
/// It does not watch [ledgerProvider]: that would build the list a second
/// time for every write (the engine stream emits, then the ledger steps and
/// the rebuild reads again). Instead it rebuilds once when the ledger turns
/// settled, so a read that ends shows what changed meanwhile ([whileSettled]
/// drops what the engine emits during it). A snooze or a custom category
/// refreshes it through the engine stream itself.
final categoryQuestionsProvider = StreamProvider<List<CategoryQuestion>>((ref) {
  if (ref.watch(firstReadProvider)) {
    return Stream.value(const <CategoryQuestion>[]);
  }
  ref.listen(settledProvider, (prev, next) {
    if (prev?.value != true && next.value == true) ref.invalidateSelf();
  });
  return whileSettled(ref, ref.watch(engineProvider).watchCategoryQuestions());
}, retry: (_, _) => null);

/// A span of time, `fromUtc` inclusive and `toUtc` exclusive (the same shape
/// as the insights `PeriodRange`).
typedef QuestionPeriod = ({DateTime fromUtc, DateTime toUtc});

/// The questions about the payments inside [period] only, for the month
/// warning and the Full view it opens (#156, #157). Same settled rules as
/// [categoryQuestionsProvider].
final periodQuestionsProvider = StreamProvider.autoDispose
    .family<List<CategoryQuestion>, QuestionPeriod>((ref, period) {
      if (ref.watch(firstReadProvider)) {
        return Stream.value(const <CategoryQuestion>[]);
      }
      ref.listen(settledProvider, (prev, next) {
        if (prev?.value != true && next.value == true) ref.invalidateSelf();
      });
      return whileSettled(
        ref,
        ref.watch(engineProvider).watchCategoryQuestions(period: period),
      );
    }, retry: (_, _) => null);

/// How many uncategorised payments [period] holds: the payments behind the
/// cards its Full view shows, so the warning and the deck always agree.
final uncategorisedCountProvider = Provider.autoDispose
    .family<AsyncValue<int>, QuestionPeriod>(
      (ref, period) => ref
          .watch(periodQuestionsProvider(period))
          .whenData((qs) => qs.fold(0, (n, q) => n + q.count)),
    );
