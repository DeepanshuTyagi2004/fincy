import 'package:fincy/app/format.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('formatRupees', () {
    test('paise never show', () {
      expect(formatRupees(const Paise(4238000)), '₹42,380');
      expect(formatRupees(const Paise(4238020)), '₹42,380');
    });

    test('a negative amount that rounds to nothing has no minus', () {
      expect(formatRupees(const Paise(-49)), '₹0');
      expect(formatRupees(const Paise(-50)), '−₹1');
    });

    test('Indian grouping', () {
      expect(formatRupees(const Paise(1000000000)), '₹1,00,00,000');
      expect(formatRupees(const Paise(100000)), '₹1,000');
      expect(formatRupees(const Paise(0)), '₹0');
    });

    test('spend uses U+2212, income uses plus, none has no sign', () {
      expect(formatRupees(const Paise(25000), sign: AmountSign.spend), '−₹250');
      expect(
        formatRupees(const Paise(100000), sign: AmountSign.income),
        '+₹1,000',
      );
      expect(formatRupees(const Paise(100000)), isNot(contains('+')));
    });

    test('whole rupees round half up', () {
      expect(formatRupees(const Paise(4238099)), '₹42,381');
      expect(formatRupees(const Paise(4238049)), '₹42,380');
      expect(formatRupees(const Paise(4238050)), '₹42,381');
      expect(formatRupees(const Paise(99)), '₹1');
    });

    test('an explicit sign wins over the sign of the amount', () {
      expect(
        formatRupees(const Paise(-25000), sign: AmountSign.spend),
        '−₹250',
      );
      expect(
        formatRupees(const Paise(-25000), sign: AmountSign.income),
        '+₹250',
      );
    });

    test('a negative amount keeps its magnitude', () {
      expect(formatRupees(const Paise(-25000)), '−₹250');
    });
  });

  test('an amount being typed keeps its paise', () {
    expect(formatTypedRupees(const Paise(4238050)), '₹42,380.50');
    expect(formatTypedRupees(const Paise(5)), '₹0.05');
    expect(formatTypedRupees(const Paise(-1200)), '−₹12');
  });

  test('a small cell never has a decimal point', () {
    String cell(int rupees) => formatRupeesCompact(Paise(rupees * 100));
    expect(cell(420), '₹420');
    // Rounded once, from the paise.
    expect(formatRupeesCompact(const Paise(10049950)), '₹100k');
    expect(formatRupeesCompact(const Paise(124999950)), '₹12L');
    expect(cell(1234), '₹1,234');
    expect(cell(99999), '₹99,999');
    expect(cell(123456), '₹123k');
    expect(cell(1250000), '₹13L');
    expect(cell(12345678), '₹123L');
  });

  test('a search finds the exact amount and the one that shows', () {
    expect(amountSearchText(const Paise(48650)), '486.50 487');
  });

  group('IST time', () {
    final utc = DateTime.utc(2026, 12, 5, 18, 45);

    test('date rolls over to the next IST day', () {
      expect(formatIstDate(utc), '6 Dec 2026');
    });

    test('time is 12-hour in IST', () {
      expect(formatIstTime(utc), '12:15 am');
      expect(formatIstTime(DateTime.utc(2026, 12, 5, 7, 30)), '1:00 pm');
      expect(formatIstTime(DateTime.utc(2026, 12, 5, 6, 30)), '12:00 pm');
    });

    test('istNow is an IST wall clock built from a UTC instant', () {
      final now = istNow(DateTime.utc(2026, 12, 5, 18, 45));
      expect(now.hour, 0);
      expect(now.day, 6);
    });

    test('istNow defaults to the system clock', () {
      final before = DateTime.now().toUtc().add(
        const Duration(hours: 5, minutes: 30),
      );
      final now = istNow();
      expect(now.difference(before).inSeconds.abs(), lessThan(5));
    });
  });

  group('istMonthStartUtc', () {
    test('is 00:00 IST on the first of the month', () {
      expect(
        istMonthStartUtc(DateTime.utc(2026, 12, 9, 6)),
        DateTime.utc(2026, 11, 30, 18, 30),
      );
    });

    test(
      'a UTC evening already in the next IST month counts as that month',
      () {
        // 2026-11-30 19:00 UTC is 00:30 IST on 1 Dec.
        expect(
          istMonthStartUtc(DateTime.utc(2026, 11, 30, 19)),
          DateTime.utc(2026, 11, 30, 18, 30),
        );
      },
    );

    test('monthsBack crosses a year', () {
      expect(
        istMonthStartUtc(DateTime.utc(2026, 1, 10), monthsBack: 2),
        DateTime.utc(2025, 10, 31, 18, 30),
      );
    });
  });

  group('hours', () {
    test('one hour on the 12-hour clock', () {
      expect(formatHour(0), '12am');
      expect(formatHour(8), '8am');
      expect(formatHour(12), '12pm');
      expect(formatHour(19), '7pm');
      expect(formatHour(24), '12am');
    });

    test('a range shares am or pm when both ends do', () {
      expect(formatHourRange(8, 10), '8-10am');
      expect(formatHourRange(19, 22), '7-10pm');
      expect(formatHourRange(11, 14), '11am-2pm');
      expect(formatHourRange(22, 24), '10pm-12am');
    });
  });
}
