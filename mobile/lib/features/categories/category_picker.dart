import 'package:flutter/material.dart';

import '../../app/categories.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../app/theme/txinbox_tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/list_row.dart';
import 'category_editor.dart';
import 'category_search.dart';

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

/// One row per category matching [query], [current] selected and [guess]
/// marked. A query with no exact match offers to create it; with no query the
/// last row is "New category".
class CategoryRows extends StatelessWidget {
  const CategoryRows({
    super.key,
    required this.current,
    required this.onPick,
    this.guess,
    this.query = '',
  });

  final String? current;
  final String? guess;
  final String query;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final name = query.trim();
    Future<void> create(String? initialName) async {
      final reduced = MediaQuery.disableAnimationsOf(context);
      final made = await showCategoryEditor(context, initialName: initialName);
      if (made == null || !context.mounted) return;
      // The pick may start a card flying: not behind a sheet still closing.
      await sheetClosed(reduced: reduced);
      if (context.mounted) onPick(made.id);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final category in matchCategories(l10n, query))
          ListRow(
            key: ValueKey('cat-$category'),
            icon: categoryIcon(category),
            iconColor: categoryColor(context, category),
            title: categoryLabel(l10n, category),
            subtitle: category == guess ? l10n.categoryFincysGuess : null,
            trailing: category == current
                ? Icon(Icons.radio_button_checked, color: colors.accent)
                : Icon(Icons.radio_button_unchecked, color: colors.text3),
            onTap: () => onPick(category),
          ),
        if (name.isEmpty)
          ListRow(
            key: const ValueKey('cat-new'),
            icon: Icons.add_rounded,
            title: l10n.categoryNew,
            onTap: () => create(null),
          )
        else if (!hasExactCategory(l10n, name))
          ListRow(
            key: const ValueKey('cat-create'),
            icon: Icons.add_rounded,
            title: l10n.categoryCreateFromSearch(name),
            onTap: () => create(name),
          ),
      ],
    );
  }
}
