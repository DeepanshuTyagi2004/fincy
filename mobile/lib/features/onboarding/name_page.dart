import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/api/api_providers.dart';
import '../../app/auth/auth_state.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../auth/auth_widgets.dart';
import '../auth/sign_in_controller.dart';
import 'onboarding_flow.dart';
import 'onboarding_layout.dart';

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
    return OnboardingLayout(
      title: l10n.nameTitle,
      content: [
        OnboardingText(l10n.nameBody),
        const SizedBox(height: Space.s24),
        AuthField(
          controller: _name,
          hint: l10n.nameField,
          label: l10n.nameField,
          maxLength: nameMaxLength,
          autofillHints: const [AutofillHints.givenName],
          onChanged: (_) => setState(() => _failed = false),
        ),
        if (_failed) ...[
          const SizedBox(height: Space.s12),
          AuthError(l10n.nameSaveFailed),
        ],
      ],
      actions: [
        FincyButton(
          label: l10n.nameContinue,
          onPressed: _busy || _name.text.trim().isEmpty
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
