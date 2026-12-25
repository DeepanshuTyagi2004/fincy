import 'package:fincy_engine/fincy_engine.dart' show pickOf;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/categories.dart';
import '../../app/providers.dart';
import '../../app/subcategories.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_chip.dart';
import 'subcategory_box.dart';

/// The choices inside [category], in its [SubcategoryBox]: "Just {category}",
/// each subcategory and "+ Add". [current], a category or a pick, is selected when it is one of
/// them. [onPick] gets the pick. With [oneRow] they scroll sideways instead of
/// wrapping, for a page that has to keep its height (Add expense's keypad).
class SubcategoryChips extends ConsumerWidget {
  const SubcategoryChips({
    super.key,
    required this.category,
    required this.current,
    required this.onPick,
    required this.onAdd,
    this.oneRow = false,
  });

  final String category;
  final String? current;
  final ValueChanged<String> onPick;
  final VoidCallback onAdd;
  final bool oneRow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(customSubcategoriesProvider);
    final l10n = AppLocalizations.of(context);
    Widget chip(Key key, String label, bool selected, VoidCallback onTap) =>
        FincyChip(
          key: key,
          label: label,
          category: category,
          selected: selected,
          single: true,
          onTap: onTap,
        );
    final chips = [
      chip(
        ValueKey('sub-just-$category'),
        l10n.subcategoryJust(categoryLabel(l10n, category)),
        current == category,
        () => onPick(category),
      ),
      for (final sub in subcategoriesOf(category))
        chip(
          ValueKey('sub-$category-$sub'),
          subcategoryLabel(l10n, category, sub),
          current == pickOf(category, sub),
          () => onPick(pickOf(category, sub)),
        ),
      FincyChip(
        key: ValueKey('sub-add-$category'),
        label: l10n.subcategoryAdd,
        onTap: onAdd,
      ),
    ];
    return SubcategoryBox(
      category: category,
      child: oneRow
          ? SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(spacing: Space.s8, children: chips),
            )
          : Wrap(spacing: Space.s8, children: chips),
    );
  }
}
