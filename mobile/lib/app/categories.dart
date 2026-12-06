import 'package:flutter/widgets.dart';

import '../l10n/gen/app_localizations.dart';

/// The app-wide category set (also the registry's general categories), as
/// lower-case keys in display order.
const kCategories = <String>[
  'food',
  'groceries',
  'transport',
  'fuel',
  'shopping',
  'rent',
  'utilities',
  'subscriptions',
  'entertainment',
  'travel',
  'personal_transfer',
  'other',
];

/// The label of a category [key]; an unknown key is shown as it is.
String categoryLabel(BuildContext context, String key) {
  final l10n = AppLocalizations.of(context);
  return switch (key) {
    'food' => l10n.categoryFood,
    'groceries' => l10n.categoryGroceries,
    'transport' => l10n.categoryTransport,
    'fuel' => l10n.categoryFuel,
    'shopping' => l10n.categoryShopping,
    'rent' => l10n.categoryRent,
    'utilities' => l10n.categoryUtilities,
    'subscriptions' => l10n.categorySubscriptions,
    'entertainment' => l10n.categoryEntertainment,
    'travel' => l10n.categoryTravel,
    'personal_transfer' => l10n.categoryPersonalTransfer,
    'other' => l10n.categoryOther,
    _ => key,
  };
}
