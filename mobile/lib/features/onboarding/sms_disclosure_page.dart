import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/auth/auth_state.dart';
import '../../app/import_controller.dart';
import '../../app/onboarding_flag.dart';
import '../../app/providers.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../platform/contract.g.dart' show SmsPermissionStateMsg;
import '../../widgets/fincy_button.dart';
import '../../widgets/first_run_scaffold.dart';
import '../../widgets/reveal.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/first_run_tokens.dart';
import 'notification_access_copy.dart' show DisclosureCopy;
import 'step_top.dart';
import 'onboarding_flow.dart';

/// The prominent disclosure that comes right before the system SMS prompt
/// (`GOOGLE_PLAY_COMPLIANCE.md` §2.3). "Allow SMS access" is the only thing
/// that asks for the permission; "Not now" leaves a usable app.
///
/// With [step] the page is part of the sign-up flow: it moves to the next step
/// instead of Home or the import screen.
class SmsDisclosurePage extends ConsumerStatefulWidget {
  const SmsDisclosurePage({super.key, this.step});

  final OnboardingStep? step;

  @override
  ConsumerState<SmsDisclosurePage> createState() => _SmsDisclosurePageState();
}

class _SmsDisclosurePageState extends ConsumerState<SmsDisclosurePage> {
  SmsPermissionStateMsg? _permission;
  bool _declined = false;
  bool _failed = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final state = await ref
          .read(importControllerProvider.notifier)
          .permission();
      if (mounted) setState(() => _permission = state);
    } on Object {
      // Unknown: the page then offers the normal "Allow SMS access".
    }
  }

  Future<void> _allow() async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    final controller = ref.read(importControllerProvider.notifier);
    final SmsPermissionStateMsg result;
    try {
      result = await controller.requestPermission();
    } on Object {
      if (mounted) {
        setState(() {
          _busy = false;
          _failed = true;
        });
      }
      return;
    }
    if (result == SmsPermissionStateMsg.granted) {
      // The controller ends the first-run flow once it sees the grant.
      unawaited(controller.start());
      await _granted();
      return;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _declined = true;
      _permission = result;
    });
  }

  /// Access is on: on to the import screen, or the next sign-up step.
  Future<void> _granted() async {
    final step = widget.step;
    if (step != null) {
      await ref.read(onboardingFlowProvider).advance(step);
    } else if (mounted) {
      context.go('/onboarding/import');
    }
  }

  Future<void> _notNow() async {
    final step = widget.step;
    if (step != null) {
      await ref.read(onboardingFlowProvider).advance(step);
      return;
    }
    await markOnboarded(ref.read(keyStoreProvider));
    if (mounted) context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    // Access granted in system settings (Open settings, then back to the app):
    // the resume check sees it and the page moves on to the import.
    ref.listen(smsPermissionGrantedProvider, (_, granted) {
      if (granted == true) unawaited(_granted());
    });
    final l10n = AppLocalizations.of(context);
    final permanent = _permission == SmsPermissionStateMsg.permanentlyDenied;
    final note = _failed
        ? l10n.disclosureFailed
        : permanent
        ? l10n.disclosurePermanent
        : _declined
        ? l10n.disclosureDeclined
        : null;
    final step = widget.step;
    return FirstRunScaffold(
      top: step == null ? null : StepTop(step),
      hero: FirstRunSilkCard(
        minHeight: FirstRunTokens.promiseCardHeight,
        children: [
          const Align(
            alignment: AlignmentDirectional.centerStart,
            child: Icon(Icons.shield_outlined, size: FirstRunTokens.cardGlyph),
          ),
          const SizedBox(height: Space.s24),
          FirstRunHero(
            title: l10n.disclosurePromise,
            color: FirstRunSilkCard.ink,
          ),
        ],
      ),
      body: [
        Semantics(
          header: true,
          child: Text(
            l10n.disclosureTitle,
            style: FincyType.heading.copyWith(color: context.fincyColors.text),
          ),
        ),
        const SizedBox(height: Space.s8),
        DisclosureCopy(
          main: [l10n.disclosureReads, l10n.disclosureIgnores],
          fine: [
            '${l10n.disclosureStays} ${l10n.disclosureLeaves} '
                '${l10n.disclosureAlerts}',
          ],
        ),
        Reveal(
          child: note != null
              ? Padding(
                  padding: const EdgeInsets.only(top: Space.s12),
                  child: FirstRunText(note, liveRegion: true),
                )
              : null,
        ),
      ],
      actions: [
        if (permanent)
          FincyButton(
            label: l10n.disclosureOpenSettings,
            onPressed: () => unawaited(
              ref.read(importControllerProvider.notifier).openSettings(),
            ),
          )
        else
          FincyButton(
            label: l10n.disclosureAllow,
            busy: _busy,
            onPressed: _allow,
          ),
        FincyButton(
          label: l10n.disclosureNotNow,
          kind: FincyButtonKind.text,
          onPressed: _notNow,
        ),
      ],
    );
  }
}
