import 'package:flutter/material.dart';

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
  'health',
  'investments',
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
      'health' => l10n.categoryHealth,
      'investments' => l10n.categoryInvestments,
      'other' => l10n.categoryOther,
      _ => category[0].toUpperCase() + category.substring(1),
    };

/// The icon of an engine category; an unknown one gets a plain tag.
IconData categoryIcon(String category) => switch (category) {
  'food' => Icons.restaurant_rounded,
  'groceries' => Icons.shopping_cart_outlined,
  'transport' => Icons.directions_car_outlined,
  'fuel' => Icons.local_gas_station_outlined,
  'shopping' => Icons.shopping_bag_outlined,
  'rent' => Icons.home_outlined,
  'utilities' => Icons.bolt_rounded,
  'subscriptions' => Icons.autorenew_rounded,
  'entertainment' => Icons.movie_outlined,
  'travel' => Icons.flight_outlined,
  'personal_transfer' => Icons.people_outline_rounded,
  'health' => Icons.local_hospital_outlined,
  'investments' => Icons.trending_up_rounded,
  _ => Icons.tag_rounded,
};
