import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/format.dart';
import '../../app/providers.dart';

/// Spend per IST day of a month, by day number (1 to 31); days with no spend
/// are absent. Recomputed when the ledger changes or settles, so a figure read
/// mid-import is replaced. Like [monthSummaryProvider], widgets watch it
/// directly and the screen waits for [settledProvider] (#95).
final monthSpendProvider = FutureProvider.family<Map<int, Paise>, YearMonth>((
  ref,
  month,
) async {
  ref.watch(ledgerProvider);
  ref.watch(settledProvider);
  final days = await ref
      .watch(engineProvider)
      .dailySpend(
        istDayStartUtc(month.year, month.month, 1),
        istDayStartUtc(month.year, month.month + 1, 1),
      );
  return {for (final e in days.entries) istNow(e.key).day: e.value};
});
