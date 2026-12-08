import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter/material.dart';

import '../../app/format.dart';
import '../../app/mask_amounts.dart';
import '../../app/providers.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/dot_matrix.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/pill.dart';

/// "This week": spend per day as dot columns, Monday to Sunday, today in
/// teal with its day label highlighted. The exact total is printed above.
class WeekCard extends StatelessWidget {
  const WeekCard({super.key, required this.week});

  final WeekSpend week;

  /// Lit rows per day: the busiest day fills the chart, any other day with
  /// spending lights at least one row, an empty day none.
  List<int> _rows() {
    final peak = week.perDay.fold<int>(0, (m, p) => p.value > m ? p.value : m);
    return [
      for (final p in week.perDay)
        p.value <= 0 ? 0 : (p.value * Sizes.dotChartRows / peak).ceil(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();

    final rows = _rows();
    final total = week.perDay.fold(const Paise(0), (a, b) => a + b);
    var peakDay = 0;
    for (var i = 1; i < week.perDay.length; i++) {
      if (week.perDay[i].value > week.perDay[peakDay].value) peakDay = i;
    }
    final summary = total.value == 0
        ? l10n.weekEmpty
        : l10n.weekSummary(
            AmountMask.of(context) ? maskedAmount : formatRupees(total),
            weekdayName(DateTime.monday + peakDay, locale, full: true),
          );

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
                    Text(
                      summary,
                      style: text.bodySmall!.copyWith(color: colors.text3),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: Space.s12),
              FincyPill(label: l10n.weekPill),
            ],
          ),
          const SizedBox(height: Space.s16),
          // One dot column group per day, centred over its own label so the
          // chart spans the card and each day lines up with its name.
          Semantics(
            label: summary,
            child: ExcludeSemantics(
              child: Row(
                children: [
                  for (var i = 0; i < week.perDay.length; i++)
                    Expanded(
                      child: Center(
                        child: DotMatrix.bars(
                          [rows[i]],
                          semanticsLabel: '',
                          cols: Sizes.weekDotCols,
                          accentIndex: i == week.todayIndex ? 0 : -1,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: Space.s8),
          Row(
            children: [
              for (var i = 0; i < week.perDay.length; i++)
                Expanded(
                  child: _DayLabel(
                    key: ValueKey('week-day-$i'),
                    label: weekdayName(DateTime.monday + i, locale),
                    today: i == week.todayIndex,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DayLabel extends StatelessWidget {
  const _DayLabel({super.key, required this.label, required this.today});

  final String label;
  final bool today;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final style = Theme.of(context).textTheme.labelSmall!.copyWith(
      color: today ? colors.surface : colors.text3,
      fontWeight: today ? FontWeight.w600 : null,
    );
    return Center(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: today ? colors.text : null,
          borderRadius: BorderRadius.circular(Radii.chip),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Sizes.dayChipHeight),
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
