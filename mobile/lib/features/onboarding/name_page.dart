import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/auth/auth_state.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/first_run_scaffold.dart';
import '../../widgets/reveal.dart';
import '../auth/auth_widgets.dart';
import '../auth/sign_in_controller.dart';
import '../profile/profile_providers.dart';
import 'onboarding_flow.dart';
import 'step_top.dart';

/// The name step, pre-filled from the provider (or the server). Saving it can
/// fail; the user can always skip it and set it later in the profile.
class NamePage extends ConsumerStatefulWidget {
  const NamePage({super.key});

  @override
  ConsumerState<NamePage> createState() => _NamePageState();
}

class _NamePageState extends ConsumerState<NamePage> {
  late final _name = TextEditingController(
    text: ref.read(signedInNameProvider) ?? '',
  );
  bool _busy = false;
  bool _failed = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      // Through the profile, so the greeting and the engine see it at once.
      await ref.read(profileProvider.notifier).save({'name': name});
    } on Object {
      if (mounted) {
        setState(() {
          _busy = false;
          _failed = true;
        });
      }
      return;
    }
    await ref.read(onboardingFlowProvider).advance(OnboardingStep.name);
  }

  Future<void> _skip() =>
      ref.read(onboardingFlowProvider).advance(OnboardingStep.name);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FirstRunScaffold(
      top: const StepTop(OnboardingStep.name),
      foldTop: true,
      hero: FirstRunHero(title: l10n.nameTitle, subtitle: l10n.nameBody),
      body: [
        AuthField(
          controller: _name,
          hint: l10n.nameField,
          label: l10n.nameField,
          maxLength: nameMaxLength,
          autofillHints: const [AutofillHints.givenName],
          onChanged: (_) => setState(() => _failed = false),
        ),
        Reveal(
          child: _failed
              ? Padding(
                  padding: const EdgeInsets.only(top: Space.s8),
                  child: AuthError(l10n.nameSaveFailed),
                )
              : null,
        ),
      ],
      actions: [
        FincyButton(
          label: l10n.nameContinue,
          busy: _busy,
          onPressed: _name.text.trim().isEmpty
              ? null
              : () => unawaited(_next()),
        ),
        FincyButton(
          label: l10n.nameSkip,
          kind: FincyButtonKind.text,
          onPressed: _busy ? null : () => unawaited(_skip()),
        ),
      ],
    );
  }
}
