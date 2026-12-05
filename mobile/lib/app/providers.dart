import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'format.dart';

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

/// Whether Android has granted READ_SMS.
// ponytail: Task 12 replaces this with the real permission status; until
// then an empty ledger on Android shows the "Allow SMS access" state.
final smsPermissionGrantedProvider = Provider<bool>((ref) => false);

typedef YearMonth = ({int year, int month});

/// Month totals; recomputed whenever the ledger changes.
final monthSummaryProvider = FutureProvider.family<MonthSummary, YearMonth>((
  ref,
  month,
) {
  ref.watch(ledgerProvider);
  return ref.watch(engineProvider).monthSummary(month.year, month.month);
});

/// [monthSummaryProvider] for the current IST month.
final currentMonthSummaryProvider = FutureProvider<MonthSummary>((ref) {
  final ist = istNow(ref.watch(nowProvider));
  return ref.watch(
    monthSummaryProvider((year: ist.year, month: ist.month)).future,
  );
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

/// The three newest debits, for the chooser.
final recentDebitsProvider = Provider<List<LedgerEntry>>((ref) {
  final entries = ref.watch(ledgerProvider).value ?? const <LedgerEntry>[];
  return entries.where((e) => e.direction == Direction.debit).take(3).toList();
});

/// Whether ambient motion (the hero sculpture's drift) runs. Overridden off
/// in tests, where an endless animation would stop `pumpAndSettle`.
final ambientMotionProvider = Provider<bool>((ref) => true);
