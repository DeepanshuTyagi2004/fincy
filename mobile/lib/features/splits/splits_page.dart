import 'package:flutter/material.dart';

import '../../l10n/gen/app_localizations.dart';

/// Placeholder body of the splits tab; the real screen replaces it.
class SplitsPage extends StatelessWidget {
  const SplitsPage({super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: Text(
      AppLocalizations.of(context).tabSplits,
      style: Theme.of(context).textTheme.headlineMedium,
    ),
  );
}
