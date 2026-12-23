import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/import_controller.dart';
import '../../app/routes.dart';
import '../../app/providers.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/first_run_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/first_run_scaffold.dart';
import '../../widgets/google_mark.dart';
import '../../widgets/orb.dart';
import '../../widgets/rings.dart';
import 'auth_widgets.dart';
import 'sign_in_controller.dart';
import '../../app/fincy_config.dart';
import '../shell/fincy_snack.dart';
import '../splits/url_opener.dart';

/// First screen for a signed-out user: Truecaller one-tap when the device can,
/// the phone number with a one-time code, Google, and Apple on iPhone.
class SignInPage extends ConsumerStatefulWidget {
  const SignInPage({super.key});

  @override
  ConsumerState<SignInPage> createState() => _SignInPageState();
}

/// The sign-in buttons; the one last pressed shows the spinner while busy.
enum _Method { truecaller, otp, google, apple }

class _SignInPageState extends ConsumerState<SignInPage> {
  final _phone = TextEditingController();
  _Method? _pressed;
  final _referral = TextEditingController();
  late final _termsTap = TapGestureRecognizer()
    ..onTap = () => unawaited(context.push(Routes.terms));
  late final _privacyTap = TapGestureRecognizer()
    ..onTap = () => unawaited(_openPrivacy());
  bool _truecaller = false;
  bool _referralShown = false;

  @override
  void initState() {
    super.initState();
    unawaited(_probe());
  }

  /// Asks Android which number this phone has. Picking one goes straight on
  /// with Truecaller when the device can; closing the picker leaves the
  /// one-tap button and the number field.
  Future<void> _probe() async {
    final controller = ref.read(signInControllerProvider.notifier);
    final available = await controller.truecallerAvailable();
    final hint = await controller.phoneHint();
    if (!mounted) return;
    setState(() => _truecaller = available);
    if (hint == null) return;
    if (_phone.text.isEmpty) _phone.text = hint;
    if (available && !ref.read(signInControllerProvider).busy) {
      setState(() => _pressed = _Method.truecaller);
      unawaited(controller.truecaller());
    }
  }

  @override
  void dispose() {
    _phone.dispose();
    _referral.dispose();
    _termsTap.dispose();
    _privacyTap.dispose();
    super.dispose();
  }

  Future<void> _openPrivacy() async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    var ok = false;
    try {
      ok = await ref.read(urlOpenerProvider)(Uri.parse(FincyConfig.privacyUrl));
    } on Object {
      ok = false;
    }
    if (!ok) showFincySnack(messenger, l10n.aboutLinkFailed);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(signInControllerProvider, (prev, next) {
      // Only this screen, while it is on top, opens the code screen. A wrong
      // code or a resend goes otp -> busy -> otp underneath the code screen
      // and must not push another one.
      if (prev?.phase != SignInPhase.otp &&
          next.phase == SignInPhase.otp &&
          (ModalRoute.of(context)?.isCurrent ?? false)) {
        unawaited(context.push(Routes.otp));
      }
    });
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final colors = context.fincyColors;
    final state = ref.watch(signInControllerProvider);
    final controller = ref.read(signInControllerProvider.notifier);
    final error = signInErrorText(l10n, state.error);
    final enabled = !state.busy;
    final apple = ref.watch(platformProvider) == TargetPlatform.iOS;
    // The pressed button turns into its own progress; screen readers hear
    // "Signing in" once.
    Widget button(
      _Method method,
      String label,
      VoidCallback action, {
      IconData? icon,
      Widget? leading,
      bool iconOnly = false,
      FincyButtonKind kind = FincyButtonKind.secondary,
      bool expand = true,
    }) {
      final busy = state.busy && _pressed == method;
      return Semantics(
        liveRegion: busy,
        label: busy ? l10n.signInBusy : null,
        child: FincyButton(
          label: label,
          icon: icon,
          leading: leading,
          iconOnly: iconOnly,
          kind: kind,
          expand: expand,
          busy: busy,
          onPressed: enabled
              ? () {
                  setState(() => _pressed = method);
                  action();
                }
              : null,
        ),
      );
    }

    TextSpan link(String label, TapGestureRecognizer tap) => TextSpan(
      text: label,
      recognizer: tap,
      style: TextStyle(
        color: colors.accent,
        decoration: TextDecoration.underline,
      ),
    );
    // The sentence around the two links, cut at their places.
    const cut = '\u0000';
    final terms = l10n.signInTerms(cut, cut).split(cut);

    final phone = Row(
      children: [
        Expanded(
          child: AuthField(
            controller: _phone,
            hint: l10n.signInPhoneHint,
            label: l10n.signInPhoneLabel,
            prefix: '+91',
            maxLength: phoneDigits,
            keyboardType: TextInputType.phone,
            autofillHints: const [AutofillHints.telephoneNumberNational],
            formatters: [FilteringTextInputFormatter.digitsOnly],
          ),
        ),
        const SizedBox(width: Space.s8),
        button(
          _Method.otp,
          l10n.signInGetOtp,
          () => controller.sendOtp(_phone.text),
          expand: false,
        ),
      ],
    );
    final divider = Row(
      children: [
        Expanded(child: Divider(color: colors.glassLine)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.s12),
          child: Text(
            l10n.signInOr,
            style: text.bodyMedium!.copyWith(color: colors.text3),
          ),
        ),
        Expanded(child: Divider(color: colors.glassLine)),
      ],
    );

    return FirstRunScaffold(
      hero: FirstRunHero(
        wordmark: true,
        title: l10n.signInTagline1,
        titleStyle: text.headlineMedium,
        subtitle: l10n.signInTagline2,
        rings: Rings(
          animate: ref.watch(ambientMotionProvider),
          size: FirstRunTokens.signInRings,
          center: Orb(
            id: 'guest',
            size: FirstRunTokens.signInOrb,
            label: l10n.appName,
          ),
          satellites: [
            firstRunSatellite(
              FirstRunTokens.signInAngles[0],
              l10n.firstRunSampleBank,
              ring: 2,
            ),
            firstRunSatellite(
              FirstRunTokens.signInAngles[1],
              l10n.firstRunSampleSpend,
              value: l10n.firstRunSampleSpendAmount,
            ),
            firstRunSatellite(
              FirstRunTokens.signInAngles[2],
              l10n.firstRunSampleFriend,
              value: l10n.firstRunSampleFriendAmount,
              teal: true,
            ),
            firstRunSatellite(
              FirstRunTokens.signInAngles[3],
              l10n.firstRunSampleSplit,
            ),
          ],
        ),
      ),
      actions: [
        phone,
        divider,
        // One-tap and Google share a row so the block stays short and the
        // hero above never has to scroll.
        if (_truecaller)
          Row(
            children: [
              Expanded(
                child: button(
                  _Method.truecaller,
                  l10n.signInTruecaller,
                  controller.truecaller,
                  icon: Icons.smartphone_outlined,
                  kind: FincyButtonKind.primary,
                ),
              ),
              const SizedBox(width: Space.s8),
              button(
                _Method.google,
                l10n.signInGoogle,
                controller.google,
                leading: const GoogleMark(),
                iconOnly: true,
                expand: false,
              ),
            ],
          )
        else
          button(
            _Method.google,
            l10n.signInGoogle,
            controller.google,
            leading: const GoogleMark(),
          ),
        if (apple)
          button(
            _Method.apple,
            l10n.signInApple,
            controller.apple,
            icon: Icons.apple,
          ),
        if (_referralShown)
          AuthField(
            controller: _referral,
            hint: l10n.signInReferralField,
            label: l10n.signInReferralField,
            maxLength: 16,
            formatters: [
              FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]')),
            ],
            textStyle: text.bodyLarge,
            onChanged: ref.read(referralInputProvider.notifier).set,
          )
        else
          FincyButton(
            key: const ValueKey('signin-referral-toggle'),
            label: l10n.signInReferralToggle,
            kind: FincyButtonKind.text,
            onPressed: () => setState(() => _referralShown = true),
          ),
        if (error != null) AuthError(error),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: terms[0]),
              link(l10n.signInTermsLink, _termsTap),
              TextSpan(text: terms[1]),
              link(l10n.signInPrivacyLink, _privacyTap),
              TextSpan(text: terms[2]),
            ],
          ),
          textAlign: TextAlign.center,
          style: text.bodySmall!.copyWith(color: colors.text3),
        ),
      ],
    );
  }
}
