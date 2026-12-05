import 'package:flutter/material.dart';

import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/fincy_button.dart';
import '../../app/theme/tokens.dart';

enum ComingSoonFeature { split, addExpense, changeCategory, smsAccess }

/// Opens [ComingSoonSheet] for a feature that is not built yet.
Future<void> showComingSoonSheet(
  BuildContext context,
  ComingSoonFeature feature,
) {
  final l10n = AppLocalizations.of(context);
  return showFincyBottomSheet<void>(
    context,
    title: l10n.comingSoonTitle(feature.label(l10n)),
    builder: (_) => ComingSoonSheet(feature: feature),
  );
}

extension on ComingSoonFeature {
  String label(AppLocalizations l10n) => switch (this) {
    ComingSoonFeature.split => l10n.chooserSplit,
    ComingSoonFeature.addExpense => l10n.chooserAddExpense,
    ComingSoonFeature.changeCategory => l10n.txnChangeCategory,
    // ponytail: Task 12 replaces this with the SMS disclosure screen.
    ComingSoonFeature.smsAccess => l10n.homeSmsAccessFeature,
  };
}

/// Sheet content for a feature that is on the way: what it is, and a close
/// button. The title sits in the sheet frame.
class ComingSoonSheet extends StatelessWidget {
  const ComingSoonSheet({super.key, required this.feature});

  final ComingSoonFeature feature;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.comingSoonBody,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: Space.s24),
        FincyButton(
          label: l10n.comingSoonClose,
          kind: FincyButtonKind.secondary,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
