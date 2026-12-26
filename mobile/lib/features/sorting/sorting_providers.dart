import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/clock.dart';
import '../../app/format.dart';
import '../../app/providers.dart';

/// The payments Fincy asks about (this IST month and the one before it, #221),
/// in the order to show them (engine order: recent first, snoozed last).
/// Empty during the first read, and it never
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
  final clock = ref.watch(clockSourceProvider);
  final now = clock();
  _refreshAtIstMidnight(ref, now);
  return whileSettled(
    ref,
    ref
        .watch(engineProvider)
        .watchCategoryQuestions(now: clock, period: justPaidPeriod(now)),
  );
}, retry: (_, _) => null);

/// Re-reads [ref]'s provider at the next IST midnight: the questions leave out
/// today's payments and the window ends at the IST month change, so both move
/// then. The timer is cancelled when the provider goes.
///
/// This timer is the source of truth for the question lists. The other
/// midnight timer is `todayRolloverProvider` (today_providers.dart), for the
/// Today list; it also invalidates [categoryQuestionsProvider], and both fire
/// at the same instant.
void _refreshAtIstMidnight(Ref ref, DateTime now) {
  final timer = Timer(
    nextIstMidnightUtc(now).difference(now),
    ref.invalidateSelf,
  );
  ref.onDispose(timer.cancel);
}

/// Fincy's guess for the unsorted spending payment [id], or null: the same
/// guess Home asks with, also for one Home does not ask about (today's, or
/// older than its window).
final spendGuessProvider = FutureProvider.autoDispose.family<String?, int>((
  ref,
  id,
) async {
  ref.watch(ledgerProvider);
  final payment = await ref
      .watch(engineProvider)
      .paymentById(id, now: ref.watch(clockSourceProvider));
  return payment?.question.guess;
}, retry: (_, _) => null);

/// A span of time, `fromUtc` inclusive and `toUtc` exclusive (the same shape
/// as the insights `PeriodRange`).
typedef QuestionPeriod = ({DateTime fromUtc, DateTime toUtc});

/// The Just paid window: the start of last IST month up to the start of the
/// next IST month (this month and the one before it, #221).
QuestionPeriod justPaidPeriod(DateTime nowUtc) => (
  fromUtc: istMonthStartUtc(nowUtc, monthsBack: 1),
  toUtc: istMonthStartUtc(nowUtc, monthsBack: -1),
);

/// Two spans asked about together, such as the two past months Compare sets
/// side by side (#262). They need not touch.
typedef QuestionPair = ({QuestionPeriod period, QuestionPeriod also});

Stream<List<CategoryQuestion>> _questionsIn(
  Ref ref,
  QuestionPeriod period, [
  QuestionPeriod? also,
]) {
  if (ref.watch(firstReadProvider)) {
    return Stream.value(const <CategoryQuestion>[]);
  }
  ref.listen(settledProvider, (prev, next) {
    if (prev?.value != true && next.value == true) ref.invalidateSelf();
  });
  final clock = ref.watch(clockSourceProvider);
  _refreshAtIstMidnight(ref, clock());
  return whileSettled(
    ref,
    ref
        .watch(engineProvider)
        .watchCategoryQuestions(now: clock, period: period, also: also),
  );
}

/// The questions about the payments inside [period] only, for the month
/// warning and the Full view it opens (#156, #157). Same settled rules as
/// [categoryQuestionsProvider].
final periodQuestionsProvider = StreamProvider.autoDispose
    .family<List<CategoryQuestion>, QuestionPeriod>(
      (ref, period) => _questionsIn(ref, period),
      retry: (_, _) => null,
    );

/// [periodQuestionsProvider] for both spans of a pair: one question per payee
/// over the two.
final pairQuestionsProvider = StreamProvider.autoDispose
    .family<List<CategoryQuestion>, QuestionPair>(
      (ref, pair) => _questionsIn(ref, pair.period, pair.also),
      retry: (_, _) => null,
    );

int _paymentsOf(List<CategoryQuestion> questions) =>
    questions.fold(0, (sum, q) => sum + q.count);

/// How many uncategorised payments [period]'s Full view asks about (#158). It
/// counts payments, not cards (one payee with 3 payments is 1 card).
final uncategorisedCountProvider = Provider.autoDispose
    .family<AsyncValue<int>, QuestionPeriod>(
      (ref, period) =>
          ref.watch(periodQuestionsProvider(period)).whenData(_paymentsOf),
    );

/// [uncategorisedCountProvider] for both spans of a pair.
final pairCountProvider = Provider.autoDispose
    .family<AsyncValue<int>, QuestionPair>(
      (ref, pair) =>
          ref.watch(pairQuestionsProvider(pair)).whenData(_paymentsOf),
    );
