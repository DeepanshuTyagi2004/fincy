import 'package:fincy_engine/fincy_engine.dart' show splitPick;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/categories.dart';
import '../../app/category_order.dart';
import '../../app/subcategories.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/sorting_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../app/theme/txinbox_tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/list_row.dart';
import 'category_editor.dart';
import 'category_search.dart';
import 'subcategory_chips.dart';
import 'subcategory_editor.dart';

/// The search box of a category picker: a lit box like the Transactions
/// search, with its own text controller (key `cat-search`).
class CategorySearchField extends StatefulWidget {
  const CategorySearchField({super.key, required this.onChanged});

  final ValueChanged<String> onChanged;

  @override
  State<CategorySearchField> createState() => CategorySearchFieldState();
}

class CategorySearchFieldState extends State<CategorySearchField> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final field = OutlineInputBorder(
      borderRadius: BorderRadius.circular(TxInboxTokens.searchRadius),
      borderSide: BorderSide(color: colors.bg.withValues(alpha: 0)),
    );
    return FincyCard(
      radius: TxInboxTokens.searchRadius,
      child: TextField(
        key: const ValueKey('cat-search'),
        controller: _controller,
        textInputAction: TextInputAction.search,
        onChanged: widget.onChanged,
        decoration: InputDecoration(
          hintText: l10n.categorySearchHint,
          prefixIcon: Icon(Icons.search_rounded, color: colors.text3),
          border: field,
          enabledBorder: field,
          focusedBorder: field.copyWith(
            borderSide: BorderSide(color: colors.accent),
          ),
          contentPadding: const EdgeInsets.symmetric(vertical: Space.s12),
        ),
      ),
    );
  }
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
    final selected = _categoryOf(current);
    final opened = subcategories && custom.contains(open.value)
        ? open.value
        : null;
    if (query.trim().isNotEmpty || custom.isEmpty) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    return Padding(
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
          if (opened != null && _hasSubcategories(opened))
            Padding(
              padding: const EdgeInsets.only(top: Space.s8),
              child: SubcategoryChips(
                category: opened,
                current: current,
                onPick: onPick,
                onAdd: () => addSubcategory(context, opened, onPick),
              ),
            ),
        ],
      ),
    );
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

/// One row per category matching [query] in the order of the user's own use,
/// [current] (a category or a pick) selected and [guess] marked. With no query
/// the user's own categories are left out: [CustomCategoryPills] shows them
/// above. A query with no exact match offers to create it; with no query the
/// last row is "New category". With [choices] only those categories are listed
/// (a received payment's income categories, [guess] first): the user's own are
/// spend-only, so nothing is created.
///
/// With [subcategories], a category that has some opens its chips under its
/// row instead of being picked (one at a time, the current one to start with),
/// and a query also lists the matching subcategories.
class CategoryRows extends ConsumerStatefulWidget {
  const CategoryRows({
    super.key,
    required this.current,
    required this.onPick,
    this.guess,
    this.query = '',
    this.choices,
    this.subcategories = true,
  });

  final String? current;
  final String? guess;
  final String query;
  final List<String>? choices;
  final bool subcategories;
  final ValueChanged<String> onPick;

  @override
  ConsumerState<CategoryRows> createState() => _CategoryRowsState();
}

class _CategoryRowsState extends ConsumerState<CategoryRows> {
  Future<void> _create(String? initialName) async {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final made = await showCategoryEditor(context, initialName: initialName);
    if (made == null || !mounted) return;
    // The pick may start a card flying: not behind a sheet still closing.
    await sheetClosed(reduced: reduced);
    if (mounted) widget.onPick(made.id);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final name = widget.query.trim();
    final guess = widget.guess;
    final open = _OpenScope.of(context);
    final current = _categoryOf(widget.current);
    final order = ref.watch(categoryOrderProvider);
    final fixed = widget.choices;
    final expands = widget.subcategories && fixed == null;
    final shown = fixed != null
        ? matchCategories(l10n, name, order: fixed)
        : name.isEmpty
        ? splitCustom(order).builtIn
        : matchCategories(l10n, name, order: order, subcategories: expands);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final category in shown) ...[
          if (expands && _hasSubcategories(category)) ...[
            ListRow(
              key: ValueKey('cat-$category'),
              icon: categoryIcon(category),
              iconColor: categoryColor(context, category),
              title: categoryLabel(l10n, category),
              subtitle: category == guess ? l10n.categoryFincysGuess : null,
              expanded: category == open.value,
              selected: category == current,
              // The mark stays when the row is closed over the current pick.
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (category == current) ...[
                    Icon(Icons.radio_button_checked, color: colors.accent),
                    const SizedBox(width: Space.s8),
                  ],
                  Icon(
                    category == open.value
                        ? Icons.expand_less
                        : Icons.expand_more,
                    color: colors.text3,
                  ),
                ],
              ),
              onTap: () =>
                  open.value = category == open.value ? null : category,
            ),
            if (category == open.value)
              Padding(
                padding: const EdgeInsets.only(bottom: Space.s8),
                child: SubcategoryChips(
                  category: category,
                  current: widget.current,
                  onPick: widget.onPick,
                  onAdd: () => addSubcategory(context, category, widget.onPick),
                ),
              ),
          ] else
            ListRow(
              key: ValueKey('cat-$category'),
              icon: categoryIcon(category),
              iconColor: categoryColor(context, category),
              title: categoryLabel(l10n, category),
              subtitle: category == guess ? l10n.categoryFincysGuess : null,
              trailing: category == widget.current
                  ? Icon(Icons.radio_button_checked, color: colors.accent)
                  : Icon(Icons.radio_button_unchecked, color: colors.text3),
              onTap: () => widget.onPick(category),
            ),
        ],
        if (fixed == null && name.isEmpty)
          ListRow(
            key: const ValueKey('cat-new'),
            icon: Icons.add_rounded,
            title: l10n.categoryNew,
            onTap: () => _create(null),
          )
        else if (fixed == null && !hasExactCategory(l10n, name))
          ListRow(
            key: const ValueKey('cat-create'),
            icon: Icons.add_rounded,
            title: l10n.categoryCreateFromSearch(name),
            onTap: () => _create(name),
          )
        else if (fixed != null && shown.isEmpty)
          Padding(
            padding: const EdgeInsets.all(Space.s16),
            child: Text(
              l10n.categoryChoicesNoMatch(name),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
      ],
    );
  }
}
