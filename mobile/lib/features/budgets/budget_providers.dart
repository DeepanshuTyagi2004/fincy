import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/format.dart';
import '../../app/providers.dart';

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
