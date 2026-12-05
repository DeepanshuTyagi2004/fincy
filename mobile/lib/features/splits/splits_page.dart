import 'package:flutter/material.dart';

import '../../l10n/gen/app_localizations.dart';
import '../../widgets/titled_empty_screen.dart';

/// The Splits tab. Splits do not exist yet, so it says what is coming
/// instead of showing numbers.
class SplitsPage extends StatelessWidget {
  const SplitsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return TitledEmptyScreen(
      title: l10n.tabSplits,
      emptyTitle: l10n.splitsEmptyTitle,
      emptyMessage: l10n.splitsEmptyMessage,
      icon: Icons.call_split_rounded,
    );
  }
}
