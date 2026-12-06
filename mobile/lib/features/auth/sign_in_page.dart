import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/import_controller.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/orb.dart';
import 'auth_widgets.dart';
import 'sign_in_controller.dart';

/// First screen for a signed-out user: Truecaller one-tap when the device can,
/// the phone number with a one-time code, Google, and Apple on iPhone.
class SignInPage extends ConsumerStatefulWidget {
  const SignInPage({super.key});

  @override
  ConsumerState<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends ConsumerState<SignInPage> {
  final _phone = TextEditingController();
  final _referral = TextEditingController();
  bool _truecaller = false;
  bool _referralShown = false;

  @override
  void initState() {
    super.initState();
    unawaited(_probe());
  }

  Future<void> _probe() async {
    final controller = ref.read(signInControllerProvider.notifier);
    final available = await controller.truecallerAvailable();
    final hint = await controller.phoneHint();
    if (!mounted) return;
    setState(() => _truecaller = available);
    if (hint != null && _phone.text.isEmpty) _phone.text = hint;
  }

  @override
  void dispose() {
    _phone.dispose();
    _referral.dispose();
    super.dispose();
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
    return FincyScaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(Space.screen),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: Space.s32),
            Center(
              child: Orb(id: 'guest', size: Sizes.heroOrb, label: l10n.appName),
            ),
            const SizedBox(height: Space.s24),
            Semantics(
              header: true,
              child: Text(
                l10n.signInTagline1,
                textAlign: TextAlign.center,
                style: text.headlineMedium,
              ),
            ),
            Text(
              l10n.signInTagline2,
              textAlign: TextAlign.center,
              style: text.headlineMedium!.copyWith(color: colors.text2),
            ),
            const SizedBox(height: Space.s32),
            if (_truecaller) ...[
              FincyButton(
                label: l10n.signInTruecaller,
                icon: Icons.smartphone_outlined,
                onPressed: enabled ? controller.truecaller : null,
              ),
              const SizedBox(height: Space.s12),
            ],
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: AuthField(
                    controller: _phone,
                    hint: l10n.signInPhoneHint,
                    label: l10n.signInPhoneLabel,
                    prefix: '+91  ',
                    maxLength: phoneDigits,
                    keyboardType: TextInputType.phone,
                    autofillHints: const [
                      AutofillHints.telephoneNumberNational,
                    ],
                    formatters: [FilteringTextInputFormatter.digitsOnly],
                  ),
                ),
                const SizedBox(width: Space.s8),
                FincyButton(
                  label: l10n.signInGetOtp,
                  expand: false,
                  kind: FincyButtonKind.secondary,
                  onPressed: enabled
                      ? () => controller.sendOtp(_phone.text)
                      : null,
                ),
              ],
            ),
            const SizedBox(height: Space.s16),
            Center(
              child: Text(
                l10n.signInOr,
                style: text.bodyMedium!.copyWith(color: colors.text3),
              ),
            ),
            const SizedBox(height: Space.s16),
            FincyButton(
              label: l10n.signInGoogle,
              kind: FincyButtonKind.secondary,
              onPressed: enabled ? controller.google : null,
            ),
            if (apple) ...[
              const SizedBox(height: Space.s12),
              FincyButton(
                label: l10n.signInApple,
                icon: Icons.apple,
                kind: FincyButtonKind.secondary,
                onPressed: enabled ? controller.apple : null,
              ),
            ],
            const SizedBox(height: Space.s8),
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
            if (state.busy)
              Semantics(
                liveRegion: true,
                label: l10n.signInBusy,
                child: const Padding(
                  padding: EdgeInsets.only(top: Space.s16),
                  child: LinearProgressIndicator(),
                ),
              ),
            if (error != null) ...[
              const SizedBox(height: Space.s16),
              AuthError(error),
            ],
            const SizedBox(height: Space.s16),
            Text(
              l10n.signInTerms,
              textAlign: TextAlign.center,
              style: text.bodySmall!.copyWith(color: colors.text3),
            ),
          ],
        ),
      ),
    );
  }
}
