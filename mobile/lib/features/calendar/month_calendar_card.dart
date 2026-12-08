import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/format.dart';
import '../../app/mask_amounts.dart';
import '../../app/routes.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/fincy_card.dart';
import 'month_grid.dart';

/// "This month" on Home (#106): the month's name and spend on one row, then
/// a dot (the habits heatmap's size) for every day lit by what was spent that day, today ringed and days to come
/// dimmed. A tap opens the full-screen calendar on this month.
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
    final name = monthName(month, locale);
    final total = spend.values.fold(const Paise(0), (a, b) => a + b);
    final label = AmountMask.of(context)
        ? l10n.calendarCardLabelMasked(name)
        : l10n.calendarCardLabel(name, formatRupees(total));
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
                    size: AmountSize.medium,
                    alignment: AlignmentDirectional.centerEnd,
                  ),
                ),
              ],
            ),
            const SizedBox(height: Space.s8),
            MonthGrid(
              year: year,
              month: month,
              spend: spend,
              today: istNow(now),
            ),
          ],
        ),
      ),
    );
  }
}
