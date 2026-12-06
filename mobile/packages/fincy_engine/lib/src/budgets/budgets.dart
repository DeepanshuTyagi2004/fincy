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
  final rows =
      await (db.select(db.transactions)..where(
            (t) =>
                t.occurredAt.isBiggerOrEqualValue(range.fromUtc) &
                t.occurredAt.isSmallerThanValue(range.toUtc) &
                t.direction.equals(Direction.debit.name),
          ))
          .get();
  final resolver = await loadResolver(db);
  var total = 0;
  final byCategory = <String, int>{};
  for (final row in rows) {
    total += row.amountPaise;
    final category = resolver.categoryOf(
      upiId: row.upiId,
      counterparty: row.counterparty,
    );
    byCategory.update(
      category,
      (n) => n + row.amountPaise,
      ifAbsent: () => row.amountPaise,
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
