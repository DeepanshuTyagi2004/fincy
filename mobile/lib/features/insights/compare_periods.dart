import 'package:fincy_engine/fincy_engine.dart';

import '../../app/format.dart';
import '../../app/routes.dart';
import '../transactions/insight_query.dart';

/// UTC bounds of a period; [toUtc] is exclusive.
typedef PeriodRange = ({DateTime fromUtc, DateTime toUtc});

/// The transactions list for [range] (#106): its IST days, spend only,
/// optionally one [category] or one top-spends group, and the [insight]
/// filters (Compare's payee kind, bank, method, day and time, or a set of
/// categories) the figure was computed with, so the list sums to it. With
/// [payers] it is the money received from them instead.
/// [PeriodRange.toUtc] is exclusive, so the last day shown is the one a
/// minute before it. [weekday] (1 Monday to 7) keeps one day of the week.
String periodListRoute(
  PeriodRange range, {
  String? category,
  String? sub,
  String? merchantId,
  String? payee,
  InsightFilters? insight,
  Set<String>? payers,
  int? weekday,
}) {
  final from = istNow(range.fromUtc);
  final to = istNow(range.toUtc.subtract(const Duration(minutes: 1)));
  return Routes.transactionsFiltered(
    from: DateTime.utc(from.year, from.month, from.day),
    to: DateTime.utc(to.year, to.month, to.day),
    category: category,
    sub: sub,
    weekday: weekday,
    spentOnly: payers == null,
    receivedOnly: payers != null,
    merchantId: merchantId,
    payee: payee,
    filters: {
      if (insight != null) ...insightQuery(insight),
      if (payers != null) ...payersQuery(payers),
    },
  );
}

/// What the current period is set against. The first two are free (#66); the
/// rest need older data or a custom range and are Premium (#97).
enum ComparePeriod {
  /// Day 1 to today against the same days of last month.
  monthSoFar,

  /// This month so far against the whole of last month.
  fullMonth,

  /// This month so far against the average of the same days in the 3 months
  /// before.
  average3,

  /// The same, over 6 months.
  average6,

  /// This month so far against the same days a year ago.
  lastYear,

  /// One month against any other.
  months,

  /// A range the user picked against the equally long range before it.
  custom,
}

const _threeMonths = 3;
const _sixMonths = 6;
const _monthsInYear = 12;

/// Months an average period reaches back.
int averageMonths(ComparePeriod period) =>
    period == ComparePeriod.average6 ? _sixMonths : _threeMonths;

/// The two sides of a comparison: [a] is the period shown as "now" and [b] the
/// ranges it is set against (one, or several to average).
typedef CompareRanges = ({PeriodRange a, List<PeriodRange> b});

/// Two months to compare, each by its first day.
typedef MonthPair = ({DateTime a, DateTime b});

/// Day 1 to today (IST) of the month holding [nowUtc].
PeriodRange monthSoFarRange(DateTime nowUtc) =>
    (fromUtc: istMonthStartUtc(nowUtc), toUtc: nextIstMidnightUtc(nowUtc));

/// Day 1 to today's day of the IST month [monthsBack] before [nowUtc]; the
/// day is clamped to that month's length (31st against a 30-day month).
PeriodRange sameDaysMonthsBack(DateTime nowUtc, int monthsBack) {
  final ist = istNow(nowUtc);
  final month = DateTime.utc(ist.year, ist.month - monthsBack);
  final length = DateTime.utc(month.year, month.month + 1, 0).day;
  final last = ist.day < length ? ist.day : length;
  return (
    fromUtc: istDayStartUtc(month.year, month.month, 1),
    toUtc: istDayStartUtc(month.year, month.month, last + 1),
  );
}

/// The IST month holding [month] (a day of it), up to today when it is the
/// current one.
PeriodRange monthRange(DateTime month, DateTime nowUtc) {
  final ist = istNow(nowUtc);
  return ist.year == month.year && ist.month == month.month
      ? monthSoFarRange(nowUtc)
      : (
          fromUtc: istDayStartUtc(month.year, month.month, 1),
          toUtc: istDayStartUtc(month.year, month.month + 1, 1),
        );
}

/// [one] and [two] as the pair [ComparePeriod.months] takes, the later first.
MonthPair monthPair(DateTime one, DateTime two) =>
    one.isBefore(two) ? (a: two, b: one) : (a: one, b: two);

/// The ranges [period] compares. [custom] is the picked range for
/// [ComparePeriod.custom], [months] the pair for [ComparePeriod.months].
CompareRanges compareRanges(
  ComparePeriod period,
  DateTime nowUtc, {
  PeriodRange? custom,
  MonthPair? months,
}) {
  final soFar = monthSoFarRange(nowUtc);
  switch (period) {
    case ComparePeriod.monthSoFar:
      return (a: soFar, b: [sameDaysLastMonth(nowUtc)]);
    case ComparePeriod.fullMonth:
      final ist = istNow(nowUtc);
      final last = DateTime.utc(ist.year, ist.month - 1);
      return (
        a: soFar,
        b: [
          (
            fromUtc: istDayStartUtc(last.year, last.month, 1),
            toUtc: istDayStartUtc(last.year, last.month + 1, 1),
          ),
        ],
      );
    case ComparePeriod.average3:
    case ComparePeriod.average6:
      return (
        a: soFar,
        b: [
          for (var i = 1; i <= averageMonths(period); i++)
            sameDaysMonthsBack(nowUtc, i),
        ],
      );
    case ComparePeriod.lastYear:
      return (a: soFar, b: [sameDaysMonthsBack(nowUtc, _monthsInYear)]);
    case ComparePeriod.months:
      return (
        a: monthRange(months!.a, nowUtc),
        b: [monthRange(months.b, nowUtc)],
      );
    case ComparePeriod.custom:
      final range = custom!;
      final length = range.toUtc.difference(range.fromUtc);
      return (
        a: range,
        b: [(fromUtc: range.fromUtc.subtract(length), toUtc: range.fromUtc)],
      );
  }
}

/// The months of an average the ledger covers in full: its first payment,
/// [firstPayment], is on the month's first IST day or before. A month before
/// the ledger began is not a month of ₹0, and a partly covered one would pull
/// the average down (the whole-window rule of the Save more tips).
List<PeriodRange> coveredMonths(
  List<PeriodRange> months,
  DateTime? firstPayment,
) => [
  for (final r in months)
    if (firstPayment != null &&
        firstPayment.isBefore(r.fromUtc.add(const Duration(days: 1))))
      r,
];

/// When the first of [entries] happened, where the ledger begins; null with
/// none.
DateTime? firstPaymentAt(Iterable<LedgerEntry> entries) {
  DateTime? first;
  for (final e in entries) {
    if (first == null || e.occurredAt.isBefore(first)) first = e.occurredAt;
  }
  return first;
}

/// A usual month: the mean spend (paise) of the [finished] IST months that are
/// covered in full from [firstPayment], months of ₹0 among them, the rule
/// Compare averages by ([coveredMonths]). Null when none is.
int? usualMonth(
  Iterable<({int year, int month, int spend})> finished,
  DateTime? firstPayment,
) {
  final covered = [
    for (final m in finished)
      if (coveredMonths([
        (
          fromUtc: istDayStartUtc(m.year, m.month, 1),
          toUtc: istDayStartUtc(m.year, m.month + 1, 1),
        ),
      ], firstPayment).isNotEmpty)
        m.spend,
  ];
  return covered.isEmpty
      ? null
      : covered.fold(0, (a, b) => a + b) ~/ covered.length;
}

/// The past side of [ranges], the one the "not categorised" line covers. Side
/// `a` is the current month unless a custom range was picked wholly in the
/// past; then `a`, the period measured, is the past side (two past months are
/// [pastMonths]). Several ranges (an average, last year) become one span,
/// earliest start to latest end.
PeriodRange pastSide(CompareRanges ranges, DateTime nowUtc) {
  final past = ranges.a.toUtc.isAfter(istMonthStartUtc(nowUtc))
      ? ranges.b
      : [ranges.a];
  return spanOf(past);
}

/// The two months of [ranges], the earlier first, when both are over: the
/// "not categorised" line then covers both. Null when the later one is still
/// running; [pastSide] is then the other month.
({PeriodRange period, PeriodRange also})? pastMonths(
  CompareRanges ranges,
  DateTime nowUtc,
) => ranges.a.toUtc.isAfter(istMonthStartUtc(nowUtc))
    ? null
    : (period: ranges.b.single, also: ranges.a);

/// From the earliest start to the latest end of [ranges] (at least one).
PeriodRange spanOf(List<PeriodRange> ranges) => (
  fromUtc: ranges.map((r) => r.fromUtc).reduce((x, y) => x.isBefore(y) ? x : y),
  toUtc: ranges.map((r) => r.toUtc).reduce((x, y) => x.isAfter(y) ? x : y),
);

/// The mean of [summaries] (at least one): totals and each category and day
/// divided by their number, so a day a shorter month lacks counts as 0.
PeriodSummary averageSummaries(List<PeriodSummary> summaries) {
  final n = summaries.length;
  Paise mean(Paise Function(PeriodSummary s) of) =>
      Paise(summaries.fold(0, (sum, s) => sum + of(s).value) ~/ n);
  final categories = {for (final s in summaries) ...s.byCategory.keys};
  final days = summaries.fold(
    0,
    (most, s) => s.byDay.length > most ? s.byDay.length : most,
  );
  return PeriodSummary(
    spend: mean((s) => s.spend),
    income: mean((s) => s.income),
    count: summaries.fold(0, (sum, s) => sum + s.count) ~/ n,
    byCategory: {
      for (final c in categories)
        c: mean((s) => s.byCategory[c] ?? const Paise(0)),
    },
    byDay: [
      for (var i = 0; i < days; i++)
        mean((s) => i < s.byDay.length ? s.byDay[i] : const Paise(0)),
    ],
    settled: summaries.every((s) => s.settled),
  );
}

const _hundred = 100;

/// The change from [then] to [now] in whole percent, or null when [then] is 0
/// (nothing to compare against).
int? percentChange(Paise now, Paise then) => then.value == 0
    ? null
    : ((now.value - then.value) * _hundred / then.value).round();

/// `+13%`, `−13%` (U+2212) or `0%`.
String signedPercent(int percent) => switch (percent) {
  0 => '0%',
  > 0 => '+$percent%',
  _ => '−${-percent}%',
};
