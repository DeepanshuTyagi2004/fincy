import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/theme/insights_tokens.dart';
import 'compare_periods.dart';

/// The filters of the Compare screen; a null field matches everything.
typedef CompareFilters = ({
  String? category,
  PayeeKind? payee,
  String? bank,
  PaymentMethod? method,
  DayKind? day,
  DayPart? part,
});

const noCompareFilters = (
  category: null,
  payee: null,
  bank: null,
  method: null,
  day: null,
  part: null,
);

/// What the Compare screen asks for. [custom] is set for
/// [ComparePeriod.custom] only.
typedef CompareQuery = ({
  ComparePeriod period,
  PeriodRange? custom,
  CompareFilters filters,
});

/// Both sides of a comparison with the ranges they cover.
final class CompareResult {
  const CompareResult({
    required this.comparison,
    required this.a,
    required this.b,
  });

  /// [Comparison.b] is the average when [b] holds several ranges.
  final Comparison comparison;
  final PeriodRange a;

  /// The ranges behind [Comparison.b].
  final List<PeriodRange> b;
}

InsightFilters _engineFilters(CompareFilters f) => InsightFilters(
  categories: f.category == null ? null : {f.category!},
  payeeKind: f.payee,
  bank: f.bank,
  method: f.method,
  dayKind: f.day,
  dayPart: f.part,
);

/// The comparison for [CompareQuery]; recomputed whenever the ledger changes
/// or the read finishes. Widgets watch it directly (see [monthSummaryProvider]
/// for why it is not wrapped).
final compareProvider = FutureProvider.family<CompareResult, CompareQuery>((
  ref,
  query,
) async {
  ref
    ..watch(ledgerProvider)
    ..watch(settledProvider);
  final engine = ref.watch(engineProvider);
  final ranges = compareRanges(
    query.period,
    ref.watch(nowProvider),
    custom: query.custom,
  );
  final filters = _engineFilters(query.filters);
  final a = await engine.periodSummary(
    ranges.a.fromUtc,
    ranges.a.toUtc,
    filters: filters,
  );
  final before = [
    for (final r in ranges.b)
      await engine.periodSummary(r.fromUtc, r.toUtc, filters: filters),
  ];
  final b = before.length == 1 ? before.single : averageSummaries(before);
  return CompareResult(
    comparison: Comparison(
      a: a,
      b: b,
      categoryDeltas: {
        for (final c in {...a.byCategory.keys, ...b.byCategory.keys})
          c: Paise(
            (a.byCategory[c]?.value ?? 0) - (b.byCategory[c]?.value ?? 0),
          ),
      },
    ),
    a: ranges.a,
    b: ranges.b,
  );
});

/// The banks that appear in the ledger, for the bank filter.
final compareBanksProvider = Provider<List<String>>((ref) {
  final entries = ref.watch(ledgerProvider).value ?? const <LedgerEntry>[];
  return ({for (final e in entries) e.bank}.toList()..sort());
});

// ponytail: Save more's own copy of the settled signal; the merge keeps one.

/// The savings tips and the figures over them, worked out on this phone.
///
/// Recomputed when the ledger changes or the first read finishes. A dismissed
/// tip changes neither, so the page invalidates this after `dismissTip`.
final savingsReportProvider = FutureProvider<SavingsReport>((ref) {
  ref.watch(ledgerProvider);
  ref.watch(settledProvider);
  return ref.watch(engineProvider).savingsTips(ref.watch(nowProvider));
});

/// This month so far against the same days of last month: what the Insights
/// pace pill and Compare tile show.
const monthSoFarQuery = (
  period: ComparePeriod.monthSoFar,
  custom: null,
  filters: noCompareFilters,
);

/// The biggest spends of the month so far, grouped by merchant or payee.
final topSpendsProvider = FutureProvider<List<TopSpend>>((ref) {
  ref
    ..watch(ledgerProvider)
    ..watch(settledProvider);
  final range = monthSoFarRange(ref.watch(nowProvider));
  return ref
      .watch(engineProvider)
      .topSpends(
        range.fromUtc,
        range.toUtc,
        limit: InsightsTokens.topSpendsLimit,
      );
});

/// Months before this one the heatmap reaches back.
const heatmapMonthsBack = 2;

/// Spend by weekday (Mon..Sun) and two-hour band over the last three months,
/// for the mini heatmap.
final spendHeatmapProvider = FutureProvider<List<List<Paise>>>((ref) {
  ref
    ..watch(ledgerProvider)
    ..watch(settledProvider);
  final now = ref.watch(nowProvider);
  return ref
      .watch(engineProvider)
      .spendHeatmap(
        istMonthStartUtc(now, monthsBack: heatmapMonthsBack),
        nextIstMidnightUtc(now),
      );
});
