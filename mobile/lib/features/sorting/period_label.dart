import '../../app/format.dart';
import '../../l10n/gen/app_localizations.dart';
import 'sorting_providers.dart' show QuestionPeriod;

/// Names [p] for the month warning: `Nov 2026` for one whole IST month,
/// `Sep–Nov 2026` or `Nov 2025–Jan 2026` for whole months, and a day span
/// (`3–20 Nov 2026`, `28 Oct–3 Nov 2026`) for anything else.
String periodLabel(AppLocalizations l10n, QuestionPeriod p) {
  final locale = l10n.localeName;
  final from = istNow(p.fromUtc);
  final to = istNow(p.toUtc);
  String month(DateTime d) => monthYear(d, locale);
  bool monthStart(DateTime d) =>
      d.day == 1 && d.hour == 0 && d.minute == 0 && d.second == 0;

  if (monthStart(from) && monthStart(to) && to.isAfter(from)) {
    // `to` is exclusive: the last month is the one before it.
    final lastMonth = DateTime.utc(to.year, to.month - 1);
    if (lastMonth.year == from.year && lastMonth.month == from.month) {
      return month(from);
    }
    if (lastMonth.year == from.year) {
      return l10n.periodRange(monthShort(from.month, locale), month(lastMonth));
    }
    return l10n.periodRange(month(from), month(lastMonth));
  }

  // `to` is exclusive: the last day is the one before it.
  final last = istNow(p.toUtc.subtract(const Duration(milliseconds: 1)));
  String dayYear(DateTime d) => l10n.periodDayMonth(d.day, month(d));
  if (last.year == from.year &&
      last.month == from.month &&
      last.day == from.day) {
    return dayYear(last);
  }
  if (last.year == from.year && last.month == from.month) {
    return l10n.periodRange('${from.day}', dayYear(last));
  }
  if (last.year == from.year) {
    final shortFrom = l10n.periodDayMonth(
      from.day,
      monthShort(from.month, locale),
    );
    return l10n.periodRange(shortFrom, dayYear(last));
  }
  return l10n.periodRange(dayYear(from), dayYear(last));
}

/// [periodLabel] of [p], joined with [also]'s when there is a second span
/// (`Aug 2026 and Nov 2026`).
String periodsLabel(
  AppLocalizations l10n,
  QuestionPeriod p,
  QuestionPeriod? also,
) => also == null
    ? periodLabel(l10n, p)
    : l10n.periodPair(periodLabel(l10n, p), periodLabel(l10n, also));
