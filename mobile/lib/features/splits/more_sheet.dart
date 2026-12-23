import 'package:flutter/material.dart';

import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/list_row.dart';

/// What the transaction "More" sheet can start.
enum MoreAction {
  changeCategory,
  split,
  markTransfer,
  notTransfer,
  looksRight,
  notPayment,
  editEntry,
  deleteEntry,
  samePayment,
  notSamePayment,
}

/// The transaction "More" action list (a sheet: decision #75 keeps it one).
/// Resolves with the chosen action, or null when dismissed.
/// A [transfer] offers "Not a self-transfer" ("Not a card bill" for a
/// [cardBill]) and no category, as no total would show it; any other payment
/// offers "Mark as self-transfer". [splitLabel] adds the split action, null
/// when the payment can have none. [unsure] adds "Looks right", or [looksRightLabel]
/// when given (a held guess confirms in words about its direction). A
/// [manual] entry (added by hand) adds "Delete entry" (#202) and, unless it is
/// the [cashPart] of a split, "Edit name and note". [canExclude] adds "Not a
/// payment", so a row the user confirmed by mistake can still be taken out.
/// Anything but a cash part offers "Same as another payment", and one with
/// [copies] linked to it also "Not the same payment".
Future<MoreAction?> showMoreSheet(
  BuildContext context, {
  required bool transfer,
  required bool unsure,
  bool cardBill = false,
  String? splitLabel,
  String? looksRightLabel,
  bool manual = false,
  bool cashPart = false,
  bool copies = false,
  bool canExclude = false,
}) {
  final l10n = AppLocalizations.of(context);
  return showFincyBottomSheet<MoreAction>(
    context,
    title: l10n.splitsMoreTitle,
    builder: (sheet) => Column(
      children: [
        if (!transfer)
          ListRow(
            icon: Icons.tag_rounded,
            title: l10n.txnChangeCategory,
            onTap: () => Navigator.of(sheet).pop(MoreAction.changeCategory),
          ),
        if (splitLabel != null)
          ListRow(
            icon: Icons.call_split_rounded,
            title: splitLabel,
            onTap: () => Navigator.of(sheet).pop(MoreAction.split),
          ),
        // A cash part is counted with its payment (#203).
        if (!cashPart)
          ListRow(
            icon: Icons.swap_horiz_rounded,
            title: !transfer
                ? l10n.txnMarkTransfer
                : cardBill
                ? l10n.txnNotCardBill
                : l10n.txnNotTransfer,
            onTap: () => Navigator.of(
              sheet,
            ).pop(transfer ? MoreAction.notTransfer : MoreAction.markTransfer),
          ),
        if (unsure)
          ListRow(
            icon: Icons.check_circle_outline_rounded,
            title: looksRightLabel ?? l10n.txnLooksRight,
            onTap: () => Navigator.of(sheet).pop(MoreAction.looksRight),
          ),
        if (canExclude)
          ListRow(
            icon: Icons.money_off_rounded,
            title: l10n.txnNotPayment,
            onTap: () => Navigator.of(sheet).pop(MoreAction.notPayment),
          ),
        if (!cashPart)
          ListRow(
            icon: Icons.add_link_rounded,
            title: l10n.txnSamePayment,
            onTap: () => Navigator.of(sheet).pop(MoreAction.samePayment),
          ),
        if (copies)
          ListRow(
            icon: Icons.link_off_rounded,
            title: l10n.txnNotSamePayment,
            onTap: () => Navigator.of(sheet).pop(MoreAction.notSamePayment),
          ),
        if (manual && !cashPart)
          ListRow(
            icon: Icons.edit_outlined,
            title: l10n.txnEditEntry,
            onTap: () => Navigator.of(sheet).pop(MoreAction.editEntry),
          ),
        if (manual)
          ListRow(
            icon: Icons.delete_outline_rounded,
            title: l10n.txnDeleteEntry,
            onTap: () => Navigator.of(sheet).pop(MoreAction.deleteEntry),
          ),
      ],
    ),
  );
}
