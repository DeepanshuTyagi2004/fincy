import '../../l10n/gen/app_localizations.dart';

/// The categories a budget can target, as the engine stores them
/// (lower-case).
const budgetCategories = [
  'food',
  'groceries',
  'transport',
  'shopping',
  'bills',
  'entertainment',
  'health',
  'other',
];

/// The display name of an engine category; an unknown one is shown with its
/// first letter capitalised.
String budgetCategoryLabel(AppLocalizations l10n, String category) =>
    switch (category) {
      'food' => l10n.budgetCategoryFood,
      'groceries' => l10n.budgetCategoryGroceries,
      'transport' => l10n.budgetCategoryTransport,
      'shopping' => l10n.budgetCategoryShopping,
      'bills' => l10n.budgetCategoryBills,
      'entertainment' => l10n.budgetCategoryEntertainment,
      'health' => l10n.budgetCategoryHealth,
      'other' => l10n.budgetCategoryOther,
      _ => category[0].toUpperCase() + category.substring(1),
    };
