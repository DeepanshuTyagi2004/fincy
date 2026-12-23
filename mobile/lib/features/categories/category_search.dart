import 'package:fincy_engine/fincy_engine.dart' show pickOf;

import '../../app/categories.dart';
import '../../app/subcategories.dart';
import '../../l10n/gen/app_localizations.dart';

/// The built-in and custom category keys whose label contains [query],
/// ignoring case, in [order] (the user's use, see `categoryOrderProvider`) or
/// in [allCategories] order. At most [limit] when given. An empty query
/// matches every category. With [subcategories], the picks whose own
/// subcategory label matches follow the categories.
List<String> matchCategories(
  AppLocalizations l10n,
  String query, {
  int? limit,
  List<String>? order,
  bool subcategories = false,
}) {
  final needle = query.trim().toLowerCase();
  bool matches(String label) => label.toLowerCase().contains(needle);
  final categories = order ?? allCategories();
  final found = [
    ...categories.where((c) => matches(categoryLabel(l10n, c))),
    if (subcategories && needle.isNotEmpty)
      for (final c in categories)
        for (final s in subcategoriesOf(c))
          if (matches(subcategoryLabel(l10n, c, s))) pickOf(c, s),
  ];
  return limit == null ? found : found.take(limit).toList();
}

/// True when a built-in or custom category is named exactly [query], ignoring
/// case: there is nothing left to create.
bool hasExactCategory(AppLocalizations l10n, String query) {
  final needle = query.trim().toLowerCase();
  return allCategories().any(
    (c) => categoryLabel(l10n, c).toLowerCase() == needle,
  );
}
