import 'package:fincy_engine/fincy_engine.dart';

import '../../app/format.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../app/routes.dart';
import '../transaction/pattern_label.dart';
import 'compare_periods.dart';
import 'insights_providers.dart';

/// One habit card (#120): a dot-digit [figure], and a sentence that says what
/// it counts. The same list feeds "Your patterns", View all and Your habits.
final class HabitCard {
  const HabitCard({
    required this.key,
    required this.figure,
    required this.facts,
    required this.route,
    this.name,
    this.isAmount = false,
  });

  /// A habit pattern: its own figure and facts; it opens the payments the
  /// detector counted (#130).
  factory HabitCard.pattern(PatternCandidate c) => HabitCard(
    key: 'pattern-${c.id}',
    figure: patternFigure(c),
    facts: (l10n, _) => patternFacts(l10n, c),
    name: (l10n, _) => patternTitle(l10n, c),
    route: (l10n) => Routes.transactionsFiltered(
      ids: c.txnIds,
      title: patternTitle(l10n, c),
    ),
  );

  /// Stable key, so a card keeps its state as the list changes.
  final String key;

  /// What the dots draw: digits, comma, full stop or percent only.
  final String figure;

  /// The sentence under the figure, for this locale.
  final String Function(AppLocalizations l10n, String locale) facts;

  /// What a screen reader calls the card; the [facts] sentence when null.
  final String Function(AppLocalizations l10n, String locale)? name;

  /// The list of payments the card was worked out from (#130).
  final String Function(AppLocalizations l10n) route;

  /// True for a rupee figure, which hides while amounts are hidden.
  final bool isAmount;
}

/// The habit patterns, then the facts Your habits worked out, each only when
/// there is something to say. A fact opens the spend of the habits window
/// ([heatmapRange] of [now]) it was worked out from, so the list sums to it.
List<HabitCard> habitCardsOf(
  List<PatternCandidate> patterns,
  HabitsData? data,
  DateTime now,
) {
  final range = heatmapRange(now);
  final day = data?.biggestDay;
  final median = data?.medianPayment;
  final people = data?.peoplePercent;
  return [
    for (final c in patterns)
      if (c.status == PatternStatus.insight) HabitCard.pattern(c),
    if (day != null)
      HabitCard(
        key: 'habit-biggest-day',
        figure: '${day.percent}%',
        facts: (l10n, locale) => l10n.habitFactsBiggestDay(
          weekdayName(day.weekday, locale, full: true),
        ),
        route: (_) => periodListRoute(range, weekday: day.weekday),
      ),
    if (median != null)
      HabitCard(
        key: 'habit-median',
        figure: formatRupees(median, paise: false).replaceFirst('₹', ''),
        facts: (l10n, _) => l10n.habitFactsMedian,
        route: (_) => periodListRoute(range),
        isAmount: true,
      ),
    if (people != null)
      HabitCard(
        key: 'habit-people',
        figure: '$people%',
        facts: (l10n, _) => l10n.habitFactsPeople,
        route: (_) => periodListRoute(
          range,
          insight: const InsightFilters(payeeKind: PayeeKind.person),
        ),
      ),
  ];
}
