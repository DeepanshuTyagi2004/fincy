import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/format.dart';
import '../../app/providers.dart';

/// Spend per IST day of a month, by day number (1 to 31); days with no spend
/// are absent. Recomputed when the settled ledger changes (#115). Like
/// [monthSummaryProvider], widgets watch it directly, and the screen shows
/// the reading state during the first read (#95).
final monthSpendProvider = FutureProvider.family<Map<int, Paise>, YearMonth>((
  ref,
  month,
) async {
  ref.watch(ledgerProvider);
  final engine = ref.watch(engineProvider);
  await untilSettled(ref);
  final days = await engine.dailySpend(
    istDayStartUtc(month.year, month.month, 1),
    istDayStartUtc(month.year, month.month + 1, 1),
  );
  return {for (final e in days.entries) istNow(e.key).day: e.value};
});
