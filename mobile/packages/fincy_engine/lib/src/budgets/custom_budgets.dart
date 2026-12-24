import 'dart:convert';
import 'dart:math';

import 'package:drift/drift.dart';

import '../categories/subcategories.dart' show splitPick;
import '../classify/classifier.dart' show payeeKeyOf;
import '../domain/money.dart';
import '../domain/time.dart';
import '../insights/period.dart' show payeeOf;
import '../store/database.dart';
import 'budgets.dart';

/// How often a custom budget starts again: a week from Monday, a calendar
/// month, or never (fixed dates).
enum BudgetPeriod { week, month, dates }

/// Longest run of fixed dates, about ten years.
const maxBudgetDays = 3660;

/// A budget over chosen categories and payees. Days are IST calendar days held
/// as `DateTime.utc(year, month, day)`.
final class CustomBudget {
  const CustomBudget({
    required this.id,
    required this.name,
    required this.amount,
    required this.period,
    required this.categories,
    required this.payees,
    required this.createdAt,
    this.firstDay,
    this.lastDay,
  });

  final int id;
  final String name;
  final Paise amount;
  final BudgetPeriod period;

  /// Set only for [BudgetPeriod.dates]; both days are inside the budget.
  final DateTime? firstDay;
  final DateTime? lastDay;

  /// Main category keys.
  final List<String> categories;

  /// Payee keys (`payeeKeyOf`).
  final List<String> payees;
  final DateTime createdAt;
}

/// Spend against one [CustomBudget] in the range that holds now.
final class CustomBudgetUsage {
  const CustomBudgetUsage({
    required this.budget,
    required this.firstDay,
    required this.lastDay,
    required this.spent,
    required this.daysLeft,
    required this.perDay,
  });

  final CustomBudget budget;

  /// The range counted: this week, this month or the fixed dates.
  final DateTime firstDay;
  final DateTime lastDay;
  final Paise spent;

  /// Days still to come, today included; 0 once finished, the whole range
  /// when it has not started.
  final int daysLeft;

  /// Spend on each day of the range, [firstDay] first.
  final List<Paise> perDay;

  /// Negative once over the limit.
  Paise get remaining => Paise(budget.amount.value - spent.value);
  bool get isOver => spent.value > budget.amount.value;
  bool get isFinished => daysLeft == 0;
}

DateTime _day(DateTime d) => DateTime.utc(d.year, d.month, d.day);

String _write(DateTime d) => _day(d).toIso8601String().substring(0, 10);

DateTime _read(String s) => _day(DateTime.parse(s));

List<String> _list(String json) => (jsonDecode(json) as List).cast<String>();

CustomBudget _of(CustomBudgetRow r) => CustomBudget(
  id: r.id,
  name: r.name,
  amount: Paise(r.amountPaise),
  period: BudgetPeriod.values.byName(r.period),
  firstDay: r.firstDay == null ? null : _read(r.firstDay!),
  lastDay: r.lastDay == null ? null : _read(r.lastDay!),
  categories: _list(r.categories),
  payees: _list(r.payees),
  createdAt: r.createdAt.toUtc(),
);

/// Oldest first.
Future<List<CustomBudget>> listCustomBudgets(FincyDatabase db) async {
  final rows =
      await (db.select(db.customBudgets)..orderBy([
            (b) => OrderingTerm.asc(b.createdAt),
            (b) => OrderingTerm.asc(b.id),
          ]))
          .get();
  return [for (final r in rows) _of(r)];
}

/// Adds a budget, or replaces the one with [id]; returns its id. Throws
/// [ArgumentError] for an empty name, an amount of 0 or less, no category and
/// no payee, missing or reversed dates, or an unknown [id].
Future<int> saveCustomBudget(
  FincyDatabase db, {
  int? id,
  required String name,
  required Paise amount,
  required BudgetPeriod period,
  DateTime? firstDay,
  DateTime? lastDay,
  Iterable<String> categories = const [],
  Iterable<String> payees = const [],
}) async {
  final title = name.trim();
  if (title.isEmpty) throw ArgumentError.value(name, 'name', 'empty');
  if (amount.value <= 0) {
    throw ArgumentError.value(amount.value, 'amount', 'must be positive');
  }
  final cats = {
    for (final c in categories) splitPick(c.trim().toLowerCase()).category,
  }..remove('');
  final keys = {for (final p in payees) ?payeeKeyOf(counterparty: p)};
  if (cats.isEmpty && keys.isEmpty) {
    throw ArgumentError('a category or a payee is needed');
  }
  final dated = period == BudgetPeriod.dates;
  if (dated &&
      (firstDay == null ||
          lastDay == null ||
          _day(lastDay).isBefore(_day(firstDay)) ||
          _day(lastDay).difference(_day(firstDay)).inDays >= maxBudgetDays)) {
    throw ArgumentError.value(lastDay, 'lastDay', 'bad dates');
  }
  final row = CustomBudgetsCompanion(
    name: Value(title),
    amountPaise: Value(amount.value),
    period: Value(period.name),
    firstDay: Value(dated ? _write(firstDay!) : null),
    lastDay: Value(dated ? _write(lastDay!) : null),
    categories: Value(jsonEncode([...cats])),
    payees: Value(jsonEncode([...keys])),
  );
  if (id == null) {
    return db
        .into(db.customBudgets)
        .insert(row.copyWith(createdAt: Value(DateTime.now().toUtc())));
  }
  final changed = await (db.update(
    db.customBudgets,
  )..where((b) => b.id.equals(id))).write(row);
  if (changed == 0) throw ArgumentError.value(id, 'id', 'no such budget');
  return id;
}

Future<void> deleteCustomBudget(FincyDatabase db, int id) =>
    (db.delete(db.customBudgets)..where((b) => b.id.equals(id))).go();

/// Makes every budget that names category [from] name [to], once.
Future<void> replaceCustomBudgetCategory(
  FincyDatabase db,
  String from,
  String to,
) async {
  for (final r in await db.select(db.customBudgets).get()) {
    final cats = _list(r.categories);
    if (!cats.contains(from)) continue;
    final moved = {for (final c in cats) c == from ? to : c};
    await (db.update(db.customBudgets)..where((b) => b.id.equals(r.id))).write(
      CustomBudgetsCompanion(categories: Value(jsonEncode([...moved]))),
    );
  }
}

({DateTime first, DateTime last}) _rangeOf(CustomBudget b, DateTime today) =>
    switch (b.period) {
      BudgetPeriod.week => (
        first: today.subtract(Duration(days: today.weekday - DateTime.monday)),
        last: today.add(Duration(days: DateTime.sunday - today.weekday)),
      ),
      BudgetPeriod.month => (
        first: DateTime.utc(today.year, today.month),
        // Day 0 of the next month is the last of this one.
        last: DateTime.utc(today.year, today.month + 1, 0),
      ),
      BudgetPeriod.dates => (first: b.firstDay!, last: b.lastDay!),
    };

DateTime _istStartUtc(DateTime day) => istToUtc(
  year: day.year,
  month: day.month,
  day: day.day,
  hour: 0,
  minute: 0,
  second: 0,
);

/// Every custom budget against the spend of its range at [now], counted as
/// category budgets count it. A payment matching several of a budget's
/// categories or payees counts once.
Future<List<CustomBudgetUsage>> customBudgetUsage(
  FincyDatabase db,
  DateTime now,
) async {
  final budgets = await listCustomBudgets(db);
  if (budgets.isEmpty) return const [];
  final scans = {
    for (final s in await db.select(db.scanIntents).get())
      if (s.matchedTxnId != null) s.matchedTxnId!: s,
  };
  final today = _day(istWallClock(now));
  final ranges = [for (final b in budgets) _rangeOf(b, today)];
  // One read of the ledger over every range, then each budget is worked out
  // in memory: a read per budget is too slow on a long ledger.
  final earliest = ranges
      .map((r) => r.first)
      .reduce((a, b) => a.isBefore(b) ? a : b);
  final latest = ranges
      .map((r) => r.last)
      .reduce((a, b) => a.isAfter(b) ? a : b);
  final spends = [
    for (final s in await spendBetween(
      db,
      _istStartUtc(earliest),
      _istStartUtc(latest.add(const Duration(days: 1))),
    ))
      _spendOf(s, scans[s.txn.id]),
  ];
  final usage = <CustomBudgetUsage>[];
  for (final (i, b) in budgets.indexed) {
    final (:first, :last) = ranges[i];
    final perDay = List<int>.filled(last.difference(first).inDays + 1, 0);
    final categories = b.categories.toSet();
    final payees = b.payees.toSet();
    for (final s in spends) {
      if (s.day.isBefore(first) || s.day.isAfter(last)) continue;
      if (!categories.contains(s.category) && !s.payees.any(payees.contains)) {
        continue;
      }
      perDay[s.day.difference(first).inDays] += s.amount;
    }
    final from = today.isAfter(first) ? today : first;
    usage.add(
      CustomBudgetUsage(
        budget: b,
        firstDay: first,
        lastDay: last,
        spent: Paise(perDay.fold(0, (a, n) => a + n)),
        daysLeft: max(0, last.difference(from).inDays + 1),
        perDay: [for (final n in perDay) Paise(n)],
      ),
    );
  }
  return usage;
}

/// One counted payment, with what a budget matches it by.
typedef _Spend = ({
  DateTime day,
  int amount,
  String category,
  List<String> payees,
});

_Spend _spendOf(({TxnRow txn, int amount, String category}) s, ScanRow? scan) {
  // The payee the ledger shows: the matched scan names it when the message
  // did not. Either its UPI id or its name may be the chosen key.
  final payee = payeeOf(s.txn, scan);
  return (
    day: _day(istWallClock(s.txn.occurredAt)),
    amount: s.amount,
    category: s.category,
    payees: [
      ?payeeKeyOf(upiId: payee.upiId),
      ?payeeKeyOf(counterparty: payee.counterparty),
    ],
  );
}
