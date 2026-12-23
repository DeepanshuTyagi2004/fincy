import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';

import '../../app/categories.dart';
import '../../app/format.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_segmented.dart';
import '../categories/category_picker.dart';
import 'entry_display.dart';

/// What the user picked: a [category] key, and whether it applies to every
/// payment to the payee ([always]) or to this payment only.
typedef CategoryChoice = ({String category, bool always});

/// Lets the user pick a category for [entry]. The payment is shown on top and
/// its current category is marked. The scope is "Always for {payee}" (a rule,
/// the default) or "Just this payment"; a payment with no payee or UPI ID, or
/// one added by hand, has nothing to remember, so it offers only the second. [always] sets the scope
/// the sheet starts with. [guess] is Fincy's guess: its row is marked, and it
/// is the selected row when the payment has no category of its own. A search
/// field filters the rows and offers to create a category from its text.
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
    title: l10n.splitsCategoryTitle,
    builder: (sheet) => OpenCategory(
      current: current,
      child: StatefulBuilder(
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
              CategorySearchField(
                onChanged: (value) => setState(() => query = value),
              ),
              const SizedBox(height: Space.s16),
              if (!credit)
                CustomCategoryPills(
                  current: current,
                  query: query,
                  onPick: (category) => Navigator.of(
                    sheet,
                  ).pop((category: category, always: scopeAlways)),
                ),
              if (scopeChoice) ...[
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
                style: text.bodySmall!.copyWith(color: colors.text3),
              ),
              const SizedBox(height: Space.s8),
              CategoryRows(
                current: current,
                guess: guess,
                query: query,
                choices: choices,
                onPick: (category) => Navigator.of(
                  sheet,
                ).pop((category: category, always: scopeAlways)),
              ),
            ],
          );
        },
      ),
    ),
  );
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
