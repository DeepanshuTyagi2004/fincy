import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';

import '../../app/categories.dart';
import '../../app/format.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/amount_text.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/list_row.dart';
import 'entry_display.dart';

/// Lets the user pick a category for [entry]'s payee. The payment is shown on
/// top, its current category is marked, and a note says the choice applies to
/// every payment to the payee from now on. Resolves with the engine category
/// key, or null when dismissed.
Future<String?> showCategorySheet(BuildContext context, LedgerEntry entry) {
  final l10n = AppLocalizations.of(context);
  final payee = entry.payeeName(l10n);
  return showFincyBottomSheet<String>(
    context,
    title: l10n.splitsCategoryTitle,
    builder: (sheet) {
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
          Text(
            l10n.txnCategorySheetNote(payee),
            style: text.bodySmall!.copyWith(color: colors.text3),
          ),
          const SizedBox(height: Space.s8),
          for (final category in kCategories)
            ListRow(
              key: ValueKey('cat-$category'),
              icon: _iconOf(category),
              title: categoryLabel(l10n, category),
              trailing: category == entry.category
                  ? Icon(Icons.radio_button_checked, color: colors.accent)
                  : Icon(Icons.radio_button_unchecked, color: colors.text3),
              onTap: () => Navigator.of(sheet).pop(category),
            ),
        ],
      );
    },
  );
}

IconData _iconOf(String category) => switch (category) {
  'food' => Icons.restaurant_rounded,
  'groceries' => Icons.shopping_cart_outlined,
  'transport' => Icons.directions_car_outlined,
  'fuel' => Icons.local_gas_station_outlined,
  'shopping' => Icons.shopping_bag_outlined,
  'rent' => Icons.home_outlined,
  'utilities' => Icons.bolt_rounded,
  'subscriptions' => Icons.autorenew_rounded,
  'entertainment' => Icons.movie_outlined,
  'travel' => Icons.flight_outlined,
  'personal_transfer' => Icons.people_outline_rounded,
  _ => Icons.tag_rounded,
};
