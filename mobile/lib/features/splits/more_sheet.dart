import 'package:flutter/material.dart';

import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/list_row.dart';

/// What the transaction "More" sheet can start.
enum MoreAction { changeCategory, split }

/// The transaction "More" action list (a sheet: decision #75 keeps it one).
/// Resolves with the chosen action, or null when dismissed.
Future<MoreAction?> showMoreSheet(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  return showFincyBottomSheet<MoreAction>(
    context,
    title: l10n.splitsMoreTitle,
    builder: (sheet) => Column(
      children: [
        ListRow(
          icon: Icons.tag_rounded,
          title: l10n.txnChangeCategory,
          onTap: () => Navigator.of(sheet).pop(MoreAction.changeCategory),
        ),
        ListRow(
          icon: Icons.call_split_rounded,
          title: l10n.txnSplitThis,
          onTap: () => Navigator.of(sheet).pop(MoreAction.split),
        ),
      ],
    ),
  );
}
