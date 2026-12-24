import 'package:drift/drift.dart';

import '../domain/money.dart';
import '../domain/time.dart';
import '../domain/transaction.dart';
import '../rules/rules.dart';
import '../store/database.dart';

/// A monthly limit. [category] is null for the overall limit.
final class Budget {
  const Budget({required this.category, required this.monthlyLimit});

  final String? category;
  final Paise monthlyLimit;
}

/// Spend against one [Budget] in one IST month.
final class BudgetUsage {
  const BudgetUsage({
    required this.category,
    required this.limit,
    required this.spent,
  });

  final String? category;
  final Paise limit;
  final Paise spent;

  /// Negative once over the limit.
  Paise get remaining => Paise(limit.value - spent.value);
  bool get isOver => spent.value > limit.value;
}

/// A suggested overall monthly budget, from [months] complete months of the
/// user's own spend.
final class BudgetSuggestion {
  const BudgetSuggestion({required this.amount, required this.months});

  final Paise amount;
  final int months;
}

/// How many complete months before the current one a suggestion looks at.
const suggestionMonths = 3;

/// A month is complete only when the stored payments start by this day of it
/// (IST): a first month that starts later understates the spend.
const suggestionStartDays = 5;

/// The suggestion rounds up to [suggestionSmallStep] below
/// [suggestionLargeFrom] and to [suggestionLargeStep] from there on.
const suggestionSmallStep = Paise(50000);
const suggestionLargeStep = Paise(100000);
const suggestionLargeFrom = Paise(2000000);

/// The median of [monthSpends] (each above zero), rounded up to a friendly
/// step; null when there is none.
BudgetSuggestion? suggestBudget(List<Paise> monthSpends) {
  if (monthSpends.isEmpty) return null;
  final sorted = [for (final m in monthSpends) m.value]..sort();
  final middle = sorted.length ~/ 2;
  final median = sorted.length.isOdd
      ? sorted[middle]
      : (sorted[middle - 1] + sorted[middle] + 1) ~/ 2;
  final step = median < suggestionLargeFrom.value
      ? suggestionSmallStep.value
      : suggestionLargeStep.value;
  return BudgetSuggestion(
    amount: Paise((median + step - 1) ~/ step * step),
    months: sorted.length,
  );
}

Future<List<Budget>> listBudgets(FincyDatabase db) async {
  final rows = await db.select(db.budgets).get();
  rows.sort((a, b) => a.category.compareTo(b.category));
  return [
    for (final r in rows)
      Budget(
        category: r.category.isEmpty ? null : r.category,
        monthlyLimit: Paise(r.monthlyPaise),
      ),
  ];
}

/// Sets the limit, or removes it when [monthlyPaise] is 0.
Future<void> setBudget(
  FincyDatabase db, {
  String? category,
  required int monthlyPaise,
}) async {
  if (monthlyPaise < 0) {
    throw ArgumentError.value(monthlyPaise, 'monthlyPaise', 'negative');
  }
  final key = category?.trim().toLowerCase() ?? '';
  if (category != null && key.isEmpty) {
    throw ArgumentError.value(category, 'category', 'empty');
  }
  if (monthlyPaise == 0) {
    await (db.delete(db.budgets)..where((b) => b.category.equals(key))).go();
    return;
  }
  await db
      .into(db.budgets)
      .insertOnConflictUpdate(
        BudgetsCompanion.insert(category: key, monthlyPaise: monthlyPaise),
      );
}

/// What counts against budgets in [fromUtc] to [toUtc] (exclusive): each
/// payment of effective class spend, with the amount that counts and its main
/// category.
Future<List<({TxnRow txn, int amount, String category})>> spendBetween(
  FincyDatabase db,
  DateTime fromUtc,
  DateTime toUtc,
) async {
  final rows = await db.classifiedTransactions(
    where: (t) =>
        t.occurredAt.isBiggerOrEqualValue(fromUtc) &
        t.occurredAt.isSmallerThanValue(toUtc),
  );
  final resolver = await loadResolver(db);
  return [
    for (final (txn, cls) in rows)
      if (effectiveClassOf(txn, cls) == LedgerClass.spend)
        (
          txn: txn,
          amount: effectiveAmountOf(txn, cls),
          category: resolver.categoryOfRow(txn, cls),
        ),
  ];
}

Future<List<BudgetUsage>> budgetUsage(
  FincyDatabase db,
  int year,
  int month,
) async {
  if (month < 1 || month > 12) {
    throw ArgumentError.value(month, 'month', 'must be 1..12');
  }
  final budgets = await listBudgets(db);
  if (budgets.isEmpty) return const [];
  final range = istMonthRangeUtc(year, month);
  var total = 0;
  final byCategory = <String, int>{};
  for (final s in await spendBetween(db, range.fromUtc, range.toUtc)) {
    total += s.amount;
    byCategory.update(
      s.category,
      (n) => n + s.amount,
      ifAbsent: () => s.amount,
    );
  }
  return [
    for (final b in budgets)
      BudgetUsage(
        category: b.category,
        limit: b.monthlyLimit,
        spent: Paise(b.category == null ? total : byCategory[b.category] ?? 0),
      ),
  ];
}
