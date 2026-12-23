import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/auth/entitlement.dart';
import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/theme/habits_tokens.dart';
import '../../app/theme/insights_tokens.dart';
import 'compare_periods.dart';
import '../transactions/transaction_filter.dart' show freeHistoryStartUtc;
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

  /// The ranges behind [Comparison.b]; none when an average has no month the
  /// ledger covers.
  final List<PeriodRange> b;
}

/// The engine filters of the Compare [f]; the one mapping Compare's figures
/// and the lists they open both use.
InsightFilters engineFilters(CompareFilters f) => InsightFilters(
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
  final ledger = ref.watch(ledgerProvider.future);
  final engine = ref.watch(engineProvider);
  final ranges = compareRanges(
    query.period,
    ref.watch(nowProvider),
    custom: query.custom,
  );
  await untilSettled(ref);
  final filters = engineFilters(query.filters);
  final a = await engine.periodSummary(
    ranges.a.fromUtc,
    ranges.a.toUtc,
    filters: filters,
  );
  var past = ranges.b;
  if (query.period == ComparePeriod.average3 ||
      query.period == ComparePeriod.average6) {
    final entries = await ledger;
    past = coveredMonths(
      past,
      entries.isEmpty
          ? null
          : entries
                .map((e) => e.occurredAt)
                .reduce((x, y) => x.isBefore(y) ? x : y),
    );
  }
  final before = [
    for (final r in past)
      await engine.periodSummary(r.fromUtc, r.toUtc, filters: filters),
  ];
  final b = switch (before.length) {
    0 => const PeriodSummary(
      spend: Paise(0),
      income: Paise(0),
      count: 0,
      byCategory: {},
      byDay: [],
      settled: true,
    ),
    1 => before.single,
    _ => averageSummaries(before),
  };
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
    b: past,
  );
});

/// The banks that appear in the ledger, for the bank filter. Entries typed in
/// by hand sit under [manualBank], which is not a bank.
final compareBanksProvider = Provider<List<String>>((ref) {
  final entries = ref.watch(ledgerProvider).value ?? const <LedgerEntry>[];
  return ({
    for (final e in entries)
      if (e.bank != manualBank) e.bank,
  }.toList()..sort());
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
  final range = heatmapRange(now);
  return engine.spendHeatmap(range.fromUtc, range.toUtc);
});

/// The window both heatmaps cover: the IST month [heatmapMonthsBack] back to
/// the next IST midnight, so a payment stamped later today is in.
PeriodRange heatmapRange(DateTime now) => (
  fromUtc: istMonthStartUtc(now, monthsBack: heatmapMonthsBack),
  toUtc: nextIstMidnightUtc(now),
);

/// The busiest heatmap cell: [weekday] 1 (Monday) to 7, [band] 0 to 11 from
/// 06:00 IST, and the category that took most of that cell's spend.
typedef HeatPeak = ({int weekday, int band, String category});

/// Share of the first week in the four weeks after the latest salary, and the
/// spend of each of the four weeks.
///
/// [lastCycleStart] is when that cycle began (the salary credit), so a week
/// column opens that cycle's own days: the figures and the list a tap opens
/// are the same payments (#121).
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
  // Free sees 3 months (#66, #121): the salary card stays inside them.
  final premium = ref.watch(entitlementProvider).premium;
  final entries = await ref.watch(ledgerProvider.future);
  await untilSettled(ref);
  return readHabits(
    engine,
    entries,
    now,
    salaryFromUtc: premium ? null : freeHistoryStartUtc(now),
  );
}, retry: (_, _) => null);

/// Every habit card (#120): the habit patterns, then the facts of Your
/// habits. One list for Insights, View all and Your habits, so the counts
/// match. Still reading or failed sources add nothing yet.
final habitCardsProvider = Provider<List<HabitCard>>(
  (ref) => habitCardsOf(
    ref.watch(patternsProvider).value ?? const [],
    ref.watch(habitsProvider).value,
    ref.watch(nowProvider),
  ),
);

/// Reads the habits for this IST month and the two before it, up to the end
/// of today. With [salaryFromUtc] (Free), the After salary card needs a
/// cycle credited at or after it.
Future<HabitsData> readHabits(
  FincyEngine engine,
  List<LedgerEntry> entries,
  DateTime now, {
  DateTime? salaryFromUtc,
}) async {
  final (fromUtc: from, toUtc: to) = heatmapRange(now);
  final heat = await engine.spendHeatmap(from, to);
  final total = await engine.periodSummary(from, to);
  final people = await engine.periodSummary(
    from,
    to,
    filters: const InsightFilters(payeeKind: PayeeKind.person),
  );
  final spends = [
    for (final e in entries)
      if (e.ledgerClass == LedgerClass.spend &&
          !e.excluded &&
          !e.occurredAt.isBefore(from) &&
          e.occurredAt.isBefore(to))
        e,
  ];
  return HabitsData(
    heat: heat,
    peak: peakOf(heat, spends),
    afterSalary: afterSalaryOf(
      await engine.salaryCycles(nowUtc: now),
      entries,
      fromUtc: salaryFromUtc,
    ),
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

/// The latest of [cycles]: its four weeks are IST calendar days counted from
/// the day of the credit, the same days the list of a week shows, summed from
/// [entries] (spend, not excluded). Null with no cycle or no spend in it, or
/// when the latest cycle was credited before [fromUtc] (the Free history
/// start: the list of a week would lock those days).
AfterSalary? afterSalaryOf(
  List<SalaryCycle> cycles,
  List<LedgerEntry> entries, {
  DateTime? fromUtc,
}) {
  if (cycles.isEmpty) return null;
  final credited = cycles
      .map((c) => c.creditedAt)
      .reduce((a, b) => a.isAfter(b) ? a : b);
  if (fromUtc != null && credited.isBefore(fromUtc)) return null;
  final weeks = cycles.first.weekSpend.length;
  final credit = istNow(credited);
  final start = DateTime.utc(credit.year, credit.month, credit.day);
  final sums = List<int>.filled(weeks, 0);
  for (final e in entries) {
    if (e.ledgerClass != LedgerClass.spend || e.excluded) continue;
    final at = istNow(e.occurredAt);
    final days = DateTime.utc(
      at.year,
      at.month,
      at.day,
    ).difference(start).inDays;
    if (days < 0 || days >= weeks * DateTime.daysPerWeek) continue;
    sums[days ~/ DateTime.daysPerWeek] += e.amount.value;
  }
  final total = sums.fold(0, (a, b) => a + b);
  if (total == 0) return null;
  return (
    firstWeekPercent: _percent(sums.first, total),
    weeks: [for (final s in sums) Paise(s)],
    lastCycleStart: credited,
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
