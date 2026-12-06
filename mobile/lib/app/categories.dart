import '../l10n/gen/app_localizations.dart';

/// The one app-wide set of spending categories, as the engine stores them
/// (lower-case keys).
const kCategories = [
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

/// The display name of an engine category; an unknown one is shown with its
/// first letter capitalised.
String categoryLabel(AppLocalizations l10n, String category) =>
    switch (category) {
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
      _ => category[0].toUpperCase() + category.substring(1),
    };
