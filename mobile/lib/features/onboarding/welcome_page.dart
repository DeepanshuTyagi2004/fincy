import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/import_controller.dart';
import '../../app/onboarding_flag.dart';
import '../../app/providers.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../app/theme/first_run_tokens.dart';
import '../../app/theme/rings_tokens.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/first_run_scaffold.dart';
import '../../widgets/rings.dart';

/// First screen of a first run. On Android it leads to the SMS disclosure; on
/// iPhone there is no SMS step, so it ends the onboarding.
class WelcomePage extends ConsumerWidget {
  const WelcomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return FirstRunScaffold(
      hero: FirstRunHero(
        wordmark: true,
        title: l10n.welcomeTitle,
        subtitle: l10n.welcomeBody,
        rings: Rings(
          animate: ref.watch(ambientMotionProvider),
          size: FirstRunTokens.welcomeRings,
          ringCount: RingTokens.minCount,
          center: const FirstRunDisc(
            icon: Icons.account_balance_wallet_outlined,
            diameter: FirstRunTokens.discSms,
          ),
          satellites: [
            firstRunSatellite(
              FirstRunTokens.welcomeAngles[0],
              l10n.firstRunSampleBank,
            ),
            firstRunSatellite(
              FirstRunTokens.welcomeAngles[1],
              l10n.firstRunSampleSpend,
              value: l10n.firstRunSampleSpendAmount,
            ),
            firstRunSatellite(
              FirstRunTokens.welcomeAngles[2],
              l10n.firstRunSampleSplit,
              teal: true,
            ),
          ],
        ),
      ),
      actions: [
        FincyButton(
          label: l10n.welcomeContinue,
          onPressed: () async {
            if (ref.read(platformProvider) == TargetPlatform.android) {
              await context.push('/onboarding/sms');
              return;
            }
            await markOnboarded(ref.read(keyStoreProvider));
            if (context.mounted) context.go('/home');
          },
        ),
      ],
    );
  }
}
