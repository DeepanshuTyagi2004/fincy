import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/import_controller.dart';
import '../../app/onboarding_flag.dart';
import '../../app/providers.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import 'onboarding_layout.dart';

/// First screen of a first run. On Android it leads to the SMS disclosure; on
/// iPhone there is no SMS step, so it ends the onboarding.
class WelcomePage extends ConsumerWidget {
  const WelcomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return OnboardingLayout(
      title: l10n.welcomeTitle,
      content: [OnboardingText(l10n.welcomeBody)],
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
