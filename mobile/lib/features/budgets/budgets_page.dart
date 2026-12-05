import 'package:flutter/material.dart';

import '../../l10n/gen/app_localizations.dart';

/// Placeholder body of the budgets tab; the real screen replaces it.
class BudgetsPage extends StatelessWidget {
  const BudgetsPage({super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: Text(
      AppLocalizations.of(context).tabBudgets,
      style: Theme.of(context).textTheme.headlineMedium,
    ),
  );
}
