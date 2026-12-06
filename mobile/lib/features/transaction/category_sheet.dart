import 'package:flutter/material.dart';

import '../../app/categories.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/list_row.dart';

/// Lets the user pick a category for a payment. Resolves with the engine
/// category key, or null when dismissed.
Future<String?> showCategorySheet(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  return showFincyBottomSheet<String>(
    context,
    title: l10n.splitsCategoryTitle,
    builder: (sheet) => Column(
      children: [
        for (final category in kCategories)
          ListRow(
            title: categoryLabel(l10n, category),
            onTap: () => Navigator.of(sheet).pop(category),
          ),
      ],
    ),
  );
}
