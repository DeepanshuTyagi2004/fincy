import 'package:flutter/material.dart';

import '../../l10n/gen/app_localizations.dart';

/// Placeholder body of the insights tab; the real screen replaces it.
class InsightsPage extends StatelessWidget {
  const InsightsPage({super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: Text(
      AppLocalizations.of(context).tabInsights,
      style: Theme.of(context).textTheme.headlineMedium,
    ),
  );
}
