import 'package:flutter/material.dart';

import '../app/format.dart';
import '../l10n/gen/app_localizations.dart';
import 'section_header.dart';

/// What a list calls the IST calendar day [day] (only its date is read):
/// "Today", "Yesterday", else "Wednesday, 9 December", with the year when it
/// is not the year of [now].
String dayLabel(
  AppLocalizations l10n,
  String locale,
  DateTime day, {
  required DateTime now,
}) {
  final today = istNow(now);
  final gap = DateTime.utc(
    today.year,
    today.month,
    today.day,
  ).difference(DateTime.utc(day.year, day.month, day.day)).inDays;
  if (gap == 0) return l10n.transactionsToday;
  if (gap == 1) return l10n.justPaidYesterday;
  final date = l10n.calendarDayTitle(
    weekdayName(
      DateTime.utc(day.year, day.month, day.day).weekday,
      locale,
      full: true,
    ),
    '${day.day}',
    monthName(day.month, locale),
  );
  return day.year == today.year ? date : l10n.dayWithYear(date, '${day.year}');
}

/// The one heading over a day's payments: [dayLabel], then the day's [total]
/// and an optional action.
class DayHeading extends StatelessWidget {
  const DayHeading({
    super.key,
    required this.day,
    required this.now,
    this.total,
    this.actionLabel,
    this.onAction,
  });

  final DateTime day;
  final DateTime now;
  final String? total;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => SectionHeader(
    title: dayLabel(
      AppLocalizations.of(context),
      Localizations.localeOf(context).toString(),
      day,
      now: now,
    ),
    total: total,
    actionLabel: actionLabel,
    onAction: onAction,
  );
}
