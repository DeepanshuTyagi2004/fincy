import 'package:drift/drift.dart';

import '../store/database.dart';

/// Category used when no rule matches.
const defaultCategory = 'other';

/// A user correction: a payee or UPI id always maps to [category].
final class CategoryRule {
  const CategoryRule({
    required this.pattern,
    required this.category,
    required this.source,
  });

  /// Lower-cased UPI id or payee name.
  final String pattern;
  final String category;

  /// `you` for rules the user made.
  final String source;
}

String normalizeRulePattern(String raw) {
  final pattern = raw.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  if (pattern.isEmpty) throw ArgumentError.value(raw, 'pattern', 'empty');
  return pattern;
}

/// Resolves a transaction to a category from the stored rules. A UPI id match
/// wins over a payee name match.
final class RuleResolver {
  RuleResolver(Iterable<CategoryRule> rules)
    : _byPattern = {for (final r in rules) r.pattern: r.category};

  final Map<String, String> _byPattern;

  String categoryOf({String? upiId, String? counterparty}) =>
      _byPattern[upiId?.toLowerCase()] ??
      _byPattern[counterparty?.toLowerCase()] ??
      defaultCategory;
}

Future<List<CategoryRule>> listRules(FincyDatabase db) async {
  final rows = await (db.select(
    db.categoryRules,
  )..orderBy([(r) => OrderingTerm.asc(r.pattern)])).get();
  return [
    for (final r in rows)
      CategoryRule(pattern: r.pattern, category: r.category, source: r.source),
  ];
}

Future<void> upsertRule(
  FincyDatabase db,
  String pattern,
  String category,
) async {
  final cat = category.trim();
  if (cat.isEmpty) throw ArgumentError.value(category, 'category', 'empty');
  await db
      .into(db.categoryRules)
      .insert(
        CategoryRulesCompanion.insert(
          pattern: normalizeRulePattern(pattern),
          category: cat,
          source: 'you',
        ),
        mode: InsertMode.insertOrReplace,
      );
}

Future<void> removeRule(FincyDatabase db, String pattern) => (db.delete(
  db.categoryRules,
)..where((r) => r.pattern.equals(normalizeRulePattern(pattern)))).go();

Future<RuleResolver> loadResolver(FincyDatabase db) async =>
    RuleResolver(await listRules(db));
