import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter/material.dart';

import '../../app/format.dart';
import '../../app/mask_amounts.dart';
import '../../app/providers.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../app/theme/txn_tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/fincy_card.dart';

/// "This week" (#100, `docs/design/home/week-graph-a.html`): the week's total
/// and a "vs last week" chip, then one two-dot-wide column per day lit in
/// proportion to its spend with the amount above it, a dashed average line,
/// the day pill below (today in white), days still to come dimmed and
/// unlabelled, and the biggest day in teal with a glowing top dot.
class WeekCard extends StatelessWidget {
  const WeekCard({super.key, required this.week});

  final WeekSpend week;

  /// Height of the dot area: the rows plus the gaps between them.
  static const double _dotsHeight =
      TxnTokens.weekRows * TxnTokens.weekDot +
      (TxnTokens.weekRows - 1) * TxnTokens.weekDotGap;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final masked = AmountMask.of(context);
    String money(Paise p) => masked ? maskedAmount : formatRupees(p);

    final perDay = week.perDay;
    final today = week.todayIndex;
    final total = perDay.fold(const Paise(0), (a, b) => a + b);
    var peakDay = 0;
    for (var i = 1; i < perDay.length; i++) {
      if (perDay[i].value > perDay[peakDay].value) peakDay = i;
    }
    final peak = perDay[peakDay].value;
    final average = Paise(total.value ~/ (today + 1));
    final dayName = weekdayName(DateTime.monday + peakDay, locale, full: true);
    final payees = week.peakPayees;
    final caption = total.value == 0
        ? l10n.weekEmpty
        : payees.isEmpty
        ? l10n.weekPeak(dayName)
        : l10n.weekPeakWith(
            dayName,
            payees.length == 1
                ? payees.first
                : l10n.weekPayeesTwo(payees.first, payees.last),
          );
    final spoken = masked
        ? l10n.amountHiddenLabel
        : [
            for (var i = 0; i <= today; i++)
              _spokenDay(
                l10n,
                weekdayName(DateTime.monday + i, locale, full: true),
                perDay[i],
                i == today,
              ),
          ].join(', ');

    return FincyCard(
      padding: FincyCard.inset,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(l10n.weekTitle, style: text.titleLarge),
                    ),
                    const SizedBox(height: Space.s4),
                    AmountText(
                      total,
                      size: AmountSize.large,
                      alignment: AlignmentDirectional.centerStart,
                    ),
                  ],
                ),
              ),
              Flexible(
                child: _VsLastWeek(total: total, lastWeek: week.lastWeekSoFar),
              ),
            ],
          ),
          const SizedBox(height: Space.s16),
          Semantics(
            image: true,
            label: spoken,
            child: ExcludeSemantics(
              child: Stack(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: TxnTokens.weekTopInset),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (var i = 0; i < perDay.length; i++)
                          Expanded(
                            child: _DayColumn(
                              index: i,
                              label: i > today || masked
                                  ? ''
                                  : formatRupeesCompact(perDay[i]),
                              lit: perDay[i].value <= 0
                                  ? 0
                                  : (perDay[i].value *
                                            TxnTokens.weekRows /
                                            peak)
                                        .round()
                                        .clamp(1, TxnTokens.weekRows),
                              future: i > today,
                              biggest: peak > 0 && i == peakDay,
                              isToday: i == today,
                              dayLabel: weekdayName(
                                DateTime.monday + i,
                                locale,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (average.value > 0)
                    Positioned(
                      left: 0,
                      right: 0,
                      top:
                          TxnTokens.weekTopInset +
                          TxnTokens.weekLabelHeight +
                          TxnTokens.weekLabelGap +
                          _dotsHeight -
                          (average.value / peak * _dotsHeight),
                      child: IgnorePointer(
                        child: Row(
                          children: [
                            Expanded(
                              child: CustomPaint(
                                painter: _DashedLine(colors.rgLine),
                              ),
                            ),
                            const SizedBox(width: Space.s8),
                            Text(
                              l10n.weekAverage(money(average)),
                              style: text.labelSmall!.copyWith(
                                color: colors.text3,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: Space.s16),
          Text(caption, style: text.bodySmall!.copyWith(color: colors.text2)),
        ],
      ),
    );
  }

  String _spokenDay(
    AppLocalizations l10n,
    String day,
    Paise spent,
    bool isToday,
  ) {
    final amount = formatRupees(spent);
    return spent.value == 0
        ? (isToday ? l10n.weekDayTodayNone(day) : l10n.weekDayNone(day))
        : (isToday
              ? l10n.weekDayTodaySpent(day, amount)
              : l10n.weekDaySpent(day, amount));
  }
}

/// One day: amount, two dot columns, day pill.
class _DayColumn extends StatelessWidget {
  const _DayColumn({
    required this.index,
    required this.label,
    required this.lit,
    required this.future,
    required this.biggest,
    required this.isToday,
    required this.dayLabel,
  });

  final int index;
  final String label;
  final int lit;
  final bool future;
  final bool biggest;
  final bool isToday;
  final String dayLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final on = biggest
        ? colors.accent
        : colors.accent.withValues(alpha: TxnTokens.weekLitAlpha);
    final off = future
        ? colors.dmOff.withValues(alpha: TxnTokens.weekFutureAlpha)
        : colors.dmOff;
    Widget dot(int row, int col) {
      final isLit = row < lit;
      final topDot = biggest && row == lit - 1;
      return DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isLit ? on : off,
          boxShadow: topDot
              ? [
                  BoxShadow(
                    color: colors.accent.withValues(
                      alpha: TxnTokens.weekGlowAlpha,
                    ),
                    blurRadius: TxnTokens.weekGlowBlur,
                  ),
                ]
              : null,
        ),
        child: const SizedBox.square(dimension: TxnTokens.weekDot),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: TxnTokens.weekLabelHeight,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              key: ValueKey('week-amount-$index'),
              style: text.labelSmall!.copyWith(
                color: biggest ? colors.accent : colors.text2,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
        const SizedBox(height: TxnTokens.weekLabelGap),
        for (var row = TxnTokens.weekRows - 1; row >= 0; row--) ...[
          Row(
            key: ValueKey('week-dots-$index-$row'),
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var col = 0; col < TxnTokens.weekCols; col++) ...[
                if (col > 0) const SizedBox(width: TxnTokens.weekDotGap),
                dot(row, col),
              ],
            ],
          ),
          if (row > 0) const SizedBox(height: TxnTokens.weekDotGap),
        ],
        const SizedBox(height: TxnTokens.weekPillGap),
        _DayLabel(
          key: ValueKey('week-day-$index'),
          label: dayLabel,
          today: isToday,
          future: future,
        ),
      ],
    );
  }
}

/// The "−18% vs last week" chip. Hidden when last week has nothing to compare.
class _VsLastWeek extends StatelessWidget {
  const _VsLastWeek({required this.total, required this.lastWeek});

  final Paise total;
  final Paise lastWeek;

  @override
  Widget build(BuildContext context) {
    if (lastWeek.value <= 0) return const SizedBox.shrink();
    final colors = context.fincyColors;
    final l10n = AppLocalizations.of(context);
    final change = ((total.value - lastWeek.value) * 100 / lastWeek.value)
        .round();
    final (label, tone) = switch (change) {
      < 0 => (l10n.weekVsLess(-change), colors.txn.received),
      > 0 => (l10n.weekVsMore(change), colors.txn.check),
      _ => (l10n.weekVsSame, colors.text2),
    };
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: Space.s12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: tone.withValues(alpha: TxnTokens.chipAlpha),
          borderRadius: BorderRadius.circular(Radii.pill),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Space.s12,
            vertical: Space.s8,
          ),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelMedium!.copyWith(
              color: tone,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class _DayLabel extends StatelessWidget {
  const _DayLabel({
    super.key,
    required this.label,
    required this.today,
    required this.future,
  });

  final String label;
  final bool today;
  final bool future;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final style = Theme.of(context).textTheme.labelSmall!.copyWith(
      color: today
          ? colors.surface
          : future
          ? colors.text3.withValues(alpha: TxnTokens.weekFutureAlpha)
          : colors.text2,
      fontWeight: today ? FontWeight.w600 : null,
    );
    return Center(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: today ? colors.text : null,
          borderRadius: BorderRadius.circular(Radii.pill),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: TxnTokens.weekPillHeight,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.s8),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label, style: style),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A horizontal dashed line, the week's average.
class _DashedLine extends CustomPainter {
  const _DashedLine(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    var x = 0.0;
    while (x < size.width) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x + TxnTokens.weekAvgDash, 0),
        paint,
      );
      x += TxnTokens.weekAvgDash + TxnTokens.weekAvgGap;
    }
  }

  @override
  bool shouldRepaint(_DashedLine old) => old.color != color;
}
