import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/auth/auth_state.dart';
import '../../app/gmail/gmail_link.dart';
import '../../app/providers.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/first_run_tokens.dart';
import '../../app/theme/rings_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/first_run_scaffold.dart';
import '../../widgets/rings.dart';
import 'onboarding_flow.dart';
import 'sms_disclosure_page.dart' show DisclosurePoint;

/// The prominent disclosure that comes right before Google's consent screen
/// for Gmail (`GOOGLE_PLAY_COMPLIANCE.md`). "Link Gmail" is the only thing
/// that opens Google's screen; "Not now" leaves a usable app.
class EmailPage extends ConsumerStatefulWidget {
  const EmailPage({super.key});

  @override
  ConsumerState<EmailPage> createState() => _EmailPageState();
}

class _EmailPageState extends ConsumerState<EmailPage> {
  bool _busy = false;
  String? _note;

  Future<void> _link() async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _note = null;
    });
    final bool linked;
    try {
      linked = await ref.read(gmailLinkProvider).link();
    } on Object {
      if (mounted) {
        setState(() {
          _busy = false;
          _note = l10n.emailFailed;
        });
      }
      return;
    }
    if (!mounted) return;
    if (linked) {
      await _next();
    } else {
      setState(() {
        _busy = false;
        _note = l10n.emailCancelled;
      });
    }
  }

  Future<void> _next() =>
      ref.read(onboardingFlowProvider).advance(OnboardingStep.email);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final colors = context.fincyColors;
    final note = _note;
    return FirstRunScaffold(
      hero: FirstRunHero(
        title: l10n.emailTitle,
        titleStyle: text.headlineMedium,
        rings: Rings(
          animate: ref.watch(ambientMotionProvider),
          size: FirstRunTokens.smsRings,
          ringCount: RingTokens.minCount,
          center: const FirstRunDisc(
            icon: Icons.mail_outline,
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
              FirstRunTokens.chipAngles[2],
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
          l10n.emailReadsHead,
          l10n.emailReads,
          colors.accent,
        ),
        DisclosurePoint(
          Icons.phone_android_outlined,
          l10n.emailStaysHead,
          l10n.emailStays,
          colors.accent,
        ),
        FincyCard(
          radius: Radii.tile,
          padding: FincyCard.inset,
          child: Text(
            l10n.emailUnlinkNote,
            style: text.bodySmall!.copyWith(color: colors.text2),
          ),
        ),
        if (note != null) ...[
          const SizedBox(height: Space.s12),
          FirstRunText(note, liveRegion: true),
        ],
      ],
      actions: [
        FincyButton(label: l10n.emailLink, busy: _busy, onPressed: _link),
        FincyButton(
          label: l10n.emailNotNow,
          kind: FincyButtonKind.text,
          onPressed: _busy ? null : _next,
        ),
      ],
    );
  }
}
