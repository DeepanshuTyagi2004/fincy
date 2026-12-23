import 'package:fincy_engine/fincy_engine.dart';

import '../l10n/gen/app_localizations.dart';

/// The subcategories of [category]: the built-in ones, then the user's own in
/// the order they were made.
List<String> subcategoriesOf(String category) => [
  ...?subcategoryKeys[category],
  for (final s in CustomSubcategories.all)
    if (s.category == category) s.id,
];

/// The display name of [subcategory] under [category]. A key repeats under
/// different categories with a different name, so both are needed.
String subcategoryLabel(
  AppLocalizations l10n,
  String category,
  String subcategory,
) => switch (pickOf(category, subcategory)) {
  'food/delivery' => l10n.subFoodDelivery,
  'food/restaurant' => l10n.subFoodRestaurant,
  'food/cafe' => l10n.subFoodCafe,
  'food/snacks' => l10n.subFoodSnacks,
  'groceries/quick_delivery' => l10n.subGroceriesQuickDelivery,
  'groceries/fruit_veg' => l10n.subGroceriesFruitVeg,
  'groceries/dairy' => l10n.subGroceriesDairy,
  'groceries/meat_fish' => l10n.subGroceriesMeatFish,
  'transport/auto' => l10n.subTransportAuto,
  'transport/cab' => l10n.subTransportCab,
  'transport/bike_taxi' => l10n.subTransportBikeTaxi,
  'transport/metro' => l10n.subTransportMetro,
  'transport/bus' => l10n.subTransportBus,
  'transport/train' => l10n.subTransportTrain,
  'transport/parking_toll' => l10n.subTransportParkingToll,
  'transport/rental' => l10n.subTransportRental,
  'fuel/petrol' => l10n.subFuelPetrol,
  'fuel/diesel' => l10n.subFuelDiesel,
  'fuel/cng' => l10n.subFuelCng,
  'fuel/ev_charging' => l10n.subFuelEvCharging,
  'shopping/clothes' => l10n.subShoppingClothes,
  'shopping/electronics' => l10n.subShoppingElectronics,
  'shopping/home' => l10n.subShoppingHome,
  'shopping/jewellery' => l10n.subShoppingJewellery,
  'shopping/online' => l10n.subShoppingOnline,
  'rent/house' => l10n.subRentHouse,
  'rent/pg_hostel' => l10n.subRentPgHostel,
  'rent/maintenance' => l10n.subRentMaintenance,
  'rent/deposit' => l10n.subRentDeposit,
  'utilities/electricity' => l10n.subUtilitiesElectricity,
  'utilities/water' => l10n.subUtilitiesWater,
  'utilities/gas' => l10n.subUtilitiesGas,
  'subscriptions/video' => l10n.subSubscriptionsVideo,
  'subscriptions/music' => l10n.subSubscriptionsMusic,
  'subscriptions/apps' => l10n.subSubscriptionsApps,
  'subscriptions/news' => l10n.subSubscriptionsNews,
  'entertainment/movies' => l10n.subEntertainmentMovies,
  'entertainment/games' => l10n.subEntertainmentGames,
  'entertainment/events' => l10n.subEntertainmentEvents,
  'entertainment/outings' => l10n.subEntertainmentOutings,
  'travel/flights' => l10n.subTravelFlights,
  'travel/hotels' => l10n.subTravelHotels,
  'travel/train' => l10n.subTravelTrain,
  'travel/bus' => l10n.subTravelBus,
  'travel/tours' => l10n.subTravelTours,
  'health/doctor' => l10n.subHealthDoctor,
  'health/medicine' => l10n.subHealthMedicine,
  'health/tests' => l10n.subHealthTests,
  'health/hospital' => l10n.subHealthHospital,
  'investments/mutual_funds' => l10n.subInvestmentsMutualFunds,
  'investments/stocks' => l10n.subInvestmentsStocks,
  'investments/gold' => l10n.subInvestmentsGold,
  'investments/deposits' => l10n.subInvestmentsDeposits,
  'phone_internet/mobile' => l10n.subPhoneInternetMobile,
  'phone_internet/broadband' => l10n.subPhoneInternetBroadband,
  'phone_internet/tv' => l10n.subPhoneInternetTv,
  'education/fees' => l10n.subEducationFees,
  'education/courses' => l10n.subEducationCourses,
  'education/books' => l10n.subEducationBooks,
  'personal_care/salon' => l10n.subPersonalCareSalon,
  'personal_care/spa' => l10n.subPersonalCareSpa,
  'personal_care/cosmetics' => l10n.subPersonalCareCosmetics,
  'fitness/gym' => l10n.subFitnessGym,
  'fitness/sports' => l10n.subFitnessSports,
  'fitness/yoga' => l10n.subFitnessYoga,
  'home_care/repairs' => l10n.subHomeCareRepairs,
  'home_care/furniture' => l10n.subHomeCareFurniture,
  'home_care/appliances' => l10n.subHomeCareAppliances,
  'household_help/maid' => l10n.subHouseholdHelpMaid,
  'household_help/cook' => l10n.subHouseholdHelpCook,
  'household_help/laundry' => l10n.subHouseholdHelpLaundry,
  'vehicle/service' => l10n.subVehicleService,
  'vehicle/wash' => l10n.subVehicleWash,
  'vehicle/parts' => l10n.subVehicleParts,
  'kids/school' => l10n.subKidsSchool,
  'kids/toys' => l10n.subKidsToys,
  'kids/childcare' => l10n.subKidsChildcare,
  'pets/food' => l10n.subPetsFood,
  'pets/vet' => l10n.subPetsVet,
  'pets/grooming' => l10n.subPetsGrooming,
  'insurance/health' => l10n.subInsuranceHealth,
  'insurance/life' => l10n.subInsuranceLife,
  'insurance/vehicle' => l10n.subInsuranceVehicle,
  'loan_emi/home' => l10n.subLoanEmiHome,
  'loan_emi/vehicle' => l10n.subLoanEmiVehicle,
  'loan_emi/personal' => l10n.subLoanEmiPersonal,
  'loan_emi/card' => l10n.subLoanEmiCard,
  'taxes_fees/income_tax' => l10n.subTaxesFeesIncomeTax,
  'taxes_fees/bank_charges' => l10n.subTaxesFeesBankCharges,
  'taxes_fees/fines' => l10n.subTaxesFeesFines,
  _ => CustomSubcategories.of(subcategory)?.name ?? l10n.categoryOther,
};

/// The subcategory a payment shows, or null: it has none, or the one it has is
/// of another category or a deleted own one. Lists, the filter, the breakdown
/// and the export all read it here, so they agree.
extension ShownSubcategory on LedgerEntry {
  String? get shownSubcategory {
    final sub = subcategory;
    return sub != null && subcategoriesOf(category).contains(sub) ? sub : null;
  }
}

/// The user's own subcategories, as the app last read them from the engine,
/// kept in step like `CustomCategories`.
abstract final class CustomSubcategories {
  static Map<String, CustomSubcategory> _byId = const {};

  static void replace(Iterable<CustomSubcategory> all) =>
      _byId = {for (final s in all) s.id: s};

  static void put(CustomSubcategory s) => _byId = {..._byId, s.id: s};

  static void remove(String id) => _byId = {
    for (final e in _byId.entries)
      if (e.key != id) e.key: e.value,
  };

  static CustomSubcategory? of(String id) => _byId[id];

  static Iterable<CustomSubcategory> get all => _byId.values;

  /// The set is empty again (tests).
  static void clear() => _byId = const {};
}
