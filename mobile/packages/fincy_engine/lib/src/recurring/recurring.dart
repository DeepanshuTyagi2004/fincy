import '../classify/merchants.dart' show MerchantDirectory;
import '../domain/money.dart';
import '../domain/time.dart';
import '../domain/transaction.dart';
import '../insights/period.dart' show payeeOf, spendGroupKey;
import '../insights/tips.dart' show subscriptionActiveDays;
import '../store/database.dart';

/// A payee that charges about the same amount every month.
final class RecurringPayment {
  const RecurringPayment({
    required this.payee,
    required this.amount,
    required this.lastSeen,
    required this.nextExpected,
    required this.months,
    required this.key,
    required this.name,
    this.upiId,
    this.merchantId,
    this.merchantName,
    this.merchantColor,
  });

  /// Counterparty name, or the UPI id when the message had no name.
  final String payee;
  final String? upiId;

  /// The merchant directory id of the payee, when it is a known merchant,
  /// with its name and brand colour (ARGB).
  final String? merchantId;
  final String? merchantName;
  final int? merchantColor;

  /// The payee as the ledger names it (the matched scan's name when the
  /// message had none): what a list filter on [key] is given.
  final String name;

  /// The [spendGroupKey] of its payments: what a ledger filter opens.
  final String key;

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
/// only amounts within 10% of the median, and only when the latest was paid
/// within [subscriptionActiveDays] of [nowUtc] (default now). Soonest next
/// date first.
Future<List<RecurringPayment>> detectRecurring(
  FincyDatabase db,
  MerchantDirectory directory, {
  DateTime? nowUtc,
}) async {
  final now = nowUtc ?? DateTime.now().toUtc();
  final scans = {
    for (final s in await db.select(db.scanIntents).get())
      if (s.matchedTxnId != null) s.matchedTxnId!: s,
  };
  // Each row with the amount that counts: a clubbed net, not its own.
  final groups = <String, List<(TxnRow, int)>>{};
  final merchants = <String, String?>{};
  final names = <String, String>{};
  for (final (txn, cls) in await db.classifiedTransactions()) {
    if (effectiveClassOf(txn, cls) != LedgerClass.spend) continue;
    // Savings tips look a payment up by its own name or UPI id.
    if (txn.upiId == null && txn.counterparty == null) continue;
    final (:counterparty, :upiId) = payeeOf(txn, scans[txn.id]);
    final key = spendGroupKey(
      merchantId: cls?.merchantId,
      counterparty: counterparty,
      upiId: upiId,
    );
    merchants[key] = cls?.merchantId;
    names[key] = counterparty ?? upiId!;
    groups.putIfAbsent(key, () => []).add((txn, effectiveAmountOf(txn, cls)));
  }
  final found = <RecurringPayment>[];
  for (final MapEntry(:key, value: group) in groups.entries) {
    final median = _median([for (final (_, paise) in group) paise]);
    final near = [
      for (final (txn, paise) in group)
        if ((paise - median).abs() * 10 <= median) txn,
    ]..sort((a, b) => a.occurredAt.compareTo(b.occurredAt));
    final months = {for (final r in near) _istMonthOf(r.occurredAt)};
    if (months.length < _minMonths) continue;
    final last = near.last;
    final lastUtc = last.occurredAt.toUtc();
    if (now.difference(lastUtc).inDays > subscriptionActiveDays) continue;
    final merchant = merchants[key] == null
        ? null
        : directory.byId(merchants[key]!);
    found.add(
      RecurringPayment(
        payee: last.counterparty ?? last.upiId!,
        upiId: last.upiId,
        merchantId: merchants[key],
        merchantName: merchant?.name,
        merchantColor: merchant?.color,
        key: key,
        name: names[key]!,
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
