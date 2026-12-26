import '../support/entries.dart';
import 'package:fincy/app/format.dart';
import 'package:fincy/features/insights/compare_periods.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_test/flutter_test.dart';

PeriodSummary _summary({
  int spend = 0,
  Map<String, int> cats = const {},
  List<int> days = const [],
  bool settled = true,
  int count = 0,
}) => PeriodSummary(
  spend: Paise(spend),
  income: Paise(spend),
  count: count,
  byCategory: {for (final e in cats.entries) e.key: Paise(e.value)},
  byDay: [for (final d in days) Paise(d)],
  settled: settled,
);

void main() {
  // 2026-12-09 11:30 IST.
  final now = DateTime.utc(2026, 12, 9, 6);

  test('month so far runs from day 1 to the end of today', () {
    final r = compareRanges(ComparePeriod.monthSoFar, now);
    expect(r.a.fromUtc, istDayStartUtc(2026, 12, 1));
    expect(r.a.toUtc, istDayStartUtc(2026, 12, 10));
    expect(r.b.single.fromUtc, istDayStartUtc(2026, 11, 1));
    expect(r.b.single.toUtc, istDayStartUtc(2026, 11, 10));
  });

  test('day 1 compares day 1 only', () {
    final r = compareRanges(
      ComparePeriod.monthSoFar,
      DateTime.utc(2026, 12, 1),
    );
    expect(r.a.toUtc, istDayStartUtc(2026, 12, 2));
    expect(r.b.single.toUtc, istDayStartUtc(2026, 11, 2));
  });

  test('the 31st clamps to a 30-day previous month', () {
    final r = compareRanges(
      ComparePeriod.monthSoFar,
      DateTime.utc(2026, 12, 31),
    );
    expect(r.b.single.toUtc, istDayStartUtc(2026, 12, 1));
    final feb = sameDaysMonthsBack(DateTime.utc(2026, 3, 30), 1);
    expect(feb.toUtc, istDayStartUtc(2026, 3, 1));
  });

  test('full month sets the days so far against all of last month', () {
    final r = compareRanges(ComparePeriod.fullMonth, now);
    expect(r.a.toUtc, istDayStartUtc(2026, 12, 10));
    expect(r.b.single.fromUtc, istDayStartUtc(2026, 11, 1));
    expect(r.b.single.toUtc, istDayStartUtc(2026, 12, 1));
  });

  test('averages reach back 3 or 6 months over the same days', () {
    final three = compareRanges(ComparePeriod.average3, now);
    expect(three.b, hasLength(3));
    expect(three.b.last.fromUtc, istDayStartUtc(2026, 9, 1));
    final six = compareRanges(ComparePeriod.average6, now);
    expect(six.b, hasLength(6));
    expect(six.b.last.toUtc, istDayStartUtc(2026, 6, 10));
    expect(averageMonths(ComparePeriod.average6), 6);
    expect(averageMonths(ComparePeriod.average3), 3);
  });

  test('same month last year', () {
    final r = compareRanges(ComparePeriod.lastYear, now);
    expect(r.b.single.fromUtc, istDayStartUtc(2025, 12, 1));
    expect(r.b.single.toUtc, istDayStartUtc(2025, 12, 10));
  });

  test('any two months: the later against the earlier, today at most', () {
    final december = DateTime.utc(2026, 12);
    final march = DateTime.utc(2025, 3);
    for (final pair in [
      monthPair(december, march),
      monthPair(march, december),
    ]) {
      final r = compareRanges(ComparePeriod.months, now, months: pair);
      expect(r.a, monthSoFarRange(now));
      expect(r.b.single, (
        fromUtc: istDayStartUtc(2025, 3, 1),
        toUtc: istDayStartUtc(2025, 4, 1),
      ));
    }
  });

  test('custom is set against the range just before it', () {
    final custom = (
      fromUtc: istDayStartUtc(2026, 12, 3),
      toUtc: istDayStartUtc(2026, 12, 8),
    );
    final r = compareRanges(ComparePeriod.custom, now, custom: custom);
    expect(r.a, custom);
    expect(r.b.single.fromUtc, istDayStartUtc(2026, 11, 28));
    expect(r.b.single.toUtc, istDayStartUtc(2026, 12, 3));
  });

  test('average of summaries divides by their number', () {
    final avg = averageSummaries([
      _summary(spend: 300, cats: {'food': 300}, days: [100, 200], count: 3),
      _summary(
        spend: 100,
        cats: {'food': 50, 'fuel': 50},
        days: [100],
        count: 1,
        settled: false,
      ),
    ]);
    expect(avg.spend, const Paise(200));
    expect(avg.count, 2);
    expect(avg.byCategory, {'food': const Paise(175), 'fuel': const Paise(25)});
    expect(avg.byDay, [const Paise(100), const Paise(100)]);
    expect(avg.settled, isFalse);
  });

  group('pastSide', () {
    test('one past range is returned as it is', () {
      final r = compareRanges(ComparePeriod.fullMonth, now);
      expect(pastSide(r, now), r.b.single);
    });

    test('several ranges span the earliest start to the latest end', () {
      final r = compareRanges(ComparePeriod.average3, now);
      expect(pastSide(r, now), (
        fromUtc: istDayStartUtc(2026, 9, 1),
        toUtc: istDayStartUtc(2026, 11, 10),
      ));
    });

    test('a custom range wholly in the past is itself the past side', () {
      final custom = (
        fromUtc: istDayStartUtc(2026, 8, 1),
        toUtc: istDayStartUtc(2026, 8, 11),
      );
      final r = compareRanges(ComparePeriod.custom, now, custom: custom);
      expect(pastSide(r, now), custom);
    });

    test('a custom range in this month leaves the range before it', () {
      final custom = (
        fromUtc: istDayStartUtc(2026, 12, 3),
        toUtc: istDayStartUtc(2026, 12, 8),
      );
      final r = compareRanges(ComparePeriod.custom, now, custom: custom);
      expect(pastSide(r, now), r.b.single);
    });
  });

  group('pastMonths', () {
    CompareRanges of(int one, int two) => compareRanges(
      ComparePeriod.months,
      now,
      months: monthPair(DateTime.utc(2026, one), DateTime.utc(2026, two)),
    );

    test('two months that are over are both covered, the earlier first', () {
      final r = of(11, 9);
      expect(pastMonths(r, now), (period: r.b.single, also: r.a));
      expect(r.b.single.fromUtc, istDayStartUtc(2026, 9, 1));
    });

    test('with the current month, only the other one is past', () {
      final r = of(12, 9);
      expect(pastMonths(r, now), isNull);
      expect(pastSide(r, now), r.b.single);
    });
  });

  test('a usual month is the mean of the months covered in full', () {
    final months = [
      (year: 2026, month: 9, spend: 100),
      (year: 2026, month: 10, spend: 600),
      (year: 2026, month: 11, spend: 0),
    ];
    // September is seen only from the 25th: left out. A covered month of
    // nothing counts.
    final first = DateTime.utc(2026, 9, 25);
    expect(firstPaymentAt([entry(at: first), entry(id: 2)]), first);
    expect(usualMonth(months, first), 300);
    expect(usualMonth(months, DateTime.utc(2026, 9)), 233);
    expect(usualMonth(months, firstPaymentAt(const [])), isNull);
  });
}
