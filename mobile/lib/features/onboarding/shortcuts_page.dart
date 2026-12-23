import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'step_top.dart';
import '../../app/auth/auth_state.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/first_run_scaffold.dart';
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
      top: const StepTop(OnboardingStep.shortcuts),
      hero: FirstRunHero(
        title: l10n.shortcutsTitle,
        subtitle: l10n.shortcutsBody,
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
          kind: FincyButtonKind.text,
          onPressed: () => unawaited(next()),
        ),
      ],
    );
  }
}
