import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../linked/open_payment_body.dart';
import '../../app/routes.dart';
import '../../app/categories.dart';
import '../../app/format.dart';
import '../../app/mask_amounts.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/pigments.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/reveal.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/control_tap.dart';
import '../../widgets/fincy_toggle.dart';
import '../../widgets/cover_card.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/poster_text.dart';
import '../../widgets/silk_panel.dart';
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
/// With [why] (Just paid) the search comes first, the guess is a card with a
/// "Yes" button, the rest are chips and [onSplit] offers to split instead.
/// Resolves with the choice, or null when dismissed.
Future<CategoryChoice?> showCategorySheet(
  BuildContext context,
  LedgerEntry entry, {
  String? guess,
  bool? always,
  String? why,
  VoidCallback? onSplit,
  bool onItsPage = false,
}) {
  final l10n = AppLocalizations.of(context);
  final payee = entry.payeeLabelText(l10n);
  // Read here: the sheet opens above the card's "Hide amounts" scope.
  final amount = AmountMask.of(context)
      ? maskedAmount
      : formatRupees(entry.amount, sign: entry.sign);
  final credit = entry.direction == Direction.credit;
  final choices = credit ? incomeChoices(guess) : null;
  final canRemember = entry.payee != null && !entry.isManual;
  final scopeChoice = canRemember && !credit;
  var scopeAlways = scopeChoice && (always ?? true);
  final unsorted = entry.categorySource == CategorySource.none;
  // An unsorted credit is "no category", so nothing but the guess is marked.
  final current = unsorted && (guess != null || credit) ? guess : entry.pick;
  var query = '';
  final searchFirst = why != null && !credit;
  return showFincyBottomSheet<CategoryChoice>(
    context,
    title: searchFirst
        ? l10n.justPaidWhatWasIt
        : credit
        ? l10n.catSheetIncomeTitle
        : l10n.splitsCategoryTitle,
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
          final line = Text(
            l10n.categorySheetFor(
              payee,
              amount,
              formatIstDate(entry.occurredAt),
            ),
            style: quiet,
          );
          // The popup over other apps has no pages to open: its own head does.
          final paid = GoRouter.maybeOf(sheet) == null
              ? line
              : PaymentTap(
                  key: const ValueKey('cat-open-payment'),
                  label: payee,
                  onTap: () => onItsPage
                      ? Navigator.of(sheet).pop()
                      : sheet.push(Routes.txn(entry.id)),
                  children: [line],
                );
          final search = CategorySearchField(
            canCreate: !credit,
            onChanged: (value) => setState(() => query = value),
          );
          final note = Text(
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
          );
          final remember = [
            if (scopeChoice)
              // At large text the switch goes under, so the words keep a line.
              Flex(
                direction: stackButtons(context)
                    ? Axis.vertical
                    : Axis.horizontal,
                crossAxisAlignment: stackButtons(context)
                    ? CrossAxisAlignment.start
                    : CrossAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                spacing: Space.s12,
                children: [
                  Flexible(
                    fit: stackButtons(context) ? FlexFit.loose : FlexFit.tight,
                    child: ExcludeSemantics(
                      child: Text(
                        l10n.catSheetRemember(payee),
                        style: text.bodyLarge,
                      ),
                    ),
                  ),
                  FincyToggle(
                    key: const ValueKey('cat-scope'),
                    label: l10n.catSheetRemember(payee),
                    value: scopeAlways,
                    onChanged: (on) => setState(() => scopeAlways = on),
                  ),
                ],
              ),
            const SizedBox(height: Space.s8),
            // Money received: the note closes the sheet.
            if (!credit) note,
          ];
          final tiles = [
            if (!credit)
              CustomCategoryPills(current: current, query: query, onPick: pick),
            CategoryRows(
              current: current,
              guess: guess,
              // The card above says which; a search hides that card.
              markGuess: query.trim().isNotEmpty,
              query: query,
              choices: choices,
              chips: searchFirst,
              onPick: pick,
            ),
          ];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: searchFirst
                ? [
                    search,
                    const SizedBox(height: Space.s12),
                    paid,
                    const SizedBox(height: Space.s8),
                    Reveal(
                      child: guess != null && query.trim().isEmpty
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _GuessAsk(
                                  category: guess,
                                  why: why,
                                  onYes: () => pick(guess),
                                ),
                                const SizedBox(height: Space.s16),
                                Text(l10n.catSheetOrElse, style: quiet),
                                const SizedBox(height: Space.s8),
                              ],
                            )
                          : null,
                    ),
                    ...tiles,
                    const SizedBox(height: Space.s12),
                    const Divider(),
                    ...remember,
                    const SizedBox(height: Space.s8),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        TextButton.icon(
                          key: const ValueKey('cat-new'),
                          onPressed: () => createAndPick(sheet, pick),
                          icon: const Icon(Icons.add_rounded),
                          label: Text(l10n.categoryNew),
                        ),
                        if (onSplit != null)
                          TextButton.icon(
                            key: const ValueKey('cat-split'),
                            onPressed: () {
                              Navigator.of(sheet).pop();
                              onSplit();
                            },
                            icon: const Icon(Icons.call_split),
                            label: Text(l10n.catSheetSplitInstead),
                          ),
                      ],
                    ),
                  ]
                : [
                    paid,
                    const SizedBox(height: Space.s16),
                    Reveal(
                      child: guess != null && query.trim().isEmpty
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _Guess(
                                  category: guess,
                                  onTap: () => pick(guess),
                                ),
                                const SizedBox(height: Space.s8),
                              ],
                            )
                          : null,
                    ),
                    search,
                    const SizedBox(height: Space.s16),
                    // Above the tiles: a tap on one saves at once, so the
                    // choice has to be seen first.
                    ...remember,
                    const SizedBox(height: Space.s12),
                    if (credit) ...[
                      Text(l10n.catSheetCountsAsIncome, style: quiet),
                      const SizedBox(height: Space.s8),
                    ],
                    ...tiles,
                    if (credit) ...[const SizedBox(height: Space.s12), note],
                  ],
          );
        },
      ),
    ),
  );
}

/// The guess on the search-first sheet: why, and a button that takes it.
class _GuessAsk extends StatelessWidget {
  const _GuessAsk({
    required this.category,
    required this.why,
    required this.onYes,
  });

  final String category;
  final String why;
  final VoidCallback onYes;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final name = categoryLabel(l10n, category);
    return SilkPanel(
      // Below the panel, so words and button read the card's colours.
      child: Builder(
        builder: (context) {
          final text = Theme.of(context).textTheme;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: Space.s16),
              PosterText(
                l10n.justPaidCategoryQuestion(name),
                style: text.displaySmall!,
              ),
              const SizedBox(height: Space.s4),
              Text(
                why,
                style: text.bodySmall!.copyWith(
                  color: context.fincyColors.soft,
                ),
              ),
              const SizedBox(height: Space.s12),
              FincyButton(
                key: const ValueKey('cat-guess'),
                label: l10n.askYesCategory(name.toLowerCase()),
                onPressed: onYes,
              ),
            ],
          );
        },
      ),
    );
  }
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
    const ink = Pigments.onBrass;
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
        child: CoverCard(
          pigment: Pigments.of(category),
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
                    Text(name, style: text.headlineSmall!.copyWith(color: ink)),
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
    );
  }
}

/// Lets the user pick one category when there is no payment to show, such as
/// for a pattern with no suggested category or a new entry. A pattern keeps a main category
/// only, so no subcategories are offered. Resolves with the category key,
/// or null when dismissed.
Future<String?> showCategoryPicker(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  var query = '';
  return showFincyBottomSheet<String>(
    context,
    title: l10n.splitsCategoryTitle,
    builder: (sheet) => OpenCategory(
      current: null,
      child: StatefulBuilder(
        builder: (sheet, setState) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CategorySearchField(
              onChanged: (value) => setState(() => query = value),
            ),
            const SizedBox(height: Space.s16),
            CustomCategoryPills(
              current: null,
              query: query,
              subcategories: false,
              onPick: (category) => Navigator.of(sheet).pop(category),
            ),
            CategoryRows(
              current: null,
              query: query,
              subcategories: false,
              onPick: (category) => Navigator.of(sheet).pop(category),
            ),
          ],
        ),
      ),
    ),
  );
}
