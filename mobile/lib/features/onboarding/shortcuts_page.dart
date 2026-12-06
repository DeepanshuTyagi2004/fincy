import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/auth/auth_state.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import 'onboarding_flow.dart';
import 'onboarding_layout.dart';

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
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    return OnboardingLayout(
      title: l10n.shortcutsTitle,
      content: [
        OnboardingText(l10n.shortcutsBody),
        const SizedBox(height: Space.s16),
        for (final (i, (title, body)) in steps.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.s16),
            child: Semantics(
              container: true,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ExcludeSemantics(
                    child: CircleAvatar(
                      radius: Space.s12,
                      backgroundColor: colors.accentSoft,
                      child: Text(
                        '${i + 1}',
                        style: text.labelLarge!.copyWith(color: colors.accent),
                      ),
                    ),
                  ),
                  const SizedBox(width: Space.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: text.titleMedium),
                        Text(
                          body,
                          style: text.bodyMedium!.copyWith(color: colors.text2),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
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
