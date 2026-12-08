import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import 'compare_periods.dart';

/// Whether the ledger is fully read (#95): no figure is shown before it is.
/// A twin of the shared `settledProvider`, to be merged into it.
final insightsSettledProvider = StreamProvider<bool>(
  (ref) => ref.watch(engineProvider).watchSettled(),
);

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
    ..watch(insightsSettledProvider);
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
