import 'package:flutter/material.dart';

import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/list_row.dart';

/// What the transaction "More" sheet can start.
enum MoreAction { changeCategory, split, markTransfer, notTransfer, looksRight }

/// The transaction "More" action list (a sheet: decision #75 keeps it one).
/// Resolves with the chosen action, or null when dismissed.
/// Change category is off, with the reason, when [canChangeCategory] is false.
/// A [transfer] offers "Not a self-transfer", any other payment offers "Mark
/// as self-transfer"; [unsure] adds "Looks right".
Future<MoreAction?> showMoreSheet(
  BuildContext context, {
  required bool canChangeCategory,
  required bool transfer,
  required bool unsure,
}) {
  final l10n = AppLocalizations.of(context);
  return showFincyBottomSheet<MoreAction>(
    context,
    title: l10n.splitsMoreTitle,
    builder: (sheet) => Column(
      children: [
        ListRow(
          icon: Icons.tag_rounded,
          title: l10n.txnChangeCategory,
          subtitle: canChangeCategory ? null : l10n.txnNoCategoryRule,
          onTap: canChangeCategory
              ? () => Navigator.of(sheet).pop(MoreAction.changeCategory)
              : null,
        ),
        ListRow(
          icon: Icons.call_split_rounded,
          title: l10n.txnSplitThis,
          onTap: () => Navigator.of(sheet).pop(MoreAction.split),
        ),
        ListRow(
          icon: Icons.swap_horiz_rounded,
          title: transfer ? l10n.txnNotTransfer : l10n.txnMarkTransfer,
          onTap: () => Navigator.of(
            sheet,
          ).pop(transfer ? MoreAction.notTransfer : MoreAction.markTransfer),
        ),
        if (unsure)
          ListRow(
            icon: Icons.check_circle_outline_rounded,
            title: l10n.txnLooksRight,
            onTap: () => Navigator.of(sheet).pop(MoreAction.looksRight),
          ),
      ],
    ),
  );
}
