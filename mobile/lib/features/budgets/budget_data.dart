import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../app/categories.dart';
import '../../app/format.dart';
import '../../app/providers.dart';
import '../../l10n/gen/app_localizations.dart';
import '../transactions/transaction_filter.dart';
import 'budget_providers.dart';

/// The IST calendar day of [utc] as a UTC midnight, the shape a custom
/// budget's days have.
DateTime budgetDay(DateTime utc) {
  final ist = istNow(utc);
  return DateTime.utc(ist.year, ist.month, ist.day);
}

/// Which budget a screen is about: a custom one by [custom] id, else the
/// monthly one of [category] (null for the overall one).
typedef BudgetRef = ({String? category, int? custom});

/// One budget, custom or monthly, as the screens show it.
class BudgetView {
  const BudgetView({
    required this.category,
    required this.custom,
    required this.limit,
    required this.spent,
    required this.firstDay,
    required this.lastDay,
    required this.today,
  });

  factory BudgetView.monthly(BudgetUsage u, DateTime today) => BudgetView(
    category: u.category,
    custom: null,
    limit: u.limit,
    spent: u.spent,
    firstDay: DateTime.utc(today.year, today.month),
    lastDay: DateTime.utc(today.year, today.month + 1, 0),
    today: today,
  );

  factory BudgetView.custom(CustomBudgetUsage u, DateTime today) => BudgetView(
    category: null,
    custom: u.budget,
    limit: u.budget.amount,
    spent: u.spent,
    firstDay: u.firstDay,
    lastDay: u.lastDay,
    today: today,
  );

  final String? category;
  final CustomBudget? custom;
  final Paise limit;
  final Paise spent;

  /// The days counted, both inside.
  final DateTime firstDay;
  final DateTime lastDay;
  final DateTime today;

  BudgetRef get ref => (category: category, custom: custom?.id);
  Paise get remaining => Paise(limit.value - spent.value);
  bool get isOver => spent.value > limit.value;
  bool get isFinished => today.isAfter(lastDay);
  bool get notStarted => today.isBefore(firstDay);

  /// Days still to come, today included; the whole range before it starts.
  int get daysLeft => isFinished
      ? 0
      : lastDay.difference(notStarted ? firstDay : today).inDays + 1;

  /// What may be spent each day left, or null when it is under a rupee.
  Paise? get perDay => daysLeft > 0 && remaining.value ~/ daysLeft >= 100
      ? Paise(remaining.value ~/ daysLeft)
      : null;

  /// Share of the limit used, 0 to 1.
  double get fraction => isOver ? 1 : spent.value / limit.value;

  String name(AppLocalizations l10n) =>
      custom?.name ??
      (category == null
          ? l10n.budgetsOverallTitle
          : categoryLabel(l10n, category!));

  /// "December", "This week", "3 Dec to 9 Dec", or "Finished".
  String period(AppLocalizations l10n) {
    final own = custom;
    if (own == null || own.period == BudgetPeriod.month) {
      return DateFormat.MMMM().format(firstDay);
    }
    if (own.period == BudgetPeriod.week) return l10n.budgetsWeek;
    if (notStarted) return l10n.budgetStarts(shortDay(firstDay));
    final span = l10n.budgetDatesSpan(shortDay(firstDay), shortDay(lastDay));
    return isFinished ? '${l10n.budgetsFinished} · $span' : span;
  }

  /// The payments this budget counts, as the engine counts them: the same
  /// list the transactions screen would show for it.
  List<LedgerEntry> payments(List<LedgerEntry> entries, DateTime nowUtc) {
    final own = custom;
    if (own == null) {
      return filterEntries(
        entries,
        TransactionFilter(
          category: category,
          direction: Direction.debit,
          from: firstDay,
          to: lastDay,
        ),
        nowUtc,
      );
    }
    return customPayments(
      entries,
      categories: own.categories.toSet(),
      payees: own.payees.toSet(),
      first: firstDay,
      last: lastDay,
    );
  }
}

/// Spend between [first] and [last] in any of [categories] or to any of
/// [payees] (payee keys). A payment matching several is listed once.
List<LedgerEntry> customPayments(
  List<LedgerEntry> entries, {
  required Set<String> categories,
  required Set<String> payees,
  required DateTime first,
  required DateTime last,
}) => [
  for (final e in entries)
    if (e.ledgerClass == LedgerClass.spend &&
        !budgetDay(e.occurredAt).isBefore(first) &&
        !budgetDay(e.occurredAt).isAfter(last) &&
        (categories.contains(e.category) ||
            payees.contains(payeeKeyOf(upiId: e.upiId)) ||
            payees.contains(payeeKeyOf(counterparty: e.counterparty))))
      e,
];

String shortDay(DateTime day) => DateFormat('d MMM').format(day);

/// Every budget on the phone, the monthly ones first. Null while the first
/// read is going; an error when either read failed.
final budgetViewsProvider = Provider<AsyncValue<List<BudgetView>>>((ref) {
  final monthly = ref.watch(budgetUsageProvider);
  final custom = ref.watch(customBudgetUsageProvider);
  if (monthly.hasError && !monthly.isLoading) {
    return AsyncError(monthly.error!, monthly.stackTrace!);
  }
  if (custom.hasError && !custom.isLoading) {
    return AsyncError(custom.error!, custom.stackTrace!);
  }
  final a = monthly.value;
  final b = custom.value;
  if (a == null || b == null) return const AsyncLoading();
  final today = budgetDay(ref.watch(nowProvider));
  return AsyncData([
    for (final u in a) BudgetView.monthly(u, today),
    for (final u in b) BudgetView.custom(u, today),
  ]);
});
