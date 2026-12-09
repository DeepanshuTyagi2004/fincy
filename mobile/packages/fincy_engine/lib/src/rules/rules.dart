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

final _whitespace = RegExp(r'\s+');

/// The one normalisation for stored patterns and lookup keys.
String _normalize(String raw) =>
    raw.trim().toLowerCase().replaceAll(_whitespace, ' ');

String normalizeRulePattern(String raw) {
  final pattern = _normalize(raw);
  if (pattern.isEmpty) throw ArgumentError.value(raw, 'pattern', 'empty');
  return pattern;
}

/// Resolves a transaction to a category from the stored rules. A UPI id match
/// wins over a payee name match.
final class RuleResolver {
  RuleResolver(Iterable<CategoryRule> rules)
    : _byPattern = {for (final r in rules) r.pattern: r.category};

  final Map<String, String> _byPattern;

  /// The rule's category, or null when no rule matches.
  String? ruleCategoryOf({String? upiId, String? counterparty}) =>
      _byPattern[upiId == null ? null : _normalize(upiId)] ??
      _byPattern[counterparty == null ? null : _normalize(counterparty)];

  String categoryOf({String? upiId, String? counterparty}) =>
      ruleCategoryOf(upiId: upiId, counterparty: counterparty) ??
      defaultCategory;

  /// The one category rule every screen uses: the stored class, else a rule
  /// on the payee, else [defaultCategory].
  String categoryOfRow(TxnRow txn, ClassRow? cls) =>
      cls?.category ??
      categoryOf(upiId: txn.upiId, counterparty: txn.counterparty);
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
  final cat = category.trim().toLowerCase();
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
