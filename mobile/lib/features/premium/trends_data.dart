import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/theme/premium_tokens.dart';
import '../sorting/sorting_providers.dart' show QuestionPeriod;

/// One month of spending and income, from the engine.
typedef MonthTotals = ({int year, int month, Paise spend, Paise income});

/// The last twelve IST months, oldest first, the current month last.
/// Recomputed when the settled ledger changes.
///
/// Reads the engine itself rather than watching `monthSummaryProvider(..)
/// .future`: a provider chained on that family trips Riverpod 3.3's
/// "markNeedsBuild during build" when its screen resumes (COMMON_FOOTSHOTS.md).
final trendsProvider = FutureProvider<List<MonthTotals>>((ref) async {
  final ist = istNow(ref.watch(nowProvider));
  ref.watch(ledgerProvider);
  final engine = ref.watch(engineProvider);
  await untilSettled(ref);
  final months = [
    for (var back = PremiumTokens.months - 1; back >= 0; back--)
      // DateTime normalises a month below 1 into the year before.
      DateTime.utc(ist.year, ist.month - back),
  ];
  final summaries = await Future.wait([
    for (final m in months) engine.monthSummary(m.year, m.month),
  ]);
  return [
    for (final (i, m) in months.indexed)
      (
        year: m.year,
        month: m.month,
        spend: summaries[i].spend,
        income: summaries[i].income,
      ),
  ];
});

/// Spend by category for each of [trendsProvider]'s months, in its order.
final trendsCategoriesProvider = FutureProvider<List<Map<String, Paise>>>((
  ref,
) async {
  final ist = istNow(ref.watch(nowProvider));
  ref.watch(ledgerProvider);
  final engine = ref.watch(engineProvider);
  await untilSettled(ref);
  final summaries = await Future.wait([
    for (var back = PremiumTokens.months - 1; back >= 0; back--)
      engine.periodSummary(
        istDayStartUtc(ist.year, ist.month - back, 1),
        istDayStartUtc(ist.year, ist.month - back + 1, 1),
      ),
  ]);
  return [for (final s in summaries) s.byCategory];
});

/// The twelve IST months [trendsProvider] covers: the first day of the
/// eleventh month back to the first day after the current one.
QuestionPeriod trendsRange(DateTime now) {
  final ist = istNow(now);
  return (
    fromUtc: istDayStartUtc(
      ist.year,
      ist.month - (PremiumTokens.months - 1),
      1,
    ),
    toUtc: istDayStartUtc(ist.year, ist.month + 1, 1),
  );
}

/// The engine's recurring payments, soonest next date first. Recomputed when
/// the settled ledger changes.
final recurringProvider = FutureProvider<List<RecurringPayment>>((ref) async {
  ref.watch(ledgerProvider);
  // A payee drops off 35 days after its last payment, ledger change or not.
  final now = ref.watch(nowProvider);
  final engine = ref.watch(engineProvider);
  await untilSettled(ref);
  return engine.recurring(nowUtc: now);
});

/// Dots lit of [dots] for [amount] against the larger flow [max] (prototype
/// `dmRow`): any amount lights at least one, none lights none.
int flowLitDots(int amount, int max, int dots) =>
    max <= 0 || amount <= 0 ? 0 : (amount * dots / max).ceil().clamp(1, dots);
