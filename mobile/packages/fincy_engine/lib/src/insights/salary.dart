import '../domain/money.dart';
import '../domain/transaction.dart';
import '../store/database.dart';

/// One regular salary credit and what was spent in the four weeks after it.
final class SalaryCycle {
  const SalaryCycle({
    required this.payer,
    required this.creditedAt,
    required this.amount,
    required this.weekSpend,
  });

  /// Counterparty name, or the UPI id when the message had no name.
  final String payer;
  final DateTime creditedAt;
  final Paise amount;

  /// Spend in the four 7-day windows that start at [creditedAt].
  final List<Paise> weekSpend;
}

/// A spend row as the insight rules read it: effective class `spend`, not
/// excluded.
final class SpendRow {
  const SpendRow({
    required this.id,
    required this.paise,
    required this.at,
    required this.category,
    this.merchantId,
    this.key,
  });

  final int id;
  final int paise;
  final DateTime at;
  final String category;
  final String? merchantId;

  /// Lower-cased UPI id, else payee name; the key `recurring()` groups by.
  final String? key;
}

/// Salaries below this are more likely a refund or a transfer in.
const minSalaryMedian = Paise(1000000);

/// A salary arrives about monthly: one credit 25-35 days from the next.
const _minGapDays = 25;
const _maxGapDays = 35;

/// A salary is steady; a credit 20% off the payer's median is something else.
const _amountTolerancePercent = 20;

/// Four weeks after payday, the span the after-salary card compares.
const salaryWeeks = 4;

/// Days in one week window after a salary credit.
const weekDays = 7;

List<SpendRow> spendRowsOf(List<(TxnRow, ClassRow?)> rows, Set<int> excluded) =>
    [
      for (final (txn, cls) in rows)
        if (effectiveClassOf(txn, cls) == LedgerClass.spend &&
            !excluded.contains(txn.id))
          SpendRow(
            id: txn.id,
            paise: effectiveAmountOf(txn, cls),
            at: txn.occurredAt.toUtc(),
            category: cls?.category ?? 'other',
            merchantId: cls?.merchantId,
            key: txn.upiId?.toLowerCase() ?? txn.counterparty?.toLowerCase(),
          ),
    ];

/// Spend per 7-day window for [salaryWeeks] windows starting at [from].
List<Paise> weekSpendAfter(DateTime from, Iterable<SpendRow> spend) {
  final weeks = List<int>.filled(salaryWeeks, 0);
  for (final row in spend) {
    final week = row.at.difference(from).inDays ~/ weekDays;
    if (!row.at.isBefore(from) && week < salaryWeeks) weeks[week] += row.paise;
  }
  return [for (final w in weeks) Paise(w)];
}

/// Credits from a payer that pays about the same amount about monthly. Only
/// cycles whose four weeks are over by [nowUtc] are returned, oldest first,
/// so a week that has not happened yet is never drawn as zero spend.
List<SalaryCycle> findSalaryCycles(
  List<(TxnRow, ClassRow?)> rows,
  Set<int> excluded,
  DateTime nowUtc,
) {
  final spend = spendRowsOf(rows, excluded);
  final credits = <String, List<(TxnRow, int)>>{};
  for (final (txn, cls) in rows) {
    final payer = txn.counterparty ?? txn.upiId;
    if (payer == null || excluded.contains(txn.id)) continue;
    if (effectiveClassOf(txn, cls) != LedgerClass.income) continue;
    credits.putIfAbsent(payer.toLowerCase(), () => []).add((
      txn,
      effectiveAmountOf(txn, cls),
    ));
  }
  final cycles = <SalaryCycle>[];
  for (final group in credits.values) {
    final median = _median([for (final (_, paise) in group) paise]);
    if (median < minSalaryMedian.value) continue;
    final near = [
      for (final c in group)
        if ((c.$2 - median).abs() * 100 <= median * _amountTolerancePercent) c,
    ];
    for (final (credit, paise) in near) {
      if (!_hasMonthlyPartner(credit, [for (final (t, _) in near) t])) {
        continue;
      }
      final at = credit.occurredAt.toUtc();
      final end = at.add(const Duration(days: salaryWeeks * weekDays));
      if (end.isAfter(nowUtc)) continue;
      cycles.add(
        SalaryCycle(
          payer: credit.counterparty ?? credit.upiId!,
          creditedAt: at,
          amount: Paise(paise),
          weekSpend: weekSpendAfter(at, spend),
        ),
      );
    }
  }
  cycles.sort((a, b) => a.creditedAt.compareTo(b.creditedAt));
  return cycles;
}

bool _hasMonthlyPartner(TxnRow credit, List<TxnRow> near) => near.any((other) {
  final days = other.occurredAt.difference(credit.occurredAt).inDays.abs();
  return days >= _minGapDays && days <= _maxGapDays;
});

int _median(List<int> values) {
  final sorted = [...values]..sort();
  final mid = sorted.length ~/ 2;
  return sorted.length.isOdd
      ? sorted[mid]
      : (sorted[mid - 1] + sorted[mid]) ~/ 2;
}
