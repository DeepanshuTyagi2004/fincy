import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:intl/intl.dart';

/// How the sign of an amount is shown. Never colour alone (UI_RULES.md §4).
enum AmountSign { none, spend, income }

/// Printed before a self-transfer's amount (#101): money moved, not spent.
const transferArrow = '↔ ';

const Duration _istOffset = Duration(hours: 5, minutes: 30);
const String _minus = '−';
const List<String> _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// `₹1,00,000`, or `₹1,00,000.50` when there are paise, from integer paise:
/// the one way money reads as text, so a total is the same on every screen and
/// is never rounded. [paise] true prints `.00` too (typed amounts and search);
/// false rounds half up to whole rupees.
/// [AmountSign.spend] prefixes U+2212, [AmountSign.income] a plus, whatever
/// the sign of [amount] (only its magnitude is shown); with
/// [AmountSign.none] a negative amount gets U+2212.
String formatRupees(
  Paise amount, {
  bool? paise,
  AmountSign sign = AmountSign.none,
}) {
  final magnitude = amount.value.abs();
  paise ??= magnitude % 100 != 0;
  final rupees = paise ? magnitude ~/ 100 : (magnitude + 50) ~/ 100;
  final whole = _indianGrouping('$rupees');
  final fraction = paise
      ? '.${(magnitude % 100).toString().padLeft(2, '0')}'
      : '';
  final prefix = switch (sign) {
    AmountSign.spend => _minus,
    AmountSign.income => '+',
    AmountSign.none => amount.value < 0 ? _minus : '',
  };
  return '$prefix₹$whole$fraction';
}

/// A short rupee figure for a chart label: `₹420`, `₹1.2k`, `₹1.5L`.
String formatRupeesCompact(Paise amount) {
  final rupees = (amount.value.abs() + 50) ~/ 100;
  String scaled(int unit, String suffix) {
    final tenths = (rupees * 10 / unit).round();
    final text = tenths % 10 == 0
        ? '${tenths ~/ 10}'
        : (tenths / 10).toString();
    return '₹$text$suffix';
  }

  if (rupees >= 100000) return scaled(100000, 'L');
  if (rupees >= 1000) return scaled(1000, 'k');
  return '₹$rupees';
}

/// Last three digits together, then pairs: 12345678 becomes 1,23,45,678.
String _indianGrouping(String digits) {
  if (digits.length <= 3) return digits;
  final head = digits.substring(0, digits.length - 3);
  final tail = digits.substring(digits.length - 3);
  final groups = <String>[];
  for (var end = head.length; end > 0; end -= 2) {
    groups.add(head.substring(end < 2 ? 0 : end - 2, end));
  }
  return '${groups.reversed.join(',')},$tail';
}

/// The IST wall clock for a UTC instant, as a UTC-flagged [DateTime] whose
/// fields read as IST. Use it for calendar maths only, never to store.
DateTime istNow([DateTime? nowUtc]) =>
    (nowUtc ?? DateTime.now()).toUtc().add(_istOffset);

/// The next IST midnight after [nowUtc], as a UTC instant.
DateTime nextIstMidnightUtc(DateTime nowUtc) {
  final ist = istNow(nowUtc);
  return DateTime.utc(ist.year, ist.month, ist.day + 1).subtract(_istOffset);
}

/// The first instant of the IST month [monthsBack] months before the one
/// holding [nowUtc], as a UTC instant.
DateTime istMonthStartUtc(DateTime nowUtc, {int monthsBack = 0}) {
  final ist = istNow(nowUtc);
  return DateTime.utc(ist.year, ist.month - monthsBack).subtract(_istOffset);
}

/// The first instant of the IST calendar day [year]-[month]-[day], as a UTC
/// instant. A day past the month's end rolls over into the next month.
DateTime istDayStartUtc(int year, int month, int day) =>
    DateTime.utc(year, month, day).subtract(_istOffset);

/// `6 Dec 2026`, in IST.
String formatIstDate(DateTime utc) {
  final ist = istNow(utc);
  return '${ist.day} ${_months[ist.month - 1]} ${ist.year}';
}

/// [formatIstDate], without the year while it is [now]'s IST year: `6 Dec`.
String formatIstShortDate(DateTime utc, {required DateTime now}) {
  final ist = istNow(utc);
  return ist.year == istNow(now).year
      ? '${ist.day} ${_months[ist.month - 1]}'
      : formatIstDate(utc);
}

/// The IST calendar day of a UTC instant, as a date with no time of day (the
/// shape a split's `occurredOn` has).
DateTime istDay(DateTime utc) {
  final ist = istNow(utc);
  return DateTime(ist.year, ist.month, ist.day);
}

/// `1:00 pm`, in IST.
String formatIstTime(DateTime utc) {
  final ist = istNow(utc);
  final hour12 = ist.hour % 12 == 0 ? 12 : ist.hour % 12;
  final minute = ist.minute.toString().padLeft(2, '0');
  return '$hour12:$minute ${ist.hour < 12 ? 'am' : 'pm'}';
}

/// `8am`, `12pm`: an IST wall-clock [hour] 0-24 on the 12-hour clock.
String formatHour(int hour) => '${_hour12(hour)}${_meridiem(hour)}';

/// `8-10am` for hours in the same half of the day, else `11am-1pm`. [start]
/// and [end] are IST wall-clock hours 0-24.
String formatHourRange(int start, int end) => _meridiem(start) == _meridiem(end)
    ? '${_hour12(start)}-${_hour12(end)}${_meridiem(end)}'
    : '${formatHour(start)}-${formatHour(end)}';

int _hour12(int hour) => hour % 12 == 0 ? 12 : hour % 12;

String _meridiem(int hour) => hour % 24 < 12 ? 'am' : 'pm';

/// Full month name (`December`) for [month] 1-12 in [locale].
String monthName(int month, String locale) =>
    DateFormat.MMMM(locale).format(DateTime.utc(_nameYear, month));

/// Short month name (`Nov`) for [month] 1-12 in [locale].
String monthShort(int month, String locale) =>
    DateFormat.MMM(locale).format(DateTime.utc(_nameYear, month));

/// Short month and year (`Dec 2026`) of an IST date.
String monthYear(DateTime ist, String locale) =>
    DateFormat.yMMM(locale).format(DateTime.utc(ist.year, ist.month));

/// Short (`Mon`) or full (`Monday`) weekday name for [weekday] 1 (Monday) to
/// 7 in [locale].
String weekdayName(int weekday, String locale, {bool full = false}) {
  // 2024-01-01 was a Monday.
  final day = DateTime.utc(_nameYear, DateTime.january, weekday);
  return (full ? DateFormat.EEEE(locale) : DateFormat.E(locale)).format(day);
}

/// A year in which 1 January is a Monday, for naming weekdays and months.
const int _nameYear = 2024;
