import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/import_controller.dart';
import '../../app/providers.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/first_run_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../profile/profile_providers.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/dot_arc.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/first_run_scaffold.dart';
import '../../widgets/rings.dart';
import '../../widgets/pill.dart';
import 'auth_widgets.dart';
import 'sign_in_controller.dart';
import 'sign_in_service.dart';

/// The six-digit code screen. The code can arrive by itself (Android reads the
/// SMS; the system fills the field on iPhone); typing it also works. A new
/// code can be asked for after [otpResendSeconds].
///
/// In [reverify] mode the signed-in user confirms their own number again: they
/// type it (the server only ever sends it masked, so nothing is pre-filled),
/// the code goes there, and the page pops with the fresh Firebase ID token.
/// The server checks that the number is the account's.
class OtpPage extends ConsumerStatefulWidget {
  const OtpPage({super.key, this.reverify = false});

  final bool reverify;

  @override
  ConsumerState<OtpPage> createState() => _OtpPageState();
}

class _OtpPageState extends ConsumerState<OtpPage> {
  final _code = TextEditingController();
  final _phone = TextEditingController();
  Timer? _timer;
  int _left = otpResendSeconds;

  NotifierProvider<SignInController, SignInState> get _provider =>
      widget.reverify ? reverifyControllerProvider : signInControllerProvider;

  @override
  void initState() {
    super.initState();
    _startTimer();
    // Not inside the build phase: resetting changes provider state. The
    // re-verify controller outlives the page, so it starts from the number
    // field every time.
    if (widget.reverify) {
      Future.microtask(() {
        if (mounted) ref.read(_provider.notifier).changeNumber();
      });
    }
  }

  Future<void> _sendReverify() async {
    await ref.read(_provider.notifier).sendOtp(_phone.text);
    if (mounted) _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _left = otpResendSeconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_left <= 1) t.cancel();
      setState(() => _left--);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    _phone.dispose();
    super.dispose();
  }

  String get _clock =>
      '${_left ~/ 60}:${(_left % 60).toString().padLeft(2, '0')}';

  Future<void> _resend() async {
    _code.clear();
    _startTimer();
    await ref.read(_provider.notifier).resend();
  }

  void _changed(String value) {
    if (value.length == otpDigits) {
      unawaited(ref.read(_provider.notifier).confirm(value));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final colors = context.fincyColors;
    final state = ref.watch(_provider);
    final controller = ref.read(_provider.notifier);
    final error = signInErrorText(l10n, state.error);
    ref.listen(_provider.select((s) => s.verifiedToken), (_, token) {
      if (token != null) context.pop(token);
    });
    final android = ref.watch(platformProvider) == TargetPlatform.android;
    if (widget.reverify && state.phone == null) {
      return _reverifyEntry(context, state, error);
    }
    final arcLit = (FirstRunTokens.otpArcDots * _left / otpResendSeconds)
        .ceil();
    return FirstRunScaffold(
      top: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Padding(
          padding: const EdgeInsets.only(left: Space.s8, top: Space.s8),
          child: IconButton(
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            icon: const Icon(Icons.arrow_back),
            onPressed: () {
              controller.changeNumber();
              context.pop();
            },
          ),
        ),
      ),
      hero: FirstRunHero(
        centered: false,
        title: widget.reverify ? l10n.reverifyTitle : l10n.otpTitle,
        subtitle: l10n.otpSentTo(state.phone ?? ''),
        rings: Rings(
          animate: ref.watch(ambientMotionProvider),
          size: FirstRunTokens.otpRings,
          center: Stack(
            alignment: Alignment.center,
            children: [
              DotArc(
                total: FirstRunTokens.otpArcDots,
                lit: arcLit,
                teal: arcLit,
                radius: FirstRunTokens.otpArcRadius,
              ),
              if (_left > 0)
                SizedBox(
                  width: FirstRunTokens.otpCenterWidth,
                  child: Text(
                    l10n.otpResendIn(_clock),
                    textAlign: TextAlign.center,
                    style: text.titleMedium!.copyWith(color: colors.text2),
                  ),
                ),
            ],
          ),
          satellites: [
            firstRunSatellite(
              FirstRunTokens.otpAngles[0],
              l10n.firstRunSampleBank,
              teal: true,
            ),
            firstRunSatellite(
              FirstRunTokens.otpAngles[1],
              l10n.firstRunSampleBank2,
            ),
          ],
        ),
      ),
      body: [
        if (android && !state.busy && error == null)
          Center(child: FincyPill(label: l10n.otpAutoRead)),
      ],
      actions: [
        AuthField(
          controller: _code,
          hint: '——————',
          label: l10n.otpFieldLabel,
          maxLength: otpDigits,
          textAlign: TextAlign.center,
          keyboardType: TextInputType.number,
          autofillHints: const [AutofillHints.oneTimeCode],
          formatters: [FilteringTextInputFormatter.digitsOnly],
          textStyle: text.headlineMedium,
          onChanged: _changed,
        ),
        if (state.busy)
          Semantics(
            liveRegion: true,
            label: l10n.signInBusy,
            child: const LinearProgressIndicator(),
          ),
        if (error != null) AuthError(error),
        if (_left == 0)
          FincyButton(
            label: l10n.otpResend,
            kind: FincyButtonKind.secondary,
            onPressed: state.busy ? null : _resend,
          ),
        FincyButton(
          label: l10n.otpVerify,
          onPressed:
              state.busy || state.error == SignInFailureKind.tooManyAttempts
              ? null
              : () => unawaited(controller.confirm(_code.text)),
        ),
        FincyButton(
          label: l10n.otpChangeNumber,
          kind: FincyButtonKind.text,
          onPressed: () {
            controller.changeNumber();
            if (widget.reverify) {
              _code.clear();
            } else {
              context.pop();
            }
          },
        ),
      ],
    );
  }

  /// Re-verify before a code was sent: the field for the account's number.
  Widget _reverifyEntry(
    BuildContext context,
    SignInState state,
    String? error,
  ) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final colors = context.fincyColors;
    final masked = ref.watch(profileProvider).value?.phone;
    return FincyScaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(Space.screen),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: IconButton(
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                icon: const Icon(Icons.arrow_back),
                onPressed: context.pop,
              ),
            ),
            const SizedBox(height: Space.s16),
            Semantics(
              header: true,
              child: Text(l10n.reverifyTitle, style: text.headlineLarge),
            ),
            const SizedBox(height: Space.s8),
            Text(
              l10n.reverifyBody,
              style: text.bodyLarge!.copyWith(color: colors.text2),
            ),
            if (masked != null) ...[
              const SizedBox(height: Space.s8),
              Text(
                l10n.reverifyHint(masked),
                style: text.bodyMedium!.copyWith(color: colors.text3),
              ),
            ],
            const SizedBox(height: Space.s24),
            AuthField(
              controller: _phone,
              hint: l10n.signInPhoneHint,
              label: l10n.signInPhoneLabel,
              prefix: '+91  ',
              maxLength: phoneDigits,
              keyboardType: TextInputType.phone,
              formatters: [FilteringTextInputFormatter.digitsOnly],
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
            const SizedBox(height: Space.s24),
            FincyButton(
              label: l10n.reverifySend,
              onPressed: state.busy ? null : () => unawaited(_sendReverify()),
            ),
          ],
        ),
      ),
    );
  }
}
