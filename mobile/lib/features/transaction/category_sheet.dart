import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';

import '../../app/categories.dart';
import '../../app/format.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../app/theme/txinbox_tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/fincy_segmented.dart';
import '../../widgets/list_row.dart';
import '../categories/category_editor.dart';
import '../categories/category_search.dart';
import 'entry_display.dart';

/// What the user picked: a [category] key, and whether it applies to every
/// payment to the payee ([always]) or to this payment only.
typedef CategoryChoice = ({String category, bool always});

/// Lets the user pick a category for [entry]. The payment is shown on top and
/// its current category is marked. The scope is "Always for {payee}" (a rule,
/// the default) or "Just this payment"; a payment with no payee or UPI ID has
/// nothing to remember, so it offers only the second. [always] sets the scope
/// the sheet starts with. [guess] is Fincy's guess: its row is marked, and it
/// is the selected row when the payment has no category of its own. A search
/// field filters the rows and offers to create a category from its text.
/// Resolves with the choice, or null when dismissed.
Future<CategoryChoice?> showCategorySheet(
  BuildContext context,
  LedgerEntry entry, {
  String? guess,
  bool? always,
}) {
  final l10n = AppLocalizations.of(context);
  final payee = entry.payeeLabelText(l10n);
  final canRemember = entry.payee != null;
  var scopeAlways = canRemember && (always ?? true);
  final current = entry.categorySource == CategorySource.none && guess != null
      ? guess
      : entry.category;
  var query = '';
  return showFincyBottomSheet<CategoryChoice>(
    context,
    title: l10n.splitsCategoryTitle,
    builder: (sheet) => StatefulBuilder(
      builder: (sheet, setState) {
        final colors = sheet.fincyColors;
        final text = Theme.of(sheet).textTheme;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.categorySheetFor(
                payee,
                formatRupees(entry.amount, sign: entry.sign),
                formatIstDate(entry.occurredAt),
              ),
              style: text.bodyMedium!.copyWith(color: colors.text2),
            ),
            const SizedBox(height: Space.s16),
            _CategorySearchField(
              onChanged: (value) => setState(() => query = value),
            ),
            const SizedBox(height: Space.s16),
            if (canRemember) ...[
              FincySegmented(
                keyPrefix: 'cat-scope',
                labels: [
                  l10n.txnCategoryAlways(payee),
                  l10n.txnCategoryJustThis,
                ],
                selected: scopeAlways ? 0 : 1,
                onChanged: (i) => setState(() => scopeAlways = i == 0),
              ),
              const SizedBox(height: Space.s8),
            ],
            Text(
              !canRemember
                  ? l10n.txnCategorySheetNoteNoPayee
                  : scopeAlways
                  ? l10n.txnCategorySheetNote(payee)
                  : l10n.txnCategorySheetNoteOne,
              style: text.bodySmall!.copyWith(color: colors.text3),
            ),
            const SizedBox(height: Space.s8),
            _CategoryRows(
              current: current,
              guess: guess,
              query: query,
              onPick: (category) => Navigator.of(
                sheet,
              ).pop((category: category, always: scopeAlways)),
            ),
          ],
        );
      },
    ),
  );
}

/// Lets the user pick one category when there is no payment to show, such as
/// for a pattern with no suggested category. Resolves with the category key,
/// or null when dismissed.
Future<String?> showCategoryPicker(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  return showFincyBottomSheet<String>(
    context,
    title: l10n.splitsCategoryTitle,
    builder: (sheet) => _CategoryRows(
      current: null,
      onPick: (category) => Navigator.of(sheet).pop(category),
    ),
  );
}

/// The search box of the category sheet: a lit box like the Transactions
/// search, with its own text controller.
class _CategorySearchField extends StatefulWidget {
  const _CategorySearchField({required this.onChanged});

  final ValueChanged<String> onChanged;

  @override
  State<_CategorySearchField> createState() => _CategorySearchFieldState();
}

class _CategorySearchFieldState extends State<_CategorySearchField> {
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
class _CategoryRows extends StatelessWidget {
  const _CategoryRows({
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
      final made = await showCategoryEditor(context, initialName: initialName);
      if (made != null && context.mounted) onPick(made.id);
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
