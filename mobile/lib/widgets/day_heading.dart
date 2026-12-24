import 'package:flutter/material.dart';

import '../app/format.dart';
import '../app/theme/fincy_colors.dart';
import '../app/theme/tokens.dart';
import '../l10n/gen/app_localizations.dart';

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
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final quiet = text.bodyMedium!.copyWith(color: colors.soft);
    final label = dayLabel(
      AppLocalizations.of(context),
      Localizations.localeOf(context).toString(),
      day,
      now: now,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.s4),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              label: label,
              excludeSemantics: true,
              // One line: a long date in large type shrinks, never wraps.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(label, style: text.titleSmall),
              ),
            ),
          ),
          if (total != null) ...[
            const SizedBox(width: Space.s12),
            Text(
              total!,
              style: quiet.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
          if (actionLabel != null) ...[
            const SizedBox(width: Space.s12),
            InkWell(
              onTap: onAction,
              borderRadius: BorderRadius.circular(Radii.small),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: Space.minTarget,
                  minWidth: Space.minTarget,
                ),
                child: Center(
                  widthFactor: 1,
                  child: Text(
                    actionLabel!,
                    style: quiet.copyWith(
                      decoration: TextDecoration.underline,
                      decorationColor: colors.faint,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
