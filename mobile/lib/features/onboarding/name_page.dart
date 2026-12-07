import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/api/api_providers.dart';
import '../../app/auth/auth_state.dart';
import '../../app/providers.dart';
import '../../app/theme/first_run_tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/first_run_scaffold.dart';
import '../../widgets/orb.dart';
import '../../widgets/rings.dart';
import '../auth/auth_widgets.dart';
import '../auth/sign_in_controller.dart';
import 'onboarding_flow.dart';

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
      await ref.read(apiClientProvider).patch('/v1/me', body: {'name': name});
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
      hero: FirstRunHero(
        title: l10n.nameTitle,
        subtitle: l10n.nameBody,
        rings: Rings(
          animate: ref.watch(ambientMotionProvider),
          size: FirstRunTokens.nameRings,
          center: const Orb(id: 'guest', size: FirstRunTokens.nameOrb),
          satellites: [
            firstRunSatellite(
              FirstRunTokens.nameAngles[0],
              l10n.firstRunSampleFriend,
              teal: true,
            ),
            firstRunSatellite(
              FirstRunTokens.nameAngles[1],
              l10n.firstRunSampleFriend2,
            ),
            firstRunSatellite(
              FirstRunTokens.nameAngles[2],
              l10n.firstRunSampleSplit,
            ),
          ],
        ),
      ),
      actions: [
        AuthField(
          controller: _name,
          hint: l10n.nameField,
          label: l10n.nameField,
          maxLength: nameMaxLength,
          autofillHints: const [AutofillHints.givenName],
          onChanged: (_) => setState(() => _failed = false),
        ),
        if (_failed) AuthError(l10n.nameSaveFailed),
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
