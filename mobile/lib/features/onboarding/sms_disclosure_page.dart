import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/auth/auth_state.dart';
import '../../app/import_controller.dart';
import '../../app/onboarding_flag.dart';
import '../../app/providers.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/first_run_tokens.dart';
import '../../app/theme/rings_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../platform/contract.g.dart' show SmsPermissionStateMsg;
import '../../widgets/fincy_button.dart';
import '../../widgets/first_run_scaffold.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/rings.dart';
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
    final text = Theme.of(context).textTheme;
    final colors = context.fincyColors;
    return FirstRunScaffold(
      hero: FirstRunHero(
        title: l10n.disclosureTitle,
        titleStyle: text.headlineMedium,
        rings: Rings(
          animate: ref.watch(ambientMotionProvider),
          size: FirstRunTokens.smsRings,
          ringCount: RingTokens.minCount,
          center: const FirstRunDisc(
            icon: Icons.sms_outlined,
            diameter: FirstRunTokens.discSms,
          ),
          satellites: [
            firstRunSatellite(
              FirstRunTokens.chipAngles[0],
              l10n.disclosureChipBank,
              teal: true,
              ring: 2,
            ),
            firstRunSatellite(
              FirstRunTokens.chipAngles[1],
              l10n.disclosureChipOtp,
              ring: 2,
            ),
            firstRunSatellite(
              FirstRunTokens.chipAngles[2],
              l10n.disclosureChipChats,
              ring: 2,
            ),
            firstRunSatellite(
              FirstRunTokens.chipAngles[3],
              l10n.lockChipPhone,
              teal: true,
              ring: 2,
            ),
          ],
        ),
      ),
      body: [
        DisclosurePoint(
          Icons.check_circle_outline,
          l10n.disclosureReadsHead,
          l10n.disclosureReads,
          colors.accent,
        ),
        DisclosurePoint(
          Icons.block,
          l10n.disclosureNeverHead,
          l10n.disclosureIgnores,
          colors.text2,
        ),
        FincyCard(
          radius: Radii.tile,
          padding: FincyCard.inset,
          child: Text(
            '${l10n.disclosureStays} ${l10n.disclosureLeaves} '
            '${l10n.disclosureAlerts}',
            style: text.bodySmall!.copyWith(color: colors.text2),
          ),
        ),
        if (note != null) ...[
          const SizedBox(height: Space.s12),
          FirstRunText(note, liveRegion: true),
        ],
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

/// One disclosure group (shared with the notification-access and Gmail
/// disclosures): a coloured glyph, a bold heading and a sentence, on glass.
class DisclosurePoint extends StatelessWidget {
  const DisclosurePoint(
    this.icon,
    this.head,
    this.text,
    this.tint, {
    super.key,
  });

  final IconData icon;
  final String head;
  final String text;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final style = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s12),
      child: FincyCard(
        radius: Radii.tile,
        padding: FincyCard.inset,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(
              child: Icon(icon, size: Sizes.tileIcon, color: tint),
            ),
            const SizedBox(width: Space.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(head, style: style.titleMedium),
                  Text(
                    text,
                    style: style.bodyMedium!.copyWith(color: colors.text2),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
