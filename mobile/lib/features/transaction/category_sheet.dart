import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';

import '../../app/categories.dart';
import '../../app/format.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/pigments.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/control_tap.dart';
import '../../widgets/fincy_toggle.dart';
import '../../widgets/silk.dart';
import '../categories/category_picker.dart';
import 'entry_display.dart';

/// What the user picked: a [category] key, and whether it applies to every
/// payment to the payee ([always]) or to this payment only.
typedef CategoryChoice = ({String category, bool always});

/// Lets the user pick a category for [entry]. The payment is shown on top and
/// its current category is marked. "Remember for {payee}" is on (a rule, the
/// default) or off (just this payment); a payment with no payee or UPI ID, or
/// one added by hand, has nothing to remember, so it offers only the second. [always] sets the scope
/// the sheet starts with. [guess] is Fincy's guess: a card offers it, and it
/// is the selected row when the payment has no category of its own. A search
/// field filters the tiles and offers to create a category from its text.
/// A received payment lists only the income categories (the guess first), has
/// no scope choice and no own categories: a payer rule would overwrite the
/// payee's spend rule, so Fincy learns the payer from this one choice instead.
/// Resolves with the choice, or null when dismissed.
Future<CategoryChoice?> showCategorySheet(
  BuildContext context,
  LedgerEntry entry, {
  String? guess,
  bool? always,
}) {
  final l10n = AppLocalizations.of(context);
  final payee = entry.payeeLabelText(l10n);
  final credit = entry.direction == Direction.credit;
  final choices = credit ? incomeChoices(guess) : null;
  final canRemember = entry.payee != null && !entry.isManual;
  final scopeChoice = canRemember && !credit;
  var scopeAlways = scopeChoice && (always ?? true);
  final unsorted = entry.categorySource == CategorySource.none;
  // An unsorted credit is "no category", so nothing but the guess is marked.
  final current = unsorted && (guess != null || credit) ? guess : entry.pick;
  var query = '';
  return showFincyBottomSheet<CategoryChoice>(
    context,
    title: credit ? l10n.catSheetIncomeTitle : l10n.splitsCategoryTitle,
    builder: (sheet) => OpenCategory(
      current: current,
      child: StatefulBuilder(
        builder: (sheet, setState) {
          final colors = sheet.fincyColors;
          final text = Theme.of(sheet).textTheme;
          final quiet = text.bodySmall!.copyWith(color: colors.soft);
          void pick(String category) => Navigator.of(
            sheet,
          ).pop((category: category, always: scopeAlways));
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.categorySheetFor(
                  payee,
                  formatRupees(entry.amount, sign: entry.sign),
                  formatIstDate(entry.occurredAt),
                ),
                style: quiet,
              ),
              const SizedBox(height: Space.s16),
              if (guess != null && query.trim().isEmpty) ...[
                _Guess(category: guess, onTap: () => pick(guess)),
                const SizedBox(height: Space.s8),
              ],
              CategorySearchField(
                canCreate: !credit,
                onChanged: (value) => setState(() => query = value),
              ),
              const SizedBox(height: Space.s16),
              // Above the tiles: a tap on one saves at once, so the choice has
              // to be seen first.
              if (scopeChoice)
                Row(
                  children: [
                    Expanded(
                      child: ExcludeSemantics(
                        child: Text(
                          l10n.catSheetRemember(payee),
                          style: text.bodyLarge,
                        ),
                      ),
                    ),
                    const SizedBox(width: Space.s12),
                    FincyToggle(
                      key: const ValueKey('cat-scope'),
                      label: l10n.catSheetRemember(payee),
                      value: scopeAlways,
                      onChanged: (on) => setState(() => scopeAlways = on),
                    ),
                  ],
                ),
              const SizedBox(height: Space.s8),
              Text(
                entry.cashPartOf != null
                    ? l10n.txnCategorySheetNoteCashPart
                    : entry.isManual
                    ? l10n.txnCategorySheetNoteManual
                    : !canRemember
                    ? l10n.txnCategorySheetNoteNoPayee
                    : credit
                    ? l10n.txnCategorySheetNoteIncome(payee)
                    : scopeAlways
                    ? l10n.txnCategorySheetNote(payee)
                    : l10n.txnCategorySheetNoteOne,
                style: quiet,
              ),
              const SizedBox(height: Space.s12),
              if (credit) ...[
                Text(l10n.catSheetCountsAsIncome, style: quiet),
                const SizedBox(height: Space.s8),
              ] else
                CustomCategoryPills(
                  current: current,
                  query: query,
                  onPick: pick,
                ),
              CategoryRows(
                current: current,
                guess: guess,
                // The card above says which; a search hides that card.
                markGuess: query.trim().isNotEmpty,
                query: query,
                choices: choices,
                onPick: pick,
              ),
            ],
          );
        },
      ),
    ),
  );
}

/// Fincy's guess on its category's silk; a tap takes it.
class _Guess extends StatelessWidget {
  const _Guess({required this.category, required this.onTap});

  final String category;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final ink = context.fincyColors.category(category).onDye;
    final name = categoryLabel(l10n, category);
    return Semantics(
      container: true,
      button: true,
      label: '${l10n.categoryFincysGuess}, $name, ${l10n.catSheetUseIt}',
      excludeSemantics: true,
      onTap: onTap,
      child: ControlTap(
        key: const ValueKey('cat-guess'),
        onTap: onTap,
        radius: Radii.card,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(Radii.card),
          child: Silk(
            pigment: Pigments.of(category),
            cover: true,
            child: Padding(
              padding: const EdgeInsets.all(Space.screen),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.categoryFincysGuess,
                          style: text.bodySmall!.copyWith(color: ink),
                        ),
                        Text(
                          name,
                          style: text.headlineSmall!.copyWith(color: ink),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: Space.s12),
                  Text(
                    l10n.catSheetUseIt,
                    style: text.titleSmall!.copyWith(color: ink),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Lets the user pick one category when there is no payment to show, such as
/// for a pattern with no suggested category. A pattern keeps a main category
/// only, so no subcategories are offered. Resolves with the category key,
/// or null when dismissed.
Future<String?> showCategoryPicker(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  return showFincyBottomSheet<String>(
    context,
    title: l10n.splitsCategoryTitle,
    builder: (sheet) => OpenCategory(
      current: null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CustomCategoryPills(
            current: null,
            subcategories: false,
            onPick: (category) => Navigator.of(sheet).pop(category),
          ),
          CategoryRows(
            current: null,
            subcategories: false,
            onPick: (category) => Navigator.of(sheet).pop(category),
          ),
        ],
      ),
    ),
  );
}
