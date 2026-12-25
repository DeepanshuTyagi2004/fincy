import 'package:fincy_engine/fincy_engine.dart' show splitPick;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/categories.dart';
import '../../app/category_order.dart';
import '../../app/subcategories.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/sorting_tokens.dart';
import '../../app/theme/control_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/reveal.dart';
import '../../widgets/control_tap.dart';
import '../../widgets/drawer_wrap.dart';
import '../../widgets/fincy_chip.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/list_row.dart';
import '../../widgets/search_field.dart';
import 'category_editor.dart';
import 'category_search.dart';
import 'subcategory_chips.dart';
import 'subcategory_editor.dart';

/// The search box of a category picker (key `cat-search`).
class CategorySearchField extends StatelessWidget {
  const CategorySearchField({
    super.key,
    required this.onChanged,
    this.canCreate = true,
  });

  final ValueChanged<String> onChanged;

  /// False where only the listed categories can be picked.
  final bool canCreate;

  @override
  Widget build(BuildContext context) => FincySearchField(
    fieldKey: const ValueKey('cat-search'),
    hint: canCreate
        ? AppLocalizations.of(context).categorySearchHint
        : AppLocalizations.of(context).categorySearchOnly,
    onChanged: onChanged,
  );
}

/// The one category of a picker whose subcategories are open, shared by its
/// [CustomCategoryPills] and [CategoryRows], which must be under it. Starts on
/// the category of [current], a category or a pick.
class OpenCategory extends StatefulWidget {
  const OpenCategory({super.key, required this.current, required this.child});

  final String? current;
  final Widget child;

  @override
  State<OpenCategory> createState() => _OpenCategoryState();
}

class _OpenCategoryState extends State<OpenCategory> {
  late final _open = ValueNotifier(_categoryOf(widget.current));

  @override
  void dispose() {
    _open.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _OpenScope(notifier: _open, child: widget.child);
}

class _OpenScope extends InheritedNotifier<ValueNotifier<String?>> {
  const _OpenScope({required super.notifier, required super.child});

  static ValueNotifier<String?> of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_OpenScope>()!.notifier!;
}

/// The user's own categories as one row of pills that scrolls sideways, under
/// a small label, in the order of their use. Shown under the search field,
/// only with no [query] (a search lists customs among its results) and only
/// when the user has made one. [current], a category or a pick, is selected.
/// With [subcategories], a category that has some opens its chips under the
/// pills instead of being picked.
class CustomCategoryPills extends ConsumerWidget {
  const CustomCategoryPills({
    super.key,
    required this.current,
    required this.onPick,
    this.query = '',
    this.subcategories = true,
  });

  final String? current;
  final String query;
  final bool subcategories;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = _OpenScope.of(context);
    final custom = splitCustom(ref.watch(categoryOrderProvider)).custom;
    // The one that is open reads as the chosen one.
    final selected = open.value ?? _categoryOf(current);
    final opened = subcategories && custom.contains(open.value)
        ? open.value
        : null;
    final hidden = query.trim().isNotEmpty || custom.isEmpty;
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final pills = Padding(
      padding: const EdgeInsets.only(bottom: Space.s12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.categoryYours,
              style: text.labelLarge!.copyWith(color: colors.text2),
            ),
          ),
          const SizedBox(height: Space.s8),
          SingleChildScrollView(
            key: const ValueKey('cat-pills'),
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final c in custom) ...[
                  _Pill(
                    key: ValueKey('cat-pill-$c'),
                    category: c,
                    selected: c == selected,
                    expanded: subcategories && _hasSubcategories(c)
                        ? c == opened
                        : null,
                    onTap: () => subcategories && _hasSubcategories(c)
                        ? open.value = c == open.value ? null : c
                        : onPick(c),
                  ),
                  if (c != custom.last) const SizedBox(width: Space.s8),
                ],
              ],
            ),
          ),
          Reveal(
            child: opened != null && _hasSubcategories(opened)
                ? SubcategoryChips(
                    category: opened,
                    current: current,
                    onPick: onPick,
                    onAdd: () => addSubcategory(context, opened, onPick),
                  )
                : null,
          ),
        ],
      ),
    );
    return Reveal(child: hidden ? null : pills);
  }
}

String? _categoryOf(String? pick) =>
    pick == null ? null : splitPick(pick).category;

bool _hasSubcategories(String category) => subcategoriesOf(category).isNotEmpty;

class _Pill extends StatelessWidget {
  const _Pill({
    super.key,
    required this.category,
    required this.selected,
    required this.expanded,
    required this.onTap,
  });

  final String category;
  final bool selected;

  /// Whether its subcategory chips are open; null when it has none.
  final bool? expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final label = categoryLabel(AppLocalizations.of(context), category);
    return Semantics(
      button: true,
      selected: selected,
      expanded: expanded,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: FincyCard(
        radius: Radii.pill,
        selected: selected,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Space.minTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.s16),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  categoryIcon(category),
                  size: SortingTokens.chipIcon,
                  // Own categories always carry their colour.
                  color: categoryColor(context, category) ?? colors.text2,
                ),
                const SizedBox(width: Space.s8),
                Text(label, style: Theme.of(context).textTheme.labelLarge),
                if (expanded != null) ...[
                  const SizedBox(width: Space.s4),
                  Icon(
                    expanded! ? Icons.expand_less : Icons.expand_more,
                    size: SortingTokens.chipIcon,
                    color: colors.text3,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A grid with one tile per category matching [query] in the order of the
/// user's own use, [current] (a category or a pick) ringed and [guess] first
/// among [choices]. With no query the user's own categories are left out:
/// [CustomCategoryPills] shows them above. A query with no exact match offers
/// to create it; with no query the last tile is "New category". With [choices]
/// only those categories are listed (a received payment's income categories):
/// the user's own are spend-only, so nothing is created.
///
/// With [subcategories], a category that has some opens its chips under its
/// line of tiles instead of being picked (one at a time, the current one to
/// start with), and a query also lists the matching subcategories.
class CategoryRows extends ConsumerStatefulWidget {
  const CategoryRows({
    super.key,
    required this.current,
    required this.onPick,
    this.guess,
    this.query = '',
    this.choices,
    this.subcategories = true,
    this.markGuess = true,
    this.chips = false,
  });

  /// Chips in place of the grid, for the search-first sheet: a [guess] with
  /// no subcategories is left to the card above, and "New category" to the foot below.
  final bool chips;

  /// Whether the [guess] tile says so; off where a card above offers it.
  final bool markGuess;

  final String? current;
  final String? guess;
  final String query;
  final List<String>? choices;
  final bool subcategories;
  final ValueChanged<String> onPick;

  @override
  ConsumerState<CategoryRows> createState() => _CategoryRowsState();
}

/// Makes a category and picks it.
Future<void> createAndPick(
  BuildContext context,
  ValueChanged<String> onPick, {
  String? initialName,
}) async {
  final reduced = MediaQuery.disableAnimationsOf(context);
  final made = await showCategoryEditor(context, initialName: initialName);
  if (made == null || !context.mounted) return;
  // The pick may start a card flying: not behind a sheet still closing.
  await sheetClosed(reduced: reduced);
  if (context.mounted) onPick(made.id);
}

class _CategoryRowsState extends ConsumerState<CategoryRows> {
  Future<void> _create(String? initialName) =>
      createAndPick(context, widget.onPick, initialName: initialName);

  /// The chips of the category that is open.
  Widget _opened(String category) => SubcategoryChips(
    category: category,
    current: widget.current,
    onPick: widget.onPick,
    onAdd: () => addSubcategory(context, category, widget.onPick),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final name = widget.query.trim();
    final guess = widget.guess;
    final open = _OpenScope.of(context);
    // The one that is open reads as the chosen one.
    final current = open.value ?? _categoryOf(widget.current);
    final order = ref.watch(categoryOrderProvider);
    final fixed = widget.choices;
    String? note(String category) =>
        widget.markGuess && category == guess ? l10n.categoryFincysGuess : null;
    final expands = widget.subcategories && fixed == null;
    final shown = fixed != null
        ? matchCategories(l10n, name, order: fixed)
        : name.isEmpty
        ? splitCustom(order).builtIn
        : matchCategories(l10n, name, order: order, subcategories: expands);

    final tiles = <(String?, Widget)>[
      for (final category in shown)
        if (expands && _hasSubcategories(category))
          (
            category,
            _Tile(
              key: ValueKey('cat-$category'),
              category: category,
              label: categoryLabel(l10n, category),
              note: note(category),
              selected: category == current,
              expanded: category == open.value,
              onTap: () =>
                  open.value = category == open.value ? null : category,
            ),
          )
        else
          (
            null,
            _Tile(
              key: ValueKey('cat-$category'),
              category: category,
              label: categoryLabel(l10n, category),
              note: note(category),
              selected:
                  category ==
                  (splitPick(category).subcategory == null
                      ? current
                      : widget.current),
              onTap: () => widget.onPick(category),
            ),
          ),
      if (fixed == null && name.isEmpty)
        (
          null,
          _Tile(
            key: const ValueKey('cat-new'),
            label: l10n.categoryNew,
            onTap: () => _create(null),
          ),
        ),
    ];

    final createRow =
        fixed == null && name.isNotEmpty && !hasExactCategory(l10n, name)
        ? ListRow(
            key: const ValueKey('cat-create'),
            icon: Icons.add_rounded,
            title: l10n.categoryCreateFromSearch(name),
            onTap: () => _create(name),
          )
        : null;
    if (widget.chips) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DrawerWrap(
            spacing: Space.s8,
            items: [
              for (final category in shown)
                if (name.isNotEmpty ||
                    category != guess ||
                    expands && _hasSubcategories(category))
                  if (expands && _hasSubcategories(category))
                    (
                      item: FincyChip(
                        key: ValueKey('cat-$category'),
                        category: category,
                        label: categoryLabel(l10n, category),
                        single: true,
                        selected: category == current,
                        expanded: category == open.value,
                        onTap: () => open.value = category == open.value
                            ? null
                            : category,
                      ),
                      drawer: category == open.value ? _opened(category) : null,
                    )
                  else
                    (
                      item: FincyChip(
                        key: ValueKey('cat-$category'),
                        category: category,
                        label: categoryLabel(l10n, category),
                        single: true,
                        selected: category == current,
                        onTap: () => widget.onPick(category),
                      ),
                      drawer: null,
                    ),
            ],
          ),
          Reveal(child: createRow),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, box) {
            // Fewer, wider tiles as the text grows, so a word stays whole.
            final cell = MediaQuery.textScalerOf(context).scale(1) * _cell;
            final columns = (box.maxWidth / cell).floor().clamp(
              1,
              fixed == null ? 3 : 2,
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Space.s8,
              children: [
                for (var i = 0; i < tiles.length; i += columns) ...[
                  // One line of tiles and, under it, what it has open.
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: Space.s8,
                          children: [
                            for (var j = i; j < i + columns; j++)
                              Expanded(
                                child: j < tiles.length
                                    ? tiles[j].$2
                                    : const SizedBox.shrink(),
                              ),
                          ],
                        ),
                      ),
                      Reveal(
                        child: [
                          for (final (category, _)
                              in tiles.skip(i).take(columns))
                            if (category != null && category == open.value)
                              _opened(category),
                        ].firstOrNull,
                      ),
                    ],
                  ),
                ],
              ],
            );
          },
        ),
        Reveal(
          child:
              createRow ??
              (fixed != null && shown.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(Space.s16),
                      child: Text(
                        l10n.categoryChoicesNoMatch(name),
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    )
                  : null),
        ),
      ],
    );
  }
}

/// The least width of a tile at text scale 1: three across a 360 dp sheet.
const _cell = 96.0;

/// One category of the grid, in a wash of its colour; no [category] is the
/// plain "New category" tile.
class _Tile extends StatelessWidget {
  const _Tile({
    super.key,
    this.category,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.expanded,
    this.note,
  });

  /// A second, quieter line under the name.
  final String? note;

  final String? category;
  final String label;
  final VoidCallback onTap;
  final bool selected;

  /// Whether its subcategory chips are open; null when it has none.
  final bool? expanded;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final dye = category == null ? null : colors.category(category!).dye;
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      expanded: expanded,
      label: note == null ? label : '$label, $note',
      excludeSemantics: true,
      onTap: onTap,
      child: ControlTap(
        onTap: onTap,
        radius: Radii.tile,
        child: DecoratedBox(
          key: selected ? const ValueKey('cat-selected') : null,
          decoration: BoxDecoration(
            color: dye?.withValues(alpha: ControlTokens.chipTint),
            borderRadius: BorderRadius.circular(Radii.tile),
            border: selected
                ? Border.all(color: colors.text, width: ControlTokens.stroke)
                : null,
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (expanded != null)
                PositionedDirectional(
                  top: Space.s4,
                  end: Space.s4,
                  child: Icon(
                    expanded! ? Icons.expand_less : Icons.expand_more,
                    size: SortingTokens.chipIcon,
                    color: colors.soft,
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: Space.s4,
                  vertical: Space.s16,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: Space.s8,
                  children: [
                    Icon(
                      category == null
                          ? Icons.add_rounded
                          : categoryIcon(category!),
                      color: dye ?? colors.text,
                    ),
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                    if (note != null)
                      Text(
                        note!,
                        textAlign: TextAlign.center,
                        style: Theme.of(
                          context,
                        ).textTheme.labelSmall!.copyWith(color: colors.soft),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
