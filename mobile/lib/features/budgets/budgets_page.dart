import 'package:flutter/material.dart';

import '../../l10n/gen/app_localizations.dart';
import '../../widgets/titled_empty_screen.dart';

/// The Budgets tab. Budgets do not exist yet, so it says what is coming
/// instead of showing numbers.
class BudgetsPage extends StatelessWidget {
  const BudgetsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return TitledEmptyScreen(
      title: l10n.tabBudgets,
      emptyTitle: l10n.budgetsEmptyTitle,
      emptyMessage: l10n.budgetsEmptyMessage,
      icon: Icons.track_changes_rounded,
    );
  }
}
