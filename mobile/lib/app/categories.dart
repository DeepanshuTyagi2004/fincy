import 'package:fincy_engine/fincy_engine.dart'
    show CustomCategory, isCustomCategory, splitPick;
import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import 'subcategories.dart';
import 'theme/category_tokens.dart';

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
  'phone_internet',
  'education',
  'personal_care',
  'fitness',
  'home_care',
  'household_help',
  'vehicle',
  'kids',
  'pets',
  'gifts',
  'donations',
  'insurance',
  'loan_emi',
  'taxes_fees',
  'cash',
  'other',
];

/// The income categories a received payment can be put in, as the engine
/// stores them (`incomeCategoryKeys`). Custom categories are spend-only.
const kIncomeCategories = [
  'salary',
  'refund',
  'interest',
  'cashback',
  'investment_returns',
  'from_people',
  'other_income',
];

/// The income categories with [guess] first when it is one of them.
List<String> incomeChoices(String? guess) => [
  if (guess != null && kIncomeCategories.contains(guess)) guess,
  for (final c in kIncomeCategories)
    if (c != guess) c,
];

/// The display name of an engine category, or of a pick with a subcategory
/// ("Transport · Auto"). An unknown or deleted subcategory reads as the plain
/// category.
String categoryLabel(AppLocalizations l10n, String pick) {
  final (:category, :subcategory) = splitPick(pick);
  final name = _mainLabel(l10n, category);
  return subcategory != null && subcategoriesOf(category).contains(subcategory)
      ? l10n.categoryWithSubcategory(
          name,
          subcategoryLabel(l10n, category, subcategory),
        )
      : name;
}

/// An unknown category is shown with its first letter capitalised.
String _mainLabel(AppLocalizations l10n, String category) => switch (category) {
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
  'phone_internet' => l10n.categoryPhoneInternet,
  'education' => l10n.categoryEducation,
  'personal_care' => l10n.categoryPersonalCare,
  'fitness' => l10n.categoryFitness,
  'home_care' => l10n.categoryHomeCare,
  'household_help' => l10n.categoryHouseholdHelp,
  'vehicle' => l10n.categoryVehicle,
  'kids' => l10n.categoryKids,
  'pets' => l10n.categoryPets,
  'gifts' => l10n.categoryGifts,
  'donations' => l10n.categoryDonations,
  'insurance' => l10n.categoryInsurance,
  'loan_emi' => l10n.categoryLoanEmi,
  'taxes_fees' => l10n.categoryTaxesFees,
  'cash' => l10n.categoryCash,
  'other' => l10n.categoryOther,
  'salary' => l10n.categorySalary,
  'refund' => l10n.categoryRefund,
  'interest' => l10n.categoryInterest,
  'cashback' => l10n.categoryCashback,
  'investment_returns' => l10n.categoryInvestmentReturns,
  'from_people' => l10n.categoryFromPeople,
  'other_income' => l10n.categoryOtherIncome,
  _ when isCustomCategory(category) =>
    CustomCategories.of(category)?.name ?? l10n.categoryOther,
  _ => category[0].toUpperCase() + category.substring(1),
};

/// The icon of an engine category or pick; an unknown one gets a plain tag.
IconData categoryIcon(String pick) => _mainIcon(splitPick(pick).category);

IconData _mainIcon(String category) => switch (category) {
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
  'phone_internet' => Icons.smartphone_outlined,
  'education' => Icons.school_outlined,
  'personal_care' => Icons.content_cut_rounded,
  'fitness' => Icons.fitness_center_outlined,
  'home_care' => Icons.handyman_outlined,
  'household_help' => Icons.cleaning_services_outlined,
  'vehicle' => Icons.car_repair_outlined,
  'kids' => Icons.child_care_outlined,
  'pets' => Icons.pets_outlined,
  'gifts' => Icons.card_giftcard_outlined,
  'donations' => Icons.favorite_border_rounded,
  'insurance' => Icons.shield_outlined,
  'loan_emi' => Icons.account_balance_outlined,
  'taxes_fees' => Icons.receipt_long_outlined,
  'cash' => Icons.local_atm_outlined,
  'salary' => Icons.payments_outlined,
  'refund' => Icons.undo_rounded,
  'interest' => Icons.percent_rounded,
  'cashback' => Icons.redeem_outlined,
  'investment_returns' => Icons.show_chart_rounded,
  'from_people' => Icons.volunteer_activism_outlined,
  'other_income' => Icons.south_west_rounded,
  _ when isCustomCategory(category) => _customIcon(category),
  _ => Icons.tag_rounded,
};

IconData _customIcon(String category) {
  final key = CustomCategories.of(category)?.icon;
  return kCategoryIcons[key] ?? Icons.tag_rounded;
}

/// The colour of a user's own category in the current theme, or null for a
/// built-in one (those keep the plain ink colour).
Color? categoryColor(BuildContext context, String category) =>
    categoryColorIn(Theme.of(context).brightness, category);

/// [categoryColor] with no `BuildContext`: the colour in [brightness].
Color? categoryColorIn(Brightness brightness, String category) {
  final custom = CustomCategories.of(splitPick(category).category);
  if (custom == null) return null;
  return CategoryPalette.of(brightness, custom.colorIndex);
}

/// Every category a payment can be put in: the built-in ones, then the
/// user's own in the order they were made. "Other" stays last of the
/// built-in ones.
List<String> allCategories() => [...kCategories, ...CustomCategories.ids];

/// The icons a user can give a category, by the key the engine stores.
const Map<String, IconData> kCategoryIcons = {
  'pets': Icons.pets_outlined,
  'child': Icons.child_care_outlined,
  'school': Icons.school_outlined,
  'gym': Icons.fitness_center_outlined,
  'sports': Icons.sports_esports_outlined,
  'music': Icons.music_note_outlined,
  'book': Icons.menu_book_outlined,
  'gift': Icons.card_giftcard_outlined,
  'cake': Icons.cake_outlined,
  'coffee': Icons.local_cafe_outlined,
  'bar': Icons.local_bar_outlined,
  'pizza': Icons.local_pizza_outlined,
  'beauty': Icons.spa_outlined,
  'clothes': Icons.checkroom_outlined,
  'phone': Icons.smartphone_outlined,
  'laptop': Icons.laptop_outlined,
  'tools': Icons.build_outlined,
  'garden': Icons.yard_outlined,
  'car': Icons.directions_car_outlined,
  'bike': Icons.two_wheeler_outlined,
  'train': Icons.train_outlined,
  'hotel': Icons.hotel_outlined,
  'medicine': Icons.medication_outlined,
  'savings': Icons.savings_outlined,
  'bank': Icons.account_balance_outlined,
  'work': Icons.work_outline_rounded,
  'family': Icons.family_restroom_outlined,
  'heart': Icons.favorite_border_rounded,
  'star': Icons.star_border_rounded,
  'celebration': Icons.celebration_outlined,
};

/// The icon a new category starts with.
const String kDefaultCategoryIcon = 'star';

/// The user's own categories, as the app last read them from the engine.
///
/// A category label, icon or colour is looked up from a key with no
/// `BuildContext` at hand in many places, so the current set is kept here.
/// `customCategoriesProvider` keeps it in step with the engine, and the
/// create, rename and delete flows update it at once.
abstract final class CustomCategories {
  static Map<String, CustomCategory> _byId = const {};

  static void replace(Iterable<CustomCategory> all) =>
      _byId = {for (final c in all) c.id: c};

  static void put(CustomCategory c) => _byId = {..._byId, c.id: c};

  static void remove(String id) => _byId = {
    for (final e in _byId.entries)
      if (e.key != id) e.key: e.value,
  };

  static CustomCategory? of(String id) => _byId[id];

  static Iterable<String> get ids => _byId.keys;

  static List<CustomCategory> get all => _byId.values.toList();

  /// The set is empty again (tests).
  static void clear() => _byId = const {};
}
