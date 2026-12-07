import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/states.dart';

/// Shown for a route that does not exist. The way home sits at the bottom.
class NotFoundPage extends StatelessWidget {
  const NotFoundPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FincyScaffold(
      body: Builder(
        builder: (context) => Padding(
          padding: EdgeInsets.only(bottom: FincyContentInset.of(context)),
          child: ErrorState(
            title: l10n.notFoundTitle,
            message: l10n.notFoundMessage,
            actionLabel: l10n.notFoundAction,
            onAction: () => context.go('/home'),
            pinAction: true,
          ),
        ),
      ),
    );
  }
}
