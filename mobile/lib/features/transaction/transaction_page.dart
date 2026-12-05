import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_scaffold.dart';

/// Placeholder transaction detail, pushed above the shell; the real screen
/// replaces the body.
class TransactionPage extends StatelessWidget {
  const TransactionPage({super.key, required this.id});

  final int id;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FincyScaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: BackButton(
              onPressed: () =>
                  // A deep link opens this as the only route: back goes home.
                  context.canPop() ? context.pop() : context.go('/home'),
            ),
          ),
          Expanded(
            child: Center(
              child: Text(
                l10n.transactionTitle,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
