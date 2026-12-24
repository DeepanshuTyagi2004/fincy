import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/full_screen_gate.dart';
import '../../widgets/screen_header.dart';
import 'split_gate.dart';

/// The free-plan wait when the server asks for it at save time: counts 10
/// seconds, then pops the ticket so the split can be saved with `waited: true`.
/// Popping without a ticket cancels the save.
class CountdownPage extends StatelessWidget {
  const CountdownPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: context.fincyColors.bg,
      body: FullScreenGate(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: FincyBackButton(onPressed: () => context.pop()),
              ),
              const SizedBox(height: Space.s16),
              SplitWaitView(
                continueLabel: l10n.splitsSave,
                thenLabel: l10n.splitsWaitThenSave,
                onPremium: () => context.push(Routes.paywall),
                onResult: (ticket) => context.pop(ticket),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
