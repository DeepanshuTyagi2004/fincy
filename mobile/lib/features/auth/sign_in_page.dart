import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/import_controller.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/first_run_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/first_run_scaffold.dart';
import '../../widgets/google_mark.dart';
import '../../widgets/morph.dart';
import '../../widgets/reveal.dart';
import '../../widgets/silk.dart';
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
    final colors = context.fincyColors;
    final state = ref.watch(signInControllerProvider);
    final controller = ref.read(signInControllerProvider.notifier);
    final error = signInErrorText(l10n, state.error);
    final enabled = !state.busy;
    final apple = ref.watch(platformProvider) == TargetPlatform.iOS;
    // One button per way in besides the phone number.
    final ways = <_Way>[
      if (_truecaller)
        (
          method: _Method.truecaller,
          full: l10n.signInTruecaller,
          icon: Icons.smartphone_outlined,
          mark: null,
          run: controller.truecaller,
        ),
      (
        method: _Method.google,
        full: l10n.signInGoogle,
        icon: null,
        mark: const GoogleMark(),
        run: controller.google,
      ),
      if (apple)
        (
          method: _Method.apple,
          full: l10n.signInApple,
          icon: Icons.apple,
          mark: null,
          run: controller.apple,
        ),
    ];
    // One under the other: Google and Apple ask for their full wording.

    VoidCallback? press(_Method method, VoidCallback action) => enabled
        ? () {
            setState(() => _pressed = method);
            action();
          }
        : null;

    // The pressed button turns into its own progress; screen readers hear
    // "Signing in" once.
    Widget button(
      _Method method,
      String label,
      VoidCallback action, {
      IconData? icon,
      Widget? leading,
      FincyButtonKind kind = FincyButtonKind.secondary,
    }) {
      final busy = state.busy && _pressed == method;
      return Semantics(
        liveRegion: busy,
        label: busy ? l10n.signInBusy : null,
        child: FincyButton(
          label: label,
          icon: icon,
          leading: leading,
          kind: kind,
          busy: busy,
          onPressed: press(method, action),
        ),
      );
    }

    TextSpan link(String label, TapGestureRecognizer tap) => TextSpan(
      text: label,
      recognizer: tap,
      style: TextStyle(
        color: colors.text,
        decoration: TextDecoration.underline,
      ),
    );
    // The sentence around the two links, cut at their places.
    const cut = '\u0000';
    final terms = l10n.signInTerms(cut, cut).split(cut);

    // Large text needs the room the silk would take, and so does each button
    // past the first.
    final drop = stackButtons(context)
        ? 0.0
        : FirstRunTokens.headlineDrop - Space.s48 * (ways.length - 1);

    return FirstRunScaffold(
      backdrop: const _Backdrop(),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The headline glides up when another way in turns up.
          MorphSize(child: SizedBox(height: drop)),
          FirstRunHero(title: l10n.signInTagline2, titleStyle: FincyType.say48),
        ],
      ),
      body: [
        AuthField(
          controller: _phone,
          hint: l10n.signInPhoneHint,
          label: l10n.signInPhoneLabel,
          placeholder: l10n.signInPhoneDigits,
          prefix: '+91',
          maxLength: phoneDigits,
          keyboardType: TextInputType.phone,
          autofillHints: const [AutofillHints.telephoneNumberNational],
          formatters: [FilteringTextInputFormatter.digitsOnly],
        ),
        const SizedBox(height: Space.s16),
        button(
          _Method.otp,
          l10n.signInGetOtp,
          () => controller.sendOtp(_phone.text),
          kind: FincyButtonKind.primary,
        ),
        const SizedBox(height: Space.s12),
        MorphSize(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, w) in ways.indexed) ...[
                if (i > 0) const SizedBox(height: Space.s8),
                button(w.method, w.full, w.run, icon: w.icon, leading: w.mark),
              ],
            ],
          ),
        ),
        const SizedBox(height: Space.s8),
        Morph(
          child: KeyedSubtree(
            key: ValueKey(_referralShown),
            child: _referralShown
                ? AuthField(
                    controller: _referral,
                    hint: l10n.signInReferralField,
                    label: l10n.signInReferralField,
                    maxLength: 16,
                    formatters: [
                      FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]')),
                    ],
                    onChanged: ref.read(referralInputProvider.notifier).set,
                  )
                : FincyButton(
                    key: const ValueKey('signin-referral-toggle'),
                    label: l10n.signInReferralToggle,
                    kind: FincyButtonKind.text,
                    onPressed: () => setState(() => _referralShown = true),
                  ),
          ),
        ),
        Reveal(
          child: error == null
              ? null
              : Padding(
                  padding: const EdgeInsets.only(top: Space.s8),
                  child: AuthError(error),
                ),
        ),
      ],
      actions: [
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
          style: FincyType.s.copyWith(color: colors.soft),
        ),
      ],
    );
  }
}

typedef _Way = ({
  _Method method,
  String full,
  IconData? icon,
  Widget? mark,
  VoidCallback run,
});

/// Quiet silk behind the headline, gone before the field.
class _Backdrop extends StatelessWidget {
  const _Backdrop();

  @override
  Widget build(BuildContext context) {
    final page = context.fincyColors.page;
    return Align(
      alignment: Alignment.topCenter,
      child: SizedBox(
        height: FirstRunTokens.backdropHeight,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const Opacity(
              opacity: FirstRunTokens.backdropOpacity,
              child: Silk(cover: true),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [page.withValues(alpha: 0), page],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
