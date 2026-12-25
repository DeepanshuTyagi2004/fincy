import 'package:fincy_engine/fincy_engine.dart';

import '../../app/format.dart';
import '../../l10n/gen/app_localizations.dart';

/// A habit's "mostly" window: the busiest hour and the two after it.
const _peakWindowHours = 3;

/// `perWeekX10` is orders a week times ten.
const _tenths = 10;
const _weekdays = {1, 2, 3, 4, 5};
const _weekend = {6, 7};
const _everyDay = {1, 2, 3, 4, 5, 6, 7};
const _noon = 12;
const _evening = 17;

/// The name of the pattern, for its card and the "Matches your ..." line:
/// "Weekday morning rides", "Recurring payments".
String patternTitle(AppLocalizations l10n, PatternCandidate c) =>
    switch (c.kind) {
      PatternKind.rides => l10n.patternTitleRides(
        _dayName(c.rule),
        _partOfDay(c.rule?.startHour ?? 0),
      ),
      PatternKind.regularPayee => switch (_payee(c.rule)) {
        final payee? => l10n.patternTitleRegularPayeeNamed(payee),
        null => l10n.patternTitleRegularPayee,
      },
      PatternKind.recurring => switch (_payee(c.rule)) {
        final payee? => l10n.patternTitleRecurringNamed(payee),
        null => l10n.patternTitleRecurring,
      },
      PatternKind.foodDelivery => l10n.patternTitleFoodDelivery,
      PatternKind.quickCommerce => l10n.patternTitleQuickCommerce,
      PatternKind.dayParts => l10n.patternTitleDayParts,
    };

/// The question the pattern's sheet leads with.
String patternQuestion(AppLocalizations l10n, PatternCandidate c) =>
    switch (c.kind) {
      PatternKind.rides => l10n.patternAskRides,
      PatternKind.regularPayee => l10n.patternAskRegularPayee,
      PatternKind.recurring => l10n.patternAskRecurring,
      PatternKind.foodDelivery => l10n.patternAskFood,
      PatternKind.quickCommerce => l10n.patternAskQuick,
      PatternKind.dayParts => l10n.patternAskDayParts,
    };

/// What Fincy saw, in plain words, e.g. "75 payments · usually ₹80-150 ·
/// 8-10am". Hours are IST on the 12-hour clock; money is exact paise.
String patternFacts(AppLocalizations l10n, PatternCandidate c) {
  final f = c.facts;
  int fact(String key) => f[key] ?? 0;
  final range = _range(fact('minPaise'), fact('maxPaise'));
  final orders = _ordersPerWeek(f);
  final unit = fact('perWeekX10') == _tenths ? 'one' : 'other';
  return switch (c.kind) {
    // An answered pattern stays listed when its last payment goes.
    PatternKind.rides ||
    PatternKind.regularPayee ||
    PatternKind.recurring when fact('count') == 0 => l10n.patternFactsNone,
    PatternKind.rides || PatternKind.regularPayee => l10n.patternFactsPayments(
      fact('count'),
      range,
      formatHourRange(fact('startHour'), fact('endHour')),
    ),
    PatternKind.recurring => l10n.patternFactsRecurring(fact('count'), range),
    PatternKind.foodDelivery => l10n.patternFactsFood(
      orders,
      unit,
      formatHourRange(fact('peakHour'), fact('peakHour') + _peakWindowHours),
    ),
    PatternKind.quickCommerce => l10n.patternFactsQuick(
      orders,
      unit,
      formatRupees(Paise(fact('medianPaise'))),
    ),
    PatternKind.dayParts => _dayPartsFacts(l10n, f),
  };
}

/// The readouts of a question card as (label, value): "Count" 75, "Typical"
/// ₹80-150 ("Amount" ₹250 when every payment was the same) and "Window"
/// 8-10am. A recurring payment has no window; kinds that are not about
/// payments have no readouts.
List<(String, String)> patternReadouts(
  AppLocalizations l10n,
  PatternCandidate c,
) {
  final f = c.facts;
  int fact(String key) => f[key] ?? 0;
  final amount = (
    fact('minPaise') == fact('maxPaise')
        ? l10n.patternReadAmount
        : l10n.patternReadTypical,
    _range(fact('minPaise'), fact('maxPaise')),
  );
  final count = (l10n.patternReadCount, '${fact('count')}');
  return switch (c.kind) {
    PatternKind.rides || PatternKind.regularPayee => [
      count,
      amount,
      (
        l10n.patternReadWindow,
        formatHourRange(fact('startHour'), fact('endHour')),
      ),
    ],
    PatternKind.recurring => [count, amount],
    _ => const [],
  };
}

/// The big number of a habit tile: how many payments, orders a week, or the
/// biggest day part's share.
String patternFigure(PatternCandidate c) {
  final f = c.facts;
  return switch (c.kind) {
    PatternKind.rides ||
    PatternKind.regularPayee ||
    PatternKind.recurring => '${f['count'] ?? 0}',
    PatternKind.foodDelivery || PatternKind.quickCommerce => _ordersPerWeek(f),
    PatternKind.dayParts => '${f['${_topPart(f)}Pct'] ?? 0}%',
  };
}

/// Orders a week, from tenths: "4" or "2.5".
String _ordersPerWeek(Map<String, int> f) {
  final perWeek = f['perWeekX10'] ?? 0;
  return perWeek % _tenths == 0
      ? '${perWeek ~/ _tenths}'
      : '${perWeek ~/ _tenths}.${perWeek % _tenths}';
}

/// Who the pattern is about: the payee as the bank wrote it, else its
/// matching key. Null for a pattern about no one in particular.
String? _payee(PatternRule? rule) {
  final name = rule?.payeeName ?? rule?.payeeKey;
  return name == null || name.trim().isEmpty ? null : name.trim();
}

String _partOfDay(int hour) => hour < _noon
    ? 'morning'
    : hour < _evening
    ? 'afternoon'
    : 'evening';

String _dayName(PatternRule? rule) {
  final days = rule?.weekdays;
  if (days == null) return 'other';
  if (days.length == _weekdays.length && days.containsAll(_weekdays)) {
    return 'weekday';
  }
  if (days.length == _weekend.length && days.containsAll(_weekend)) {
    return 'weekend';
  }
  return days.length == _everyDay.length ? 'daily' : 'other';
}

/// "₹80-150": the rupee sign once, like the design's example. One amount
/// (min equals max) is just "₹250".
String _range(int minPaise, int maxPaise) => minPaise == maxPaise
    ? formatRupees(Paise(minPaise))
    : '${formatRupees(Paise(minPaise))}-'
          '${formatRupees(Paise(maxPaise)).replaceFirst('₹', '')}';

/// The day part with the biggest share of spending, first one on a tie.
String _topPart(Map<String, int> f) {
  const parts = ['morning', 'afternoon', 'evening', 'night'];
  var top = parts.first;
  for (final part in parts) {
    if ((f['${part}Pct'] ?? 0) > (f['${top}Pct'] ?? 0)) top = part;
  }
  return top;
}

String _dayPartsFacts(AppLocalizations l10n, Map<String, int> f) {
  final top = _topPart(f);
  return l10n.patternFactsDayParts(
    top,
    f['${top}Pct'] ?? 0,
    f['weekendPct'] ?? 0,
  );
}
