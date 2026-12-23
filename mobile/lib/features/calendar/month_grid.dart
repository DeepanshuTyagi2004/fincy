import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter/material.dart';

import '../../app/format.dart';
import '../../app/mask_amounts.dart';
import '../../app/theme/calendar_tokens.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/habits_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../insights/habits_page.dart' show heatLevel, heatLevelColors;

/// One month as a Monday-first grid of days (#106). Each day is a dot lit in
/// the five heat levels of the habits heatmap by its share of the month's
/// busiest day. Today is ringed and days still to come are dimmed.
///
/// Compact (the Home card): square cells with only the dot. Detailed (the
/// full-screen page): each cell also has the date and a compact amount, scaled
/// down to fit so a narrow screen or a large text size never overflows, and a
/// tap on a day calls [onDayTap].
class MonthGrid extends StatelessWidget {
  const MonthGrid({
    super.key,
    required this.year,
    required this.month,
    required this.spend,
    required this.today,
    this.detailed = false,
    this.selectedDay,
    this.onDayTap,
  });

  final int year;
  final int month;

  /// Spend by day number; a missing day is nothing spent.
  final Map<int, Paise> spend;

  /// Today on the IST wall clock (`istNow()`).
  final DateTime today;
  final bool detailed;
  final int? selectedDay;
  final ValueChanged<int>? onDayTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).toString();
    final lead = DateTime.utc(year, month).weekday - DateTime.monday;
    final length = DateTime.utc(year, month + 1, 0).day;
    final weeks =
        (lead + length + DateTime.daysPerWeek - 1) ~/ DateTime.daysPerWeek;
    final peak = spend.values.fold(
      const Paise(0),
      (a, b) => a.value > b.value ? a : b,
    );
    final levels = heatLevelColors(colors);
    final todayDate = DateTime.utc(today.year, today.month, today.day);

    Widget cell(int index) {
      final day = index - lead + 1;
      if (day < 1 || day > length) {
        return detailed
            ? const AspectRatio(
                aspectRatio: CalendarTokens.pageCellAspect,
                child: SizedBox.shrink(),
              )
            : const SizedBox(height: HabitsTokens.heatDotMax);
      }
      final date = DateTime.utc(year, month, day);
      final amount = spend[day] ?? const Paise(0);
      return _DayCell(
        day: day,
        amount: amount,
        color: levels[heatLevel(amount, peak)],
        isToday: date == todayDate,
        future: date.isAfter(todayDate),
        selected: day == selectedDay,
        detailed: detailed,
        label: _spoken(context, date, amount, date.isAfter(todayDate)),
        onTap: onDayTap,
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: Row(
            children: [
              for (var d = 0; d < DateTime.daysPerWeek; d++)
                Expanded(
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        weekdayName(d + 1, locale),
                        style: text.labelSmall!.copyWith(color: colors.text3),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: CalendarTokens.headerGap),
        for (var w = 0; w < weeks; w++)
          Row(
            children: [
              for (var d = 0; d < DateTime.daysPerWeek; d++)
                Expanded(child: cell(w * DateTime.daysPerWeek + d)),
            ],
          ),
      ],
    );
  }

  String _spoken(
    BuildContext context,
    DateTime date,
    Paise amount,
    bool future,
  ) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final name = l10n.calendarDayTitle(
      weekdayName(date.weekday, locale, full: true),
      '${date.day}',
      monthName(date.month, locale),
    );
    // A day still to come has nothing to say about spending.
    if (AmountMask.of(context) || (future && amount.value == 0)) {
      return l10n.calendarDayHidden(name);
    }
    return amount.value == 0
        ? l10n.calendarDayNone(name)
        : l10n.calendarDaySpent(name, formatRupees(amount));
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.amount,
    required this.color,
    required this.isToday,
    required this.future,
    required this.selected,
    required this.detailed,
    required this.label,
    required this.onTap,
  });

  final int day;
  final Paise amount;
  final Color color;
  final bool isToday;
  final bool future;
  final bool selected;
  final bool detailed;
  final String label;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final dotColor = future
        ? color.withValues(alpha: color.a * CalendarTokens.futureAlpha)
        : color;
    Widget dot() => DecoratedBox(
      key: ValueKey('cal-dot-$day'),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: dotColor,
        border: isToday
            ? Border.all(color: colors.text, width: CalendarTokens.ringWidth)
            : null,
      ),
    );

    if (!detailed) {
      // Same dot as the habits heatmap: at most heatDotMax wide with a
      // heatGap on each side, so the Home card stays small.
      return ExcludeSemantics(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: HabitsTokens.heatDotMax,
            ),
            child: Padding(
              padding: const EdgeInsets.all(HabitsTokens.heatGap),
              child: AspectRatio(aspectRatio: 1, child: dot()),
            ),
          ),
        ),
      );
    }

    final text = Theme.of(context).textTheme;
    final masked = AmountMask.of(context);
    final tone = future
        ? colors.text3.withValues(alpha: CalendarTokens.futureAlpha)
        : colors.text2;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: onTap == null ? null : () => onTap!(day),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap == null ? null : () => onTap!(day),
        child: AspectRatio(
          aspectRatio: CalendarTokens.pageCellAspect,
          child: Padding(
            padding: const EdgeInsets.all(CalendarTokens.pageCellPad),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(Radii.small),
                // A soft accent wash marks the chosen day; no outline.
                color: selected ? colors.accentSoft : null,
              ),
              child: LayoutBuilder(
                builder: (context, box) => Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SizedBox(
                      width: box.maxWidth,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$day',
                            key: ValueKey('cal-date-$day'),
                            style: text.labelMedium!.copyWith(
                              color: isToday ? colors.text : tone,
                              fontWeight: isToday ? FontWeight.w600 : null,
                            ),
                          ),
                          const SizedBox(height: Space.s4),
                          SizedBox.square(
                            dimension:
                                box.maxWidth * CalendarTokens.pageDotShare,
                            child: dot(),
                          ),
                          const SizedBox(height: Space.s4),
                          Text(
                            amount.value == 0 || masked
                                ? ''
                                : formatRupeesCompact(amount),
                            key: ValueKey('cal-amount-$day'),
                            maxLines: 1,
                            style: text.labelSmall!.copyWith(color: tone),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
