import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/auth/auth_state.dart';
import '../../app/providers.dart';
import '../../app/theme/first_run_tokens.dart';
import '../../app/theme/rings_tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/first_run_scaffold.dart';
import '../../widgets/rings.dart';
import 'onboarding_flow.dart';

/// iPhone only: how a Shortcut hands each bank SMS to Fincy
/// (`IOS_INGESTION.md`). Instructions only; the App Intent is a later task.
class ShortcutsPage extends ConsumerWidget {
  const ShortcutsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    Future<void> next() =>
        ref.read(onboardingFlowProvider).advance(OnboardingStep.shortcuts);
    final steps = [
      (l10n.shortcutsStep1, l10n.shortcutsStep1Body),
      (l10n.shortcutsStep2, l10n.shortcutsStep2Body),
      (l10n.shortcutsStep3, l10n.shortcutsStep3Body),
    ];
    return FirstRunScaffold(
      hero: FirstRunHero(
        centered: false,
        title: l10n.shortcutsTitle,
        subtitle: l10n.shortcutsBody,
        rings: Rings(
          animate: ref.watch(ambientMotionProvider),
          size: FirstRunTokens.shortcutsRings,
          ringCount: RingTokens.minCount,
          center: const FirstRunDisc(
            icon: Icons.swap_horiz,
            diameter: FirstRunTokens.discShortcuts,
          ),
          satellites: [
            firstRunSatellite(
              FirstRunTokens.pairAngles[0],
              l10n.shortcutsChipSms,
              teal: true,
            ),
            firstRunSatellite(FirstRunTokens.pairAngles[1], l10n.appName),
          ],
        ),
      ),
      body: [
        for (final (i, (title, body)) in steps.indexed)
          FirstRunRow(number: i + 1, title: title, body: body),
      ],
      actions: [
        FincyButton(
          label: l10n.shortcutsDone,
          onPressed: () => unawaited(next()),
        ),
        FincyButton(
          label: l10n.shortcutsLater,
          kind: FincyButtonKind.secondary,
          onPressed: () => unawaited(next()),
        ),
      ],
    );
  }
}
