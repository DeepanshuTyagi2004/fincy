import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/format.dart';
import '../../app/import_controller.dart';
import '../../app/providers.dart';

/// The most a budget can be: 1,00,00,000 rupees, in paise.
const int maxBudgetPaise = 1000000000;

/// Budget usage for the current IST month. Re-read whenever the settled
/// ledger changes; invalidate it after `setBudget`, which does not touch the
/// ledger.
final budgetUsageProvider = FutureProvider<List<BudgetUsage>>((ref) async {
  ref.watch(ledgerProvider);
  final ist = istNow(ref.watch(nowProvider));
  final engine = ref.watch(engineProvider);
  await untilSettled(ref);
  return engine.budgetUsage(ist.year, ist.month);
});

/// The budgets the user built, against the spend of their days.
final customBudgetUsageProvider = FutureProvider<List<CustomBudgetUsage>>((
  ref,
) async {
  ref.watch(ledgerProvider);
  final now = ref.watch(nowProvider);
  final engine = ref.watch(engineProvider);
  await untilSettled(ref);
  return engine.customBudgetUsage(now);
});

/// The overall budget to offer from past months, or null: none can be worked
/// out, or history is still being read (or stopped part way), so the months
/// may be incomplete (#95).
final budgetSuggestionProvider = FutureProvider<BudgetSuggestion?>(
  (ref) => _suggest(ref, null),
);

/// The same for one category, from that category's past months only.
final categorySuggestionProvider =
    FutureProvider.family<BudgetSuggestion?, String>(_suggest);

Future<BudgetSuggestion?> _suggest(Ref ref, String? category) async {
  ref.watch(ledgerProvider);
  final now = ref.watch(nowProvider);
  final engine = ref.watch(engineProvider);
  final import = ref.watch(importControllerProvider);
  if (import is ImportRunning ||
      import is ImportRescanning ||
      import is ImportFailed) {
    return null;
  }
  await untilSettled(ref);
  // A backfill that read some pages and never finished (SMS access taken away
  // midway) left months part read. With no page read there is nothing missing.
  final history = await engine.importState();
  if (!history.backfillDone && history.lowestId != null) return null;
  final suggestion = await engine.suggestedBudget(now: now, category: category);
  return suggestion == null || suggestion.amount.value > maxBudgetPaise
      ? null
      : suggestion;
}

typedef SaveBudget =
    Future<void> Function({String? category, required int monthlyPaise});

/// Stores a budget in the engine (0 removes it). A provider so tests can make
/// the save fail.
final saveBudgetProvider = Provider<SaveBudget>(
  (ref) =>
      ({category, required monthlyPaise}) => ref
          .read(engineProvider)
          .setBudget(category: category, monthlyPaise: monthlyPaise),
);

/// Adds or replaces a custom budget; returns its id.
typedef SaveCustomBudget =
    Future<int> Function({
      int? id,
      required String name,
      required int paise,
      required BudgetPeriod period,
      DateTime? firstDay,
      DateTime? lastDay,
      required Set<String> categories,
      required Set<String> payees,
    });

/// A provider so tests can make the save fail.
final saveCustomBudgetProvider = Provider<SaveCustomBudget>(
  (ref) =>
      ({
        id,
        required name,
        required paise,
        required period,
        firstDay,
        lastDay,
        required categories,
        required payees,
      }) => ref
          .read(engineProvider)
          .saveCustomBudget(
            id: id,
            name: name,
            amount: Paise(paise),
            period: period,
            firstDay: firstDay,
            lastDay: lastDay,
            categories: categories,
            payees: payees,
          ),
);
