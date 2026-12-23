import 'package:fincy_engine/fincy_engine.dart' show isCustomCategory;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'categories.dart';
import 'providers.dart';

/// Every category key, best first by how the user uses them (engine
/// `rankCategoriesByUse`). Empty during the first read, and it never shows a
/// ranking from a read that is still going (#115). Like
/// `categoryQuestionsProvider` it does not watch the ledger; it rebuilds once
/// when the ledger turns settled.
final categoryRankProvider = StreamProvider<List<String>>((ref) {
  if (ref.watch(firstReadProvider)) return Stream.value(const <String>[]);
  ref.listen(settledProvider, (prev, next) {
    if (prev?.value != true && next.value == true) ref.invalidateSelf();
  });
  return whileSettled(ref, ref.watch(engineProvider).watchCategoryRanking());
}, retry: (_, _) => null);

/// [rank] limited to the categories that exist now, then the ones it does not
/// list yet (a category made a moment ago) in default order.
List<String> orderCategories(List<String> rank) {
  final all = allCategories();
  final known = all.toSet();
  final ranked = rank.where(known.contains).toList();
  final seen = ranked.toSet();
  return [...ranked, ...all.where((c) => !seen.contains(c))];
}

/// The order every category picker lists categories in: the user's own use
/// first, the default order before any history.
final categoryOrderProvider = Provider<List<String>>((ref) {
  ref
    ..watch(customCategoriesProvider)
    ..watch(customSubcategoriesProvider);
  final rank = ref.watch(categoryRankProvider).value ?? const <String>[];
  return orderCategories(rank);
});

/// The user's own categories in [order], and the built-in ones in [order].
({List<String> custom, List<String> builtIn}) splitCustom(List<String> order) =>
    (
      custom: [
        for (final c in order)
          if (isCustomCategory(c)) c,
      ],
      builtIn: [
        for (final c in order)
          if (!isCustomCategory(c)) c,
      ],
    );

/// [order] with the user's own categories first: for a picker that is one
/// list of choices and has no room for a section of its own.
List<String> customFirst(List<String> order) {
  final parts = splitCustom(order);
  return [...parts.custom, ...parts.builtIn];
}
