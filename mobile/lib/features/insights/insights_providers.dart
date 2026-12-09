import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/theme/habits_tokens.dart';
import '../../app/theme/insights_tokens.dart';
import 'compare_periods.dart';
import 'habit_card.dart';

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

/// The comparison for [CompareQuery]; recomputed whenever the settled ledger
/// changes. Widgets watch it directly (see [monthSummaryProvider] for why it
/// is not wrapped).
final compareProvider = FutureProvider.family<CompareResult, CompareQuery>((
  ref,
  query,
) async {
  ref.watch(ledgerProvider);
  final engine = ref.watch(engineProvider);
  final ranges = compareRanges(
    query.period,
    ref.watch(nowProvider),
    custom: query.custom,
  );
  await untilSettled(ref);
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

/// The savings tips and the figures over them, worked out on this phone.
///
/// Recomputed when the settled ledger changes. A dismissed tip does not
/// change it, so the page invalidates this after `dismissTip`.
final savingsReportProvider = FutureProvider<SavingsReport>((ref) async {
  ref.watch(ledgerProvider);
  final engine = ref.watch(engineProvider);
  final now = ref.watch(nowProvider);
  await untilSettled(ref);
  return engine.savingsTips(now);
});

/// This month so far against the same days of last month: what the Insights
/// pace pill and Compare tile show.
const monthSoFarQuery = (
  period: ComparePeriod.monthSoFar,
  custom: null,
  filters: noCompareFilters,
);

/// The biggest spends of the month so far, grouped by merchant or payee.
final topSpendsProvider = FutureProvider<List<TopSpend>>((ref) async {
  ref.watch(ledgerProvider);
  final range = monthSoFarRange(ref.watch(nowProvider));
  final engine = ref.watch(engineProvider);
  await untilSettled(ref);
  return engine.topSpends(
    range.fromUtc,
    range.toUtc,
    limit: InsightsTokens.topSpendsLimit,
  );
});

/// Months before this one the heatmap reaches back.
const heatmapMonthsBack = 2;

/// Spend by weekday (Mon..Sun) and two-hour band over the last three months,
/// for the mini heatmap.
final spendHeatmapProvider = FutureProvider<List<List<Paise>>>((ref) async {
  ref.watch(ledgerProvider);
  final now = ref.watch(nowProvider);
  final engine = ref.watch(engineProvider);
  await untilSettled(ref);
  return engine.spendHeatmap(
    istMonthStartUtc(now, monthsBack: heatmapMonthsBack),
    nextIstMidnightUtc(now),
  );
});

/// The busiest heatmap cell: [weekday] 1 (Monday) to 7, [band] 0 to 11 from
/// 06:00 IST, and the category that took most of that cell's spend.
typedef HeatPeak = ({int weekday, int band, String category});

/// Share of the first week in the month after salary, and the average spend
/// of each of the four weeks, over the completed salary cycles.
///
/// [lastCycleStart] is when the latest of those cycles began (the salary
/// credit), so a week column can open that cycle's own days.
typedef AfterSalary = ({
  int firstWeekPercent,
  List<Paise> weeks,
  DateTime lastCycleStart,
});

/// Everything the Your habits screen draws from the ledger.
final class HabitsData {
  const HabitsData({
    required this.heat,
    required this.peak,
    required this.afterSalary,
    required this.medianPayment,
    required this.peoplePercent,
    required this.biggestDay,
  });

  /// Spend by weekday (Monday first) and two-hour band, last three months.
  final List<List<Paise>> heat;
  final HeatPeak? peak;

  /// Null when Fincy found no regular salary (or nothing was spent after it).
  final AfterSalary? afterSalary;

  /// Half of the payments are under this. Null with no spend.
  final Paise? medianPayment;

  /// Share of spend that goes to people, not shops. Null with no spend.
  final int? peoplePercent;

  /// The weekday (1 to 7) with the most spend and its share of the total.
  final ({int weekday, int percent})? biggestDay;
}

/// The habits figures, or null during the first read (#95): a half-read
/// ledger never shows a figure. Later reads keep the settled figures (#115).
final habitsProvider = FutureProvider<HabitsData?>((ref) async {
  if (ref.watch(firstReadProvider)) return null;
  final engine = ref.watch(engineProvider);
  final now = ref.watch(nowProvider);
  final entries = await ref.watch(ledgerProvider.future);
  await untilSettled(ref);
  return readHabits(engine, entries, now);
}, retry: (_, _) => null);

/// Every habit card (#120): the habit patterns, then the facts of Your
/// habits. One list for Insights, View all and Your habits, so the counts
/// match. Still reading or failed sources add nothing yet.
final habitCardsProvider = Provider<List<HabitCard>>(
  (ref) => habitCardsOf(
    ref.watch(patternsProvider).value ?? const [],
    ref.watch(habitsProvider).value,
  ),
);

/// Reads the habits for this IST month and the two before it, up to [now].
Future<HabitsData> readHabits(
  FincyEngine engine,
  List<LedgerEntry> entries,
  DateTime now,
) async {
  final from = istMonthStartUtc(now, monthsBack: 2);
  final heat = await engine.spendHeatmap(from, now);
  final total = await engine.periodSummary(from, now);
  final people = await engine.periodSummary(
    from,
    now,
    filters: const InsightFilters(payeeKind: PayeeKind.person),
  );
  final spends = [
    for (final e in entries)
      if (e.ledgerClass == LedgerClass.spend &&
          !e.excluded &&
          !e.occurredAt.isBefore(from) &&
          e.occurredAt.isBefore(now))
        e,
  ];
  return HabitsData(
    heat: heat,
    peak: peakOf(heat, spends),
    afterSalary: afterSalaryOf(await engine.salaryCycles(nowUtc: now)),
    medianPayment: _median(spends),
    peoplePercent: total.spend.value == 0
        ? null
        : _percent(people.spend.value, total.spend.value),
    biggestDay: _biggestDay(heat),
  );
}

/// The heatmap band (0 to 11) of an IST hour.
int _band(int hour) =>
    ((hour - HabitsTokens.firstBandHour) % Duration.hoursPerDay) ~/
    HabitsTokens.bandHours;

int _percent(int part, int whole) =>
    (part * HabitsTokens.percent / whole).round();

HeatPeak? peakOf(List<List<Paise>> heat, List<LedgerEntry> spends) {
  var best = 0;
  var weekday = 0;
  var band = 0;
  for (var d = 0; d < heat.length; d++) {
    for (var b = 0; b < heat[d].length; b++) {
      if (heat[d][b].value > best) {
        best = heat[d][b].value;
        weekday = d + 1;
        band = b;
      }
    }
  }
  if (best == 0) return null;
  final byCategory = <String, int>{};
  for (final e in spends) {
    final wall = istNow(e.occurredAt);
    if (wall.weekday == weekday && _band(wall.hour) == band) {
      byCategory.update(
        e.category,
        (v) => v + e.amount.value,
        ifAbsent: () => e.amount.value,
      );
    }
  }
  final top = byCategory.entries.reduce((a, b) => b.value > a.value ? b : a);
  return (weekday: weekday, band: band, category: top.key);
}

AfterSalary? afterSalaryOf(List<SalaryCycle> cycles) {
  if (cycles.isEmpty) return null;
  final sums = List<int>.filled(cycles.first.weekSpend.length, 0);
  for (final c in cycles) {
    for (var w = 0; w < sums.length; w++) {
      sums[w] += c.weekSpend[w].value;
    }
  }
  final total = sums.fold(0, (a, b) => a + b);
  if (total == 0) return null;
  return (
    firstWeekPercent: _percent(sums.first, total),
    weeks: [for (final s in sums) Paise(s ~/ cycles.length)],
    lastCycleStart: cycles
        .map((c) => c.creditedAt)
        .reduce((a, b) => a.isAfter(b) ? a : b),
  );
}

Paise? _median(List<LedgerEntry> spends) {
  if (spends.isEmpty) return null;
  final sorted = [for (final e in spends) e.amount.value]..sort();
  return Paise(sorted[sorted.length ~/ 2]);
}

({int weekday, int percent})? _biggestDay(List<List<Paise>> heat) {
  final days = [for (final row in heat) row.fold(0, (sum, v) => sum + v.value)];
  final total = days.fold(0, (a, b) => a + b);
  if (total == 0) return null;
  var top = 0;
  for (var d = 1; d < days.length; d++) {
    if (days[d] > days[top]) top = d;
  }
  return (weekday: top + 1, percent: _percent(days[top], total));
}
