import 'dart:math' as math;

import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter/material.dart';

import '../app/format.dart';
import '../app/theme/fincy_colors.dart';
import '../app/theme/fincy_type.dart';
import '../app/theme/number_tokens.dart';
import '../app/theme/pigments.dart';
import '../app/theme/tokens.dart';
import '../l10n/gen/app_localizations.dart';

/// What one day of the grid holds: its total and, for its bar, the category of
/// its biggest payment.
typedef MonthDay = ({int paise, Pigment? pigment});

/// The month grid (`c-month` option 1): each day with its amount and a bar
/// that widens with it, today inverted, days to come quiet.
///
/// `FincyMonthGrid(month: month, today: istDay(now), days: {3: (paise: 94000,
///   pigment: Pigments.of('food'))}, onSelected: openDay)`
class FincyMonthGrid extends StatelessWidget {
  const FincyMonthGrid({
    super.key,
    required this.month,
    required this.today,
    required this.days,
    this.selected,
    this.onSelected,
    this.hideAmounts = false,
    this.semanticsLabel,
  });

  /// Any day of the month shown.
  final DateTime month;
  final DateTime today;

  /// By day of the month; a day left out spent nothing.
  final Map<int, MonthDay> days;
  final int? selected;

  /// Null leaves the grid to look at.
  final ValueChanged<int>? onSelected;

  /// Amounts are hidden app-wide: no figures, the bars stay.
  final bool hideAmounts;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final locale = Localizations.localeOf(context).toString();
    final first = DateTime.utc(month.year, month.month);
    final length = DateTime.utc(month.year, month.month + 1, 0).day;
    final lead = first.weekday - DateTime.monday;
    final now = DateTime.utc(today.year, today.month, today.day);
    final top = days.values.fold(0, (most, d) => math.max(most, d.paise));
    final weeks =
        (lead + length + DateTime.daysPerWeek - 1) ~/ DateTime.daysPerWeek;

    Widget cell(int index) {
      final number = index - lead + 1;
      if (number < 1 || number > length) return const SizedBox.shrink();
      final date = DateTime.utc(month.year, month.month, number);
      final future = date.isAfter(now);
      final isToday = date == now;
      final held = days[number];
      final paise = held?.paise ?? 0;
      final ink = isToday
          ? colors.page
          : future
          ? colors.soft
          : colors.text;
      final name = l10n.calendarDayTitle(
        weekdayName(date.weekday, locale, full: true),
        '$number',
        monthName(date.month, locale),
      );
      final tap = future || onSelected == null
          ? null
          : () => onSelected!(number);
      final radius = BorderRadius.circular(MonthGridTokens.cellRadius);
      return Semantics(
        button: tap != null,
        selected: number == selected,
        label: paise == 0 || hideAmounts
            ? name
            : l10n.chartPoint(name, formatRupees(Paise(paise))),
        excludeSemantics: true,
        onTap: tap,
        child: InkWell(
          key: ValueKey('month-day-$number'),
          onTap: tap,
          borderRadius: radius,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: isToday ? colors.text : null,
              borderRadius: radius,
              border: number == selected
                  ? Border.all(
                      color: colors.text,
                      width: MonthGridTokens.selectedBorder,
                    )
                  : null,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: MonthGridTokens.cellHeight,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: Space.s4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _fit(
                      '$number',
                      FincyType.p.copyWith(
                        color: ink,
                        fontWeight: future ? null : FontWeight.w500,
                      ),
                    ),
                    if (paise > 0 && !hideAmounts)
                      _fit(
                        formatRupeesCompact(Paise(paise)).substring(1),
                        FincyType.s.copyWith(
                          color: isToday ? colors.page : colors.soft,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    if (paise > 0) ...[
                      const SizedBox(height: Space.s4),
                      Container(
                        key: ValueKey('month-bar-$number'),
                        height: MonthGridTokens.barHeight,
                        width:
                            MonthGridTokens.barMin +
                            math.sqrt(paise / top) * MonthGridTokens.barSpan,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(
                            MonthGridTokens.barHeight,
                          ),
                          color:
                              held!.pigment
                                  ?.tones(colors.brightness, colors.page)
                                  .dye ??
                              ink,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: semanticsLabel,
      child: Column(
        children: [
          ExcludeSemantics(
            child: Row(
              children: [
                for (var d = 1; d <= DateTime.daysPerWeek; d++)
                  Expanded(
                    child: _fit(
                      weekdayName(d, locale),
                      FincyType.s.copyWith(color: colors.soft),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: Space.s8),
          for (var week = 0; week < weeks; week++)
            Padding(
              padding: const EdgeInsets.only(bottom: MonthGridTokens.gap),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var d = 0; d < DateTime.daysPerWeek; d++) ...[
                    if (d > 0) const SizedBox(width: MonthGridTokens.gap),
                    Expanded(child: cell(week * DateTime.daysPerWeek + d)),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  static Widget _fit(String text, TextStyle style) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(text, maxLines: 1, style: style),
  );
}
