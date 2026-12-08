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
  return ref.watch(engineProvider).monthSummary(month.year, month.month);
});

/// Spend per day of the current Monday-to-Sunday IST week.
typedef WeekSpend = ({List<Paise> perDay, int todayIndex});

final weekSpendProvider = Provider<WeekSpend>((ref) {
  final now = ref.watch(nowProvider);
  final week = istWeekRangeUtc(now);
  final perDay = List<Paise>.filled(7, const Paise(0));
  final entries = ref.watch(ledgerProvider).value ?? const <LedgerEntry>[];
  for (final e in entries) {
    if (e.ledgerClass != LedgerClass.spend) continue;
    if (e.occurredAt.isBefore(week.fromUtc) ||
        !e.occurredAt.isBefore(week.toUtc)) {
      continue;
    }
    final day = istNow(e.occurredAt).weekday - DateTime.monday;
    perDay[day] += e.amount;
  }
  return (perDay: perDay, todayIndex: istNow(now).weekday - DateTime.monday);
});

/// The three newest spend entries, for the chooser. Transfers, card bills,
/// rows to review and excluded rows are not payments worth splitting.
final recentDebitsProvider = Provider<List<LedgerEntry>>((ref) {
  final entries = ref.watch(ledgerProvider).value ?? const <LedgerEntry>[];
  return entries
      .where((e) => e.ledgerClass == LedgerClass.spend)
      .take(3)
      .toList();
});

/// Whether ambient motion (the hero sculpture's drift) runs. Overridden off
/// in tests, where an endless animation would stop `pumpAndSettle`.
final ambientMotionProvider = Provider<bool>((ref) => true);
