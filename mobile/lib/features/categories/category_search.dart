import '../../app/categories.dart';
import '../../l10n/gen/app_localizations.dart';

/// The built-in and custom category keys whose label contains [query],
/// ignoring case, in [order] (the user's use, see `categoryOrderProvider`) or
/// in [allCategories] order. At most [limit] when given. An empty query
/// matches every category.
List<String> matchCategories(
  AppLocalizations l10n,
  String query, {
  int? limit,
  List<String>? order,
}) {
  final needle = query.trim().toLowerCase();
  final found = (order ?? allCategories()).where(
    (c) => categoryLabel(l10n, c).toLowerCase().contains(needle),
  );
  return (limit == null ? found : found.take(limit)).toList();
}

/// True when a built-in or custom category is named exactly [query], ignoring
/// case: there is nothing left to create.
bool hasExactCategory(AppLocalizations l10n, String query) {
  final needle = query.trim().toLowerCase();
  return allCategories().any(
    (c) => categoryLabel(l10n, c).toLowerCase() == needle,
  );
}
