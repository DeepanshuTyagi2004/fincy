import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../app/format.dart';
import '../../app/mask_amounts.dart';
import '../../app/routes.dart';
import '../../app/theme/calendar_tokens.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/habits_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/fincy_card.dart';
import '../insights/habits_page.dart' show heatLevel, heatLevelColors;

/// "This month" on Home (#117, design M2): the month's name and spend, then
/// one row per Monday-first week: its date span, seven dots (the habits
/// heatmap's size and levels, today ringed, days to come dimmed) and the
/// week's total. A pill names the busiest day. A tap opens the full-screen
/// calendar on this month.
class MonthCalendarCard extends StatelessWidget {
  const MonthCalendarCard({
    super.key,
    required this.year,
    required this.month,
    required this.spend,
    required this.now,
  });

  final int year;
  final int month;

  /// Spend by day number of the month.
  final Map<int, Paise> spend;

  /// The current instant (UTC), for which day is today.
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final masked = AmountMask.of(context);
    final name = monthName(month, locale);
    final total = spend.values.fold(const Paise(0), (a, b) => a + b);

    final lead = DateTime.utc(year, month).weekday - DateTime.monday;
    final length = DateTime.utc(year, month + 1, 0).day;
    final weeks =
        (lead + length + DateTime.daysPerWeek - 1) ~/ DateTime.daysPerWeek;
    final ist = istNow(now);
    final today = DateTime.utc(ist.year, ist.month, ist.day);

    // Busiest day: the earliest of equal days; none when nothing was spent.
    var busiest = 0;
    var peak = const Paise(0);
    for (var day = 1; day <= length; day++) {
      final amount = spend[day] ?? const Paise(0);
      if (amount.value > peak.value) {
        busiest = day;
        peak = amount;
      }
    }
    final spent = busiest > 0;
    final busiestDate = spent
        ? l10n.calendarBusiestDate(
            weekdayName(DateTime.utc(year, month, busiest).weekday, locale),
            '$busiest',
            monthShort(month, locale),
          )
        : '';

    // The month total reads like the Home hero's for the same number: rupees
    // and paise (#121). The week rows below stay in whole rupees.
    final totalText = formatRupees(total, paise: true);
    final label = masked
        ? l10n.calendarCardLabelMasked(name)
        : spent
        ? l10n.calendarCardLabelBusiest(
            name,
            totalText,
            busiestDate,
            formatRupees(peak),
          )
        : l10n.calendarCardLabel(name, totalText);

    final levels = heatLevelColors(context.fincyColors);
    final dayColors = {
      for (var day = 1; day <= length; day++)
        day: levels[heatLevel(spend[day] ?? const Paise(0), peak)],
    };

    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: FincyCard(
        padding: FincyCard.inset,
        onTap: () => context.push(Routes.calendarOf(year, month)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Both loose, so each takes only the width it needs (the name up
            // to 2/5 of the row, the total up to 3/5) and the ends sit on the
            // card's inner edges. An Expanded total would split the row in
            // half with the name and stop short of the right edge.
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  flex: 2,
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                const SizedBox(width: Space.s8),
                Flexible(
                  flex: 3,
                  child: AmountText(
                    total,
                    paise: true,
                    size: AmountSize.medium,
                    alignment: AlignmentDirectional.centerEnd,
                  ),
                ),
              ],
            ),
            const SizedBox(height: Space.s8),
            ExcludeSemantics(
              child: Column(
                children: [
                  _WeekdayHeader(locale: locale),
                  const SizedBox(height: CalendarTokens.headerGap),
                  for (var w = 0; w < weeks; w++)
                    _WeekRow(
                      first: w * DateTime.daysPerWeek - lead + 1,
                      length: length,
                      year: year,
                      month: month,
                      today: today,
                      spend: spend,
                      dayColors: dayColors,
                    ),
                ],
              ),
            ),
            if (spent) ...[
              const SizedBox(height: Space.s12),
              _BusiestPill(
                text: masked
                    ? l10n.calendarBusiestDayMasked(busiestDate)
                    : l10n.calendarBusiestDay(busiestDate, formatRupees(peak)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// M T W T F S S, over the seven dot columns.
class _WeekdayHeader extends StatelessWidget {
  const _WeekdayHeader({required this.locale});

  final String locale;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(
      context,
    ).textTheme.labelSmall!.copyWith(color: context.fincyColors.text3);
    return Row(
      children: [
        const SizedBox(width: CalendarTokens.weekLabelWidth),
        for (var d = 1; d <= DateTime.daysPerWeek; d++)
          Expanded(
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                // 2024-01-01 was a Monday.
                child: Text(
                  DateFormat.EEEEE(locale).format(DateTime.utc(2024, 1, d)),
                  style: style,
                ),
              ),
            ),
          ),
        const SizedBox(width: CalendarTokens.weekTotalWidth),
      ],
    );
  }
}

/// One calendar week: date span, seven dots, total.
class _WeekRow extends StatelessWidget {
  const _WeekRow({
    required this.first,
    required this.length,
    required this.year,
    required this.month,
    required this.today,
    required this.spend,
    required this.dayColors,
  });

  /// Day number of the week's Monday; zero or less before the 1st.
  final int first;
  final int length;
  final int year;
  final int month;
  final DateTime today;
  final Map<int, Paise> spend;
  final Map<int, Color> dayColors;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final start = first < 1 ? 1 : first;
    final last = first + DateTime.daysPerWeek - 1;
    final end = last > length ? length : last;
    final started = !DateTime.utc(year, month, start).isAfter(today);
    var total = const Paise(0);
    for (var day = start; day <= end; day++) {
      total += spend[day] ?? const Paise(0);
    }
    final span = start == end
        ? '$start'
        : l10n.calendarWeekSpan('$start', '$end');

    return Row(
      children: [
        SizedBox(
          width: CalendarTokens.weekLabelWidth,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              span,
              style: text.labelMedium!.copyWith(color: colors.text2),
            ),
          ),
        ),
        for (var i = 0; i < DateTime.daysPerWeek; i++)
          Expanded(child: _dot(colors, first + i)),
        SizedBox(
          width: CalendarTokens.weekTotalWidth,
          child: started
              ? AmountText(
                  total,
                  size: AmountSize.small,
                  alignment: AlignmentDirectional.centerEnd,
                )
              : Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: Text(
                    '–',
                    style: text.labelMedium!.copyWith(color: colors.text3),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _dot(FincyColors colors, int day) {
    // No dot outside the month, but the same height, so rows stay level.
    if (day < 1 || day > length) {
      return const SizedBox(height: HabitsTokens.heatDotMax);
    }
    final color = dayColors[day]!;
    final date = DateTime.utc(year, month, day);
    return Center(
      child: ConstrainedBox(
        // The habits heatmap's dot: at most heatDotMax wide with a heatGap
        // on each side.
        constraints: const BoxConstraints(maxWidth: HabitsTokens.heatDotMax),
        child: Padding(
          padding: const EdgeInsets.all(HabitsTokens.heatGap),
          child: AspectRatio(
            aspectRatio: 1,
            child: DecoratedBox(
              key: ValueKey('cal-dot-$day'),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: date.isAfter(today)
                    ? color.withValues(
                        alpha: color.a * CalendarTokens.futureAlpha,
                      )
                    : color,
                border: date == today
                    ? Border.all(
                        color: colors.text,
                        width: CalendarTokens.ringWidth,
                      )
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The habits "Peak" pill (a selected card with an accent dot) for the day
/// with the most spending.
class _BusiestPill extends StatelessWidget {
  const _BusiestPill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return FincyCard(
      key: const ValueKey('cal-busiest'),
      padding: const EdgeInsets.symmetric(
        horizontal: Space.s16,
        vertical: Space.s12,
      ),
      selected: true,
      child: Row(
        children: [
          SizedBox.square(
            dimension: HabitsTokens.peakDot,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: context.fincyColors.accent,
              ),
            ),
          ),
          const SizedBox(width: Space.s12),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}
