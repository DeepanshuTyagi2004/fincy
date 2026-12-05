import 'package:flutter/material.dart';

import '../../l10n/gen/app_localizations.dart';

/// Placeholder body of the home tab; the real screen replaces it.
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: Text(
      AppLocalizations.of(context).tabHome,
      style: Theme.of(context).textTheme.headlineMedium,
    ),
  );
}
