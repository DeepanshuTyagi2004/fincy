import 'package:drift/drift.dart';

import '../classify/merchants.dart' show incomeCategoryKeys;
import '../store/database.dart';
import 'custom_categories.dart';

/// Built-in subcategory keys by spending category, in display order.
const Map<String, List<String>> subcategoryKeys = {
  'food': ['delivery', 'restaurant', 'cafe', 'snacks'],
  'groceries': ['quick_delivery', 'fruit_veg', 'dairy', 'meat_fish'],
  'transport': [
    'auto',
    'cab',
    'bike_taxi',
    'metro',
    'bus',
    'train',
    'parking_toll',
    'rental',
  ],
  'fuel': ['petrol', 'diesel', 'cng', 'ev_charging'],
  'shopping': ['clothes', 'electronics', 'home', 'jewellery', 'online'],
  'rent': ['house', 'pg_hostel', 'maintenance', 'deposit'],
  'utilities': ['electricity', 'water', 'gas'],
  'subscriptions': ['video', 'music', 'apps', 'news'],
  'entertainment': ['movies', 'games', 'events', 'outings'],
  'travel': ['flights', 'hotels', 'train', 'bus', 'tours'],
  'health': ['doctor', 'medicine', 'tests', 'hospital'],
  'investments': ['mutual_funds', 'stocks', 'gold', 'deposits'],
  'phone_internet': ['mobile', 'broadband', 'tv'],
  'education': ['fees', 'courses', 'books'],
  'personal_care': ['salon', 'spa', 'cosmetics'],
  'fitness': ['gym', 'sports', 'yoga'],
  'home_care': ['repairs', 'furniture', 'appliances'],
  'household_help': ['maid', 'cook', 'laundry'],
  'vehicle': ['service', 'wash', 'parts'],
  'kids': ['school', 'toys', 'childcare'],
  'pets': ['food', 'vet', 'grooming'],
  'insurance': ['health', 'life', 'vehicle'],
  'loan_emi': ['home', 'vehicle', 'personal', 'card'],
  'taxes_fees': ['income_tax', 'bank_charges', 'fines'],
};

/// A category and, optionally, one subcategory of it as one string,
/// `transport/auto`: how a choice travels between screens. It is never stored.
String pickOf(String category, String? subcategory) =>
    subcategory == null ? category : '$category/$subcategory';

/// The inverse of [pickOf].
({String category, String? subcategory}) splitPick(String pick) {
  final slash = pick.indexOf('/');
  return slash < 0
      ? (category: pick, subcategory: null)
      : (
          category: pick.substring(0, slash),
          subcategory: pick.substring(slash + 1),
        );
}

/// [splitPick] for a pick from outside the engine: trimmed and lower-cased.
/// Throws [ArgumentError] for an empty part, and for a subcategory of an
/// income category (only spending has them).
({String category, String? subcategory}) readPick(String raw) {
  final (:category, :subcategory) = splitPick(raw.trim().toLowerCase());
  final main = category.trim();
  final sub = subcategory?.trim();
  if (main.isEmpty ||
      sub != null && (sub.isEmpty || incomeCategoryKeys.contains(main))) {
    throw ArgumentError.value(raw, 'category', 'not a category');
  }
  return (category: main, subcategory: sub);
}

/// A subcategory the user made, under [category].
final class CustomSubcategory {
  const CustomSubcategory({
    required this.id,
    required this.category,
    required this.name,
  });

  /// `custom:<uuid>`.
  final String id;
  final String category;
  final String name;
}

CustomSubcategory _of(CustomSubcategoryRow r) =>
    CustomSubcategory(id: r.id, category: r.category, name: r.name);

SimpleSelectStatement<$CustomSubcategoriesTable, CustomSubcategoryRow> _ordered(
  FincyDatabase db,
) => db.select(db.customSubcategories)
  ..orderBy([
    (s) => OrderingTerm.asc(s.createdAt),
    // Two made in one millisecond keep their order of creation.
    (s) => OrderingTerm.asc(const CustomExpression<int>('rowid')),
  ]);

Future<List<CustomSubcategory>> listCustomSubcategories(
  FincyDatabase db,
) async => [for (final r in await _ordered(db).get()) _of(r)];

Stream<List<CustomSubcategory>> watchCustomSubcategories(FincyDatabase db) =>
    _ordered(db).watch().map((rows) => [for (final r in rows) _of(r)]);

Future<CustomSubcategoryRow> _existing(FincyDatabase db, String id) async {
  final row = await (db.select(
    db.customSubcategories,
  )..where((s) => s.id.equals(id))).getSingleOrNull();
  if (row == null) throw const CategoryException(CategoryProblem.unknown);
  return row;
}

/// [raw] checked like a category name, unique within [category].
Future<String> _validSubcategoryName(
  FincyDatabase db,
  String category,
  String raw,
  Set<String> reserved, {
  String? exceptId,
}) async {
  final siblings = await (db.select(
    db.customSubcategories,
  )..where((s) => s.category.equals(category))).get();
  return validCategoryName(
    raw,
    taken: [
      ...reserved,
      for (final s in siblings)
        if (s.id != exceptId) s.name,
    ],
  );
}

/// Makes a subcategory of the spending category [category] and returns it.
/// [reserved] holds the names taken already but not stored here (the built-in
/// labels of that category).
Future<CustomSubcategory> createCustomSubcategory(
  FincyDatabase db, {
  required String category,
  required String name,
  Set<String> reserved = const {},
}) async {
  if (incomeCategoryKeys.contains(category) ||
      isCustomCategory(category) &&
          !(await listCustomCategories(db)).any((c) => c.id == category)) {
    throw const CategoryException(CategoryProblem.unknown);
  }
  final made = CustomSubcategory(
    id: newCustomId(),
    category: category,
    name: await _validSubcategoryName(db, category, name, reserved),
  );
  await db
      .into(db.customSubcategories)
      .insert(
        CustomSubcategoriesCompanion.insert(
          id: made.id,
          category: made.category,
          name: made.name,
          createdAt: DateTime.now().toUtc(),
        ),
      );
  return made;
}

Future<void> renameCustomSubcategory(
  FincyDatabase db,
  String id, {
  required String name,
  Set<String> reserved = const {},
}) async {
  final row = await _existing(db, id);
  final clean = await _validSubcategoryName(
    db,
    row.category,
    name,
    reserved,
    exceptId: id,
  );
  await (db.update(db.customSubcategories)..where((s) => s.id.equals(id)))
      .write(CustomSubcategoriesCompanion(name: Value(clean)));
}

/// Deletes a subcategory; the payments and rules that used it stay in the
/// plain category. The caller reclassifies afterwards.
Future<void> deleteCustomSubcategory(FincyDatabase db, String id) =>
    db.transaction(() async {
      await _existing(db, id);
      await (db.update(db.userDecisions)
            ..where((d) => d.subcategory.equals(id)))
          .write(const UserDecisionsCompanion(subcategory: Value(null)));
      await (db.update(db.categoryRules)
            ..where((r) => r.subcategory.equals(id)))
          .write(const CategoryRulesCompanion(subcategory: Value(null)));
      await (db.delete(
        db.customSubcategories,
      )..where((s) => s.id.equals(id))).go();
    });
