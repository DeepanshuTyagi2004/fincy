import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/fincy_type.dart';
import '../../app/theme/first_run_tokens.dart';
import 'notification_access_copy.dart' show DisclosureCopy;
import 'step_top.dart';
import '../../app/auth/auth_state.dart';
import '../../app/gmail/gmail_link.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/first_run_scaffold.dart';
import '../../widgets/reveal.dart';
import 'onboarding_flow.dart';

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
    final note = _note;
    return FirstRunScaffold(
      top: const StepTop(OnboardingStep.email),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _Envelope(),
          const SizedBox(height: Space.s24),
          FirstRunHero(title: l10n.emailTitle),
        ],
      ),
      body: [
        DisclosureCopy(
          main: [l10n.emailReads, l10n.emailStays],
          fine: [l10n.emailUnlinkNote],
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

/// A drawing of a bank email and the payment made of it. All made up.
class _Envelope extends StatelessWidget {
  const _Envelope();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final soft = FincyType.s.copyWith(color: colors.soft);
    return ExcludeSemantics(
      child: Column(
        children: [
          Text(l10n.emailSampleLabel, style: soft),
          const SizedBox(height: Space.s8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(Space.s16),
            decoration: BoxDecoration(
              border: Border.all(color: colors.line),
              borderRadius: BorderRadius.circular(Radii.tile),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.emailSampleFrom, style: soft),
                const SizedBox(height: Space.s4),
                Text(
                  l10n.emailSampleSubject,
                  style: FincyType.body.copyWith(color: colors.text),
                ),
              ],
            ),
          ),
          SizedBox(
            height: FirstRunTokens.envelopeLine,
            child: VerticalDivider(color: colors.faint),
          ),
          Text(
            l10n.emailSampleAmount,
            style: FincyType.n44.copyWith(color: colors.text),
          ),
          Text(l10n.emailSamplePayee, style: soft),
        ],
      ),
    );
  }
}
