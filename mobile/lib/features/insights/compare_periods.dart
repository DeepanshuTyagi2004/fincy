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

/// The ranges [period] compares. [custom] is the picked range for
/// [ComparePeriod.custom].
CompareRanges compareRanges(
  ComparePeriod period,
  DateTime nowUtc, {
  PeriodRange? custom,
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

/// The past side of [ranges], the one the "not categorised" line covers. Side
/// `a` is the current month unless a custom range was picked wholly in the
/// past; then `a` is the past side. Several ranges (an average, last year)
/// become one span, earliest start to latest end.
PeriodRange pastSide(CompareRanges ranges, DateTime nowUtc) {
  final past = ranges.a.toUtc.isAfter(istMonthStartUtc(nowUtc))
      ? ranges.b
      : [ranges.a];
  return (
    fromUtc: past.map((r) => r.fromUtc).reduce((x, y) => x.isBefore(y) ? x : y),
    toUtc: past.map((r) => r.toUtc).reduce((x, y) => x.isAfter(y) ? x : y),
  );
}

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

/// Dots of a ring of [total] lit for [now] against [then]: none when there is
/// no [then], all at or above it, and at least one for any spend.
int ringLit(Paise now, Paise then, int total) {
  if (then.value <= 0 || now.value <= 0) return 0;
  if (now.value >= then.value) return total;
  final lit = (now.value * total / then.value).round();
  return lit < 1 ? 1 : lit;
}

/// Rupee steps a day-by-day dot can stand for, per decade.
const _dotSteps = [10, 25, 50];
const _paisePerRupee = 100;
const _decade = 10;

/// The paise one day-by-day dot stands for: the smallest of Rs 10, 25, 50,
/// 100, 250 ... that fits [maxPaise] into [rows] dots.
int dayDotPaise(int maxPaise, int rows) {
  final needed = (maxPaise + rows - 1) ~/ rows;
  for (var scale = 1; ; scale *= _decade) {
    for (final step in _dotSteps) {
      final unit = step * scale * _paisePerRupee;
      if (unit >= needed) return unit;
    }
  }
}

/// Dots for [value] at [unitPaise] a dot, at least one for any spend, at most
/// [rows].
int dotsFor(Paise value, int unitPaise, int rows) {
  if (value.value <= 0) return 0;
  final dots = (value.value / unitPaise).round();
  return dots < 1 ? 1 : (dots > rows ? rows : dots);
}
