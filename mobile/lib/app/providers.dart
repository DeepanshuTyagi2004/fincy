import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'format.dart';
import 'key_store.dart';

/// Overridden at start with the opened engine.
final engineProvider = Provider<FincyEngine>(
  (ref) => throw UnimplementedError('engineProvider must be overridden'),
);

/// The current instant (UTC). Overridden in tests.
final nowProvider = Provider<DateTime>((ref) => DateTime.now().toUtc());

/// Every transaction, newest first.
///
/// No automatic retry: a failure shows the error state and its retry button
/// at once instead of staying in a loading state while Riverpod retries.
final ledgerProvider = StreamProvider<List<LedgerEntry>>(
  (ref) => ref.watch(engineProvider).watchLedger(),
  retry: (_, _) => null,
);

/// Whether the ledger is settled: no history run in progress and every
/// transaction classified. Until it is `true`, an on-device total counts some
/// rows at their raw class and is not the real figure, so every total waits
/// for it and shows the "Reading your messages" state meanwhile (#95).
final settledProvider = StreamProvider<bool>(
  (ref) => ref.watch(engineProvider).watchSettled(),
  retry: (_, _) => null,
);

/// The behaviour patterns Fincy noticed, with the user's answers (never the
/// dismissed ones). No automatic retry, like [ledgerProvider].
final patternsProvider = StreamProvider<List<PatternCandidate>>(
  (ref) => ref.watch(engineProvider).watchPatterns(),
  retry: (_, _) => null,
);

/// Where the first-run flag and the keys live. Overridden at start.
final keyStoreProvider = Provider<KeyStore>(
  (ref) => throw UnimplementedError('keyStoreProvider must be overridden'),
);

typedef YearMonth = ({int year, int month});

/// The IST calendar month of [nowUtc], the key for [monthSummaryProvider].
YearMonth istYearMonth(DateTime nowUtc) {
  final ist = istNow(nowUtc);
  return (year: ist.year, month: ist.month);
}

/// Month totals; recomputed whenever the ledger changes.
///
/// Widgets watch it directly. Do not wrap it in another provider (such as one
/// that watches its `.future`): a ledger change while the screen is paused
/// under a pushed route would then make Riverpod 3.3 schedule a refresh in
/// the middle of a build when the screen resumes (COMMON_FOOTSHOTS.md).
final monthSummaryProvider = FutureProvider.family<MonthSummary, YearMonth>((
  ref,
  month,
) {
  ref.watch(ledgerProvider);
  // Recomputed when the ledger settles, so a total read mid-import is replaced.
  ref.watch(settledProvider);
  return ref.watch(engineProvider).monthSummary(month.year, month.month);
});

/// Spend per day of the current Monday-to-Sunday IST week, what was spent on
/// the same days last week ([lastWeekSoFar], Monday to today), and the payees
/// of the biggest day, biggest first (at most [weekPeakPayees]). Loading and
/// error follow the ledger; the screen also waits for [settledProvider].
typedef WeekSpend = ({
  List<Paise> perDay,
  int todayIndex,
  Paise lastWeekSoFar,
  List<String> peakPayees,
});

/// How many payees the week card names for its biggest day.
const weekPeakPayees = 2;

final weekSpendProvider = Provider<AsyncValue<WeekSpend>>((ref) {
  final now = ref.watch(nowProvider);
  final week = istWeekRangeUtc(now);
  final last = istWeekRangeUtc(week.fromUtc.subtract(const Duration(days: 1)));
  final todayIndex = istNow(now).weekday - DateTime.monday;
  return ref.watch(ledgerProvider).whenData((entries) {
    final perDay = List<Paise>.filled(7, const Paise(0));
    final byDay = List.generate(7, (_) => <String, Paise>{});
    var lastWeekSoFar = const Paise(0);
    for (final e in entries) {
      if (e.ledgerClass != LedgerClass.spend) continue;
      final inLast =
          !e.occurredAt.isBefore(last.fromUtc) &&
          e.occurredAt.isBefore(last.toUtc);
      if (inLast &&
          istNow(e.occurredAt).weekday - DateTime.monday <= todayIndex) {
        lastWeekSoFar += e.amount;
      }
      if (e.occurredAt.isBefore(week.fromUtc) ||
          !e.occurredAt.isBefore(week.toUtc)) {
        continue;
      }
      final day = istNow(e.occurredAt).weekday - DateTime.monday;
      perDay[day] += e.amount;
      final name = e.merchantName ?? e.counterparty;
      if (name != null) {
        byDay[day][name] = (byDay[day][name] ?? const Paise(0)) + e.amount;
      }
    }
    var peak = 0;
    for (var i = 1; i < perDay.length; i++) {
      if (perDay[i].value > perDay[peak].value) peak = i;
    }
    final payees = byDay[peak].entries.toList()
      ..sort((a, b) => b.value.value.compareTo(a.value.value));
    return (
      perDay: perDay,
      todayIndex: todayIndex,
      lastWeekSoFar: lastWeekSoFar,
      peakPayees: [for (final p in payees.take(weekPeakPayees)) p.key],
    );
  });
});

/// The three newest spend entries, for the chooser. Transfers, card bills,
/// rows to review and excluded rows are not payments worth splitting, and
/// which rows are those is known only once the ledger is settled, so until
/// then (and while loading or on error) there is no list.
final recentDebitsProvider = Provider<AsyncValue<List<LedgerEntry>>>((ref) {
  if (ref.watch(settledProvider).value != true) return const AsyncLoading();
  return ref
      .watch(ledgerProvider)
      .whenData(
        (entries) => entries
            .where((e) => e.ledgerClass == LedgerClass.spend)
            .take(3)
            .toList(),
      );
});

/// Whether ambient motion (the hero sculpture's drift) runs. Overridden off
/// in tests, where an endless animation would stop `pumpAndSettle`.
final ambientMotionProvider = Provider<bool>((ref) => true);
