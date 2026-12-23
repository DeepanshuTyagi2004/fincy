const Duration _istOffset = Duration(hours: 5, minutes: 30);

/// Converts an IST wall-clock time (bank SMS time) to UTC.
DateTime istToUtc({
  required int year,
  required int month,
  required int day,
  required int hour,
  required int minute,
  required int second,
}) => DateTime.utc(year, month, day, hour, minute, second).subtract(_istOffset);

/// [utc] as an IST wall-clock time (held in a UTC [DateTime]).
DateTime istWallClock(DateTime utc) => utc.toUtc().add(_istOffset);

/// UTC bounds of an IST calendar month. [toUtc] is exclusive.
({DateTime fromUtc, DateTime toUtc}) istMonthRangeUtc(int year, int month) => (
  fromUtc: istToUtc(
    year: year,
    month: month,
    day: 1,
    hour: 0,
    minute: 0,
    second: 0,
  ),
  // Month 13 rolls over into January of the next year.
  toUtc: istToUtc(
    year: year,
    month: month + 1,
    day: 1,
    hour: 0,
    minute: 0,
    second: 0,
  ),
);
