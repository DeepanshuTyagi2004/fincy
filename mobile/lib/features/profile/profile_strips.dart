import 'package:fincy_engine/fincy_engine.dart';

import '../../app/format.dart';
import '../../l10n/gen/app_localizations.dart';
import 'ledger_insights.dart';

/// The line on the member card: how this month stands against the budget,
/// or, with no budget set, a sentence for the money personality. Worked out on
/// the phone from the ledger.
String moodLine(
  AppLocalizations l10n, {
  required List<LedgerEntry> entries,
  required int budget,
  required DateTime now,
  required MoneyPersonality personality,
}) {
  if (budget > 0) {
    final left = budget - monthSpend(entries, now);
    final amount = formatRupees(Paise(left.abs()));
    if (left == 0) return l10n.profileMoodSpent;
    return left > 0
        ? l10n.profileMoodUnder(amount)
        : l10n.profileMoodOver(amount);
  }
  return switch (personality) {
    MoneyPersonality.gettingStarted => l10n.profileMoodStarting,
    MoneyPersonality.steadySaver => l10n.profileMoodSaver,
    MoneyPersonality.balanced => l10n.profileMoodBalanced,
    MoneyPersonality.tightMonth => l10n.profileMoodTight,
    MoneyPersonality.overspender => l10n.profileMoodOver2,
  };
}
