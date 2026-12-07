import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/import_controller.dart';
import '../../app/providers.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/first_run_tokens.dart';
import '../../app/theme/rings_tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../profile/profile_providers.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/dot_arc.dart';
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
      top: FirstRunBack(
        onPressed: () {
          controller.changeNumber();
          context.pop();
        },
      ),
      hero: FirstRunHero(
        title: widget.reverify ? l10n.reverifyTitle : l10n.otpTitle,
        subtitle: l10n.otpSentTo(_spaced(state.phone ?? '')),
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
                  child: Semantics(
                    label: l10n.otpResendIn(_clock),
                    excludeSemantics: true,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            l10n.otpResendLabel,
                            style: text.bodySmall!.copyWith(
                              color: colors.text2,
                            ),
                          ),
                          Text(_clock, style: text.displaySmall),
                        ],
                      ),
                    ),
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
        if (error != null) AuthError(error),
        if (_left == 0)
          FincyButton(
            label: l10n.otpResend,
            kind: FincyButtonKind.secondary,
            onPressed: state.busy ? null : _resend,
          ),
        Semantics(
          liveRegion: state.busy,
          label: state.busy ? l10n.signInBusy : null,
          child: FincyButton(
            label: l10n.otpVerify,
            busy: state.busy,
            onPressed: state.error == SignInFailureKind.tooManyAttempts
                ? null
                : () => unawaited(controller.confirm(_code.text)),
          ),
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

  /// Re-verify before a code was sent: the field for the account's number,
  /// in the same frame as the code screen (hero on top, field and button at
  /// the bottom).
  Widget _reverifyEntry(
    BuildContext context,
    SignInState state,
    String? error,
  ) {
    final l10n = AppLocalizations.of(context);
    final masked = ref.watch(profileProvider).value?.phone;
    return FirstRunScaffold(
      top: FirstRunBack(onPressed: context.pop),
      hero: FirstRunHero(
        title: l10n.reverifyTitle,
        subtitle: l10n.reverifyBody,
        rings: Rings(
          animate: ref.watch(ambientMotionProvider),
          size: FirstRunTokens.reverifyRings,
          ringCount: RingTokens.minCount,
          center: const FirstRunDisc(
            icon: Icons.verified_user_outlined,
            diameter: FirstRunTokens.discNotif,
          ),
          satellites: [
            firstRunSatellite(
              FirstRunTokens.pairAngles[0],
              l10n.lockChipPhone,
              teal: true,
            ),
          ],
        ),
      ),
      body: [
        if (masked != null)
          FirstRunText(l10n.reverifyHint(_spaced(masked)), centered: true),
      ],
      actions: [
        AuthField(
          controller: _phone,
          hint: l10n.signInPhoneHint,
          label: l10n.signInPhoneLabel,
          prefix: '+91',
          maxLength: phoneDigits,
          keyboardType: TextInputType.phone,
          formatters: [FilteringTextInputFormatter.digitsOnly],
        ),
        if (error != null) AuthError(error),
        Semantics(
          liveRegion: state.busy,
          label: state.busy ? l10n.signInBusy : null,
          child: FincyButton(
            label: l10n.reverifySend,
            busy: state.busy,
            onPressed: () => unawaited(_sendReverify()),
          ),
        ),
      ],
    );
  }
}

/// An Indian number as people read it: `+91 98765 43210`. Anything else
/// (a masked number, another country) stays as it is.
String _spaced(String phone) {
  final m = RegExp(r'^\+91(\d{5})(\d{5})$').firstMatch(phone);
  return m == null ? phone : '+91 ${m[1]} ${m[2]}';
}
