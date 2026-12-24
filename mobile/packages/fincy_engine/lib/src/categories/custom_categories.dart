import 'dart:math';

import 'package:drift/drift.dart';

import '../budgets/custom_budgets.dart' show replaceCustomBudgetCategory;
import '../rules/rules.dart';
import '../store/database.dart';
import 'subcategories.dart' show splitPick;

/// Id prefix of every category the user made; a built-in key never has it.
const customCategoryPrefix = 'custom:';

/// Longest name a user category may have, in characters.
const maxCategoryNameLength = 24;

/// True for a category the user made. Such a category is private: only the
/// general ones may ever be shared with the UPI registry (`DECISIONS.md` #5).
bool isCustomCategory(String category) =>
    category.startsWith(customCategoryPrefix);

/// The category to put in a registry contribution, or null when it must stay
/// on the phone (a user's own category). A subcategory never leaves the phone,
/// so a pick gives only its main category.
String? registryCategory(String pick) {
  final category = splitPick(pick).category;
  return isCustomCategory(category) ? null : category;
}

/// A category the user made.
final class CustomCategory {
  const CustomCategory({
    required this.id,
    required this.name,
    required this.icon,
    required this.colorIndex,
  });

  /// `custom:<uuid>`.
  final String id;
  final String name;

  /// A key the app maps to an icon.
  final String icon;

  /// A slot of the app's category palette.
  final int colorIndex;
}

/// Why a category change was refused.
enum CategoryProblem { empty, tooLong, duplicate, unknown }

/// A category change that was refused; [problem] says why.
final class CategoryException implements Exception {
  const CategoryException(this.problem);

  final CategoryProblem problem;

  @override
  String toString() => 'CategoryException($problem)';
}

final _whitespace = RegExp(r'\s+');

/// The stored form of a typed name: trimmed, inner whitespace collapsed.
String _clean(String raw) => raw.trim().replaceAll(_whitespace, ' ');

String _key(String name) => name.toLowerCase();

CustomCategory _of(CustomCategoryRow r) => CustomCategory(
  id: r.id,
  name: r.name,
  icon: r.icon,
  colorIndex: r.colorIndex,
);

SimpleSelectStatement<$CustomCategoriesTable, CustomCategoryRow> _ordered(
  FincyDatabase db,
) => db.select(db.customCategories)
  ..orderBy([
    (c) => OrderingTerm.asc(c.createdAt),
    // Two made in one millisecond keep their order of creation.
    (c) => OrderingTerm.asc(const CustomExpression<int>('rowid')),
  ]);

Future<List<CustomCategory>> listCustomCategories(FincyDatabase db) async => [
  for (final r in await _ordered(db).get()) _of(r),
];

Stream<List<CustomCategory>> watchCustomCategories(FincyDatabase db) =>
    _ordered(db).watch().map((rows) => [for (final r in rows) _of(r)]);

Future<CustomCategoryRow?> _row(FincyDatabase db, String id) => (db.select(
  db.customCategories,
)..where((c) => c.id.equals(id))).getSingleOrNull();

/// Checks [raw] against the rules and the names already [taken]; returns the
/// stored form.
String validCategoryName(String raw, {required Iterable<String> taken}) {
  final name = _clean(raw);
  if (name.isEmpty) throw const CategoryException(CategoryProblem.empty);
  if (name.length > maxCategoryNameLength) {
    throw const CategoryException(CategoryProblem.tooLong);
  }
  if (taken.any((t) => _key(_clean(t)) == _key(name))) {
    throw const CategoryException(CategoryProblem.duplicate);
  }
  return name;
}

/// [validCategoryName] against [reserved] and the other categories;
/// [exceptId] is the one being renamed.
Future<String> _validName(
  FincyDatabase db,
  String raw,
  Set<String> reserved, {
  String? exceptId,
}) async => validCategoryName(
  raw,
  taken: [
    ...reserved,
    for (final r in await db.select(db.customCategories).get())
      if (r.id != exceptId) r.name,
  ],
);

/// A new id for a category or subcategory the user made.
String newCustomId() {
  final random = Random.secure();
  final b = List<int>.generate(16, (_) => random.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final hex = [for (final v in b) v.toRadixString(16).padLeft(2, '0')].join();
  return '$customCategoryPrefix${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

/// Makes a category and returns it. [reserved] holds the names that are taken
/// already but not stored here (the built-in labels).
Future<CustomCategory> createCustomCategory(
  FincyDatabase db, {
  required String name,
  required String icon,
  required int colorIndex,
  Set<String> reserved = const {},
}) async {
  final clean = await _validName(db, name, reserved);
  final id = newCustomId();
  await db
      .into(db.customCategories)
      .insert(
        CustomCategoriesCompanion.insert(
          id: id,
          name: clean,
          icon: icon,
          colorIndex: colorIndex,
          createdAt: DateTime.now().toUtc(),
        ),
      );
  return CustomCategory(
    id: id,
    name: clean,
    icon: icon,
    colorIndex: colorIndex,
  );
}

/// Changes a category's name, icon and colour; its id, and so every payment
/// and budget using it, stays.
Future<void> updateCustomCategory(
  FincyDatabase db,
  String id, {
  required String name,
  required String icon,
  required int colorIndex,
  Set<String> reserved = const {},
}) async {
  if (await _row(db, id) == null) {
    throw const CategoryException(CategoryProblem.unknown);
  }
  final clean = await _validName(db, name, reserved, exceptId: id);
  await (db.update(db.customCategories)..where((c) => c.id.equals(id))).write(
    CustomCategoriesCompanion(
      name: Value(clean),
      icon: Value(icon),
      colorIndex: Value(colorIndex),
    ),
  );
}

/// Deletes a category and moves what used it to [moveTo]: the payments the
/// user put in it, the payee rules, the pattern answers and the budget (kept
/// only when [moveTo] has none); custom budgets name [moveTo] instead. Its subcategories go with it, so what moved
/// is in the plain [moveTo]. The caller reclassifies afterwards.
Future<void> deleteCustomCategory(
  FincyDatabase db,
  String id, {
  String moveTo = defaultCategory,
}) => db.transaction(() async {
  final target = moveTo.trim().toLowerCase();
  final badTarget =
      target.isEmpty ||
      target == id ||
      // A pick: what moves lands in a plain category.
      splitPick(target).subcategory != null ||
      (isCustomCategory(target) && await _row(db, target) == null);
  if (await _row(db, id) == null || badTarget) {
    throw const CategoryException(CategoryProblem.unknown);
  }
  await (db.update(
    db.userDecisions,
  )..where((d) => d.kind.equals('category') & d.value.equals(id))).write(
    UserDecisionsCompanion(
      value: Value(target),
      subcategory: const Value(null),
    ),
  );
  await (db.update(
    db.categoryRules,
  )..where((r) => r.category.equals(id))).write(
    CategoryRulesCompanion(
      category: Value(target),
      subcategory: const Value(null),
    ),
  );
  await (db.delete(
    db.customSubcategories,
  )..where((s) => s.category.equals(id))).go();
  await (db.update(db.patternCandidates)..where((p) => p.category.equals(id)))
      .write(PatternCandidatesCompanion(category: Value(target)));
  final budget = await (db.select(
    db.budgets,
  )..where((b) => b.category.equals(id))).getSingleOrNull();
  if (budget != null) {
    await (db.delete(db.budgets)..where((b) => b.category.equals(id))).go();
    // The target keeps its own limit when it has one.
    await db
        .into(db.budgets)
        .insert(
          BudgetsCompanion.insert(
            category: target,
            monthlyPaise: budget.monthlyPaise,
          ),
          mode: InsertMode.insertOrIgnore,
        );
  }
  await replaceCustomBudgetCategory(db, id, target);
  await (db.delete(db.customCategories)..where((c) => c.id.equals(id))).go();
});
