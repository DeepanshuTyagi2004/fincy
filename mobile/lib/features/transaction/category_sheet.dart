import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';

import '../../app/categories.dart';
import '../../app/format.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_segmented.dart';
import '../../widgets/list_row.dart';
import '../categories/category_editor.dart';
import 'entry_display.dart';

/// What the user picked: a [category] key, and whether it applies to every
/// payment to the payee ([always]) or to this payment only.
typedef CategoryChoice = ({String category, bool always});

/// Lets the user pick a category for [entry]. The payment is shown on top and
/// its current category is marked. The scope is "Always for {payee}" (a rule,
/// the default) or "Just this payment"; a payment with no payee or UPI ID has
/// nothing to remember, so it offers only the second. Resolves with the
/// choice, or null when dismissed.
Future<CategoryChoice?> showCategorySheet(
  BuildContext context,
  LedgerEntry entry,
) {
  final l10n = AppLocalizations.of(context);
  final payee = entry.payeeLabelText(l10n);
  final canRemember = entry.payee != null;
  var always = canRemember;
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
              l10n.txnCategorySheetWhen(formatIstDate(entry.occurredAt)),
              style: text.bodySmall!.copyWith(color: colors.text2),
            ),
            const SizedBox(height: Space.s4),
            AmountText(
              entry.amount,
              sign: entry.sign,
              // Exact, like the detail it opened from.
              paise: true,
              size: AmountSize.large,
              alignment: AlignmentDirectional.centerStart,
            ),
            const SizedBox(height: Space.s4),
            Text(
              l10n.txnCategorySheetTo(payee),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.bodyMedium!.copyWith(color: colors.text2),
            ),
            const SizedBox(height: Space.s16),
            if (canRemember) ...[
              FincySegmented(
                keyPrefix: 'cat-scope',
                labels: [
                  l10n.txnCategoryAlways(payee),
                  l10n.txnCategoryJustThis,
                ],
                selected: always ? 0 : 1,
                onChanged: (i) => setState(() => always = i == 0),
              ),
              const SizedBox(height: Space.s8),
            ],
            Text(
              !canRemember
                  ? l10n.txnCategorySheetNoteNoPayee
                  : always
                  ? l10n.txnCategorySheetNote(payee)
                  : l10n.txnCategorySheetNoteOne,
              style: text.bodySmall!.copyWith(color: colors.text3),
            ),
            const SizedBox(height: Space.s8),
            _CategoryRows(
              current: entry.category,
              onPick: (category) =>
                  Navigator.of(sheet).pop((category: category, always: always)),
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

/// One row per category, [current] marked.
class _CategoryRows extends StatelessWidget {
  const _CategoryRows({required this.current, required this.onPick});

  final String? current;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final category in allCategories())
          ListRow(
            key: ValueKey('cat-$category'),
            icon: categoryIcon(category),
            iconColor: categoryColor(context, category),
            title: categoryLabel(l10n, category),
            trailing: category == current
                ? Icon(Icons.radio_button_checked, color: colors.accent)
                : Icon(Icons.radio_button_unchecked, color: colors.text3),
            onTap: () => onPick(category),
          ),
        ListRow(
          key: const ValueKey('cat-new'),
          icon: Icons.add_rounded,
          title: l10n.categoryNew,
          onTap: () async {
            final made = await showCategoryEditor(context);
            if (made != null && context.mounted) onPick(made.id);
          },
        ),
      ],
    );
  }
}
