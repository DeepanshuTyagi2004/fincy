import '../domain/money.dart';
import '../domain/time.dart';
import '../domain/transaction.dart';
import '../store/database.dart';

/// A payee that charges about the same amount every month.
final class RecurringPayment {
  const RecurringPayment({
    required this.payee,
    required this.amount,
    required this.lastSeen,
    required this.nextExpected,
    required this.months,
    this.upiId,
  });

  /// Counterparty name, or the UPI id when the message had no name.
  final String payee;
  final String? upiId;

  /// Median amount.
  final Paise amount;
  final DateTime lastSeen;
  final DateTime nextExpected;

  /// Distinct IST months in which it was seen.
  final int months;
}

const _minMonths = 3;
const _istShift = Duration(hours: 5, minutes: 30);

/// Debits to one payee in at least [_minMonths] distinct IST months, counting
/// only amounts within 10% of the median. Soonest next date first.
Future<List<RecurringPayment>> detectRecurring(FincyDatabase db) async {
  // Each row with the amount that counts: a clubbed net, not its own.
  final rows = [
    for (final (txn, cls) in await db.classifiedTransactions())
      if (effectiveClassOf(txn, cls) == LedgerClass.spend)
        (txn, effectiveAmountOf(txn, cls)),
  ];
  final groups = <String, List<(TxnRow, int)>>{};
  for (final row in rows) {
    final upi = row.$1.upiId?.toLowerCase();
    final key = upi ?? row.$1.counterparty?.toLowerCase();
    if (key != null) groups.putIfAbsent(key, () => []).add(row);
  }
  final found = <RecurringPayment>[];
  for (final group in groups.values) {
    final median = _median([for (final (_, paise) in group) paise]);
    final near = [
      for (final (txn, paise) in group)
        if ((paise - median).abs() * 10 <= median) txn,
    ]..sort((a, b) => a.occurredAt.compareTo(b.occurredAt));
    final months = {for (final r in near) _istMonthOf(r.occurredAt)};
    if (months.length < _minMonths) continue;
    final last = near.last;
    final lastUtc = last.occurredAt.toUtc();
    found.add(
      RecurringPayment(
        payee: last.counterparty ?? last.upiId!,
        upiId: last.upiId,
        amount: Paise(median),
        lastSeen: lastUtc,
        nextExpected: _plusOneMonth(lastUtc),
        months: months.length,
      ),
    );
  }
  found.sort((a, b) => a.nextExpected.compareTo(b.nextExpected));
  return found;
}

int _median(List<int> values) {
  final sorted = [...values]..sort();
  final mid = sorted.length ~/ 2;
  return sorted.length.isOdd
      ? sorted[mid]
      : (sorted[mid - 1] + sorted[mid]) ~/ 2;
}

int _istMonthOf(DateTime at) {
  final ist = at.toUtc().add(_istShift);
  return ist.year * 12 + ist.month;
}

/// Same IST day and time next month, clamped to the month's last day.
DateTime _plusOneMonth(DateTime utc) {
  final ist = utc.add(_istShift);
  final lastDay = DateTime.utc(ist.year, ist.month + 2, 0).day;
  return istToUtc(
    year: ist.year,
    month: ist.month + 1,
    day: ist.day < lastDay ? ist.day : lastDay,
    hour: ist.hour,
    minute: ist.minute,
    second: ist.second,
  );
}
