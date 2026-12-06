import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart' show ImportProgress;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/auth/auth_state.dart';
import '../../app/import_controller.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import 'onboarding_flow.dart';
import 'onboarding_layout.dart';

/// Progress of the history import right after SMS access is granted. The
/// import belongs to the app-scoped controller, so leaving this page never
/// stops it.
///
/// With [step] the page is the last sign-up step: its button ends the first
/// run instead of going Home directly.
class ImportPage extends ConsumerWidget {
  const ImportPage({super.key, this.step});

  final OnboardingStep? step;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final status = ref.watch(importControllerProvider);
    final controller = ref.read(importControllerProvider.notifier);
    final progress = switch (status) {
      ImportRunning(:final progress) || ImportDone(:final progress) => progress,
      _ => null,
    };
    final reduced = MediaQuery.disableAnimationsOf(context);
    final colors = context.fincyColors;

    final title = switch (status) {
      ImportDone() => l10n.importTitleDone,
      ImportFailed() => l10n.importFailedTitle,
      ImportPermissionMissing() => l10n.importPermissionTitle,
      _ => l10n.importTitleRunning,
    };
    final running = status is ImportIdle || status is ImportRunning;

    return OnboardingLayout(
      title: title,
      content: [
        if (running && !reduced)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.s16),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: ExcludeSemantics(
                child: SizedBox.square(
                  dimension: Sizes.spinner,
                  child: CircularProgressIndicator(
                    strokeWidth: Sizes.spinnerStroke,
                    color: colors.accent,
                  ),
                ),
              ),
            ),
          ),
        if (progress != null) _Progress(progress),
        if (running) OnboardingText(l10n.importHint),
        if (status is ImportFailed) OnboardingText(l10n.importFailedMessage),
        if (status is ImportPermissionMissing)
          OnboardingText(l10n.importPermissionMessage),
      ],
      actions: [
        if (status is ImportFailed)
          FincyButton(
            label: l10n.importRetry,
            kind: FincyButtonKind.secondary,
            onPressed: () => unawaited(controller.start()),
          ),
        // In the sign-up flow the SMS step is behind us; the redirect would
        // send this button straight back.
        if (status is ImportPermissionMissing && step == null)
          FincyButton(
            label: l10n.disclosureAllow,
            kind: FincyButtonKind.secondary,
            onPressed: () => context.go('/onboarding/sms'),
          ),
        FincyButton(
          label: l10n.importContinue,
          onPressed: () => step == null
              ? context.go('/home')
              : unawaited(ref.read(onboardingFlowProvider).advance(step!)),
        ),
      ],
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress(this.progress);

  final ImportProgress progress;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s16),
      child: Text(
        l10n.importProgress(progress.scanned, progress.parsed),
        style: Theme.of(context).textTheme.titleMedium,
      ),
    );
  }
}
