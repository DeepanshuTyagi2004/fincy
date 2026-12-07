import 'package:fincy_engine/fincy_engine.dart';

import '../../l10n/gen/app_localizations.dart';

/// The short name of the pattern behind [patternId] for a "Matches your ..."
/// line, or null when the id names no known kind. An id starts with the kind's
/// name (`rides:...`).
String? patternName(AppLocalizations l10n, String patternId) {
  final kind = PatternKind.values
      .where((k) => k.name == patternId.split(':').first)
      .firstOrNull;
  return switch (kind) {
    PatternKind.rides => l10n.patternNameRides,
    PatternKind.regularPayee => l10n.patternNameRegularPayee,
    PatternKind.recurring => l10n.patternNameRecurring,
    PatternKind.foodDelivery => l10n.patternNameFoodDelivery,
    PatternKind.quickCommerce => l10n.patternNameQuickCommerce,
    PatternKind.dayParts => l10n.patternNameDayParts,
    null => null,
  };
}
