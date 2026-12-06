import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/import_controller.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/pill.dart';
import 'auth_widgets.dart';
import 'sign_in_controller.dart';
import 'sign_in_service.dart';

/// The six-digit code screen. The code can arrive by itself (Android reads the
/// SMS; the system fills the field on iPhone); typing it also works. A new
/// code can be asked for after [otpResendSeconds].
///
/// In [reverify] mode the signed-in user confirms their own number again: the
/// code goes to the number on their profile (no field to change it), and the
/// page pops with the fresh Firebase ID token.
class OtpPage extends ConsumerStatefulWidget {
  const OtpPage({super.key, this.reverify = false});

  final bool reverify;

  @override
  ConsumerState<OtpPage> createState() => _OtpPageState();
}

class _OtpPageState extends ConsumerState<OtpPage> {
  final _code = TextEditingController();
  Timer? _timer;
  int _left = otpResendSeconds;

  NotifierProvider<SignInController, SignInState> get _provider =>
      widget.reverify ? reverifyControllerProvider : signInControllerProvider;

  @override
  void initState() {
    super.initState();
    _startTimer();
    // Not inside the build phase: starting changes provider state.
    if (widget.reverify) {
      Future.microtask(() {
        if (mounted) unawaited(ref.read(_provider.notifier).startReverify());
      });
    }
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
                onPressed: () {
                  controller.changeNumber();
                  context.pop();
                },
              ),
            ),
            const SizedBox(height: Space.s16),
            Semantics(
              header: true,
              child: Text(
                widget.reverify ? l10n.reverifyTitle : l10n.otpTitle,
                style: text.headlineLarge,
              ),
            ),
            const SizedBox(height: Space.s8),
            Text(
              l10n.otpSentTo(state.phone ?? ''),
              style: text.bodyLarge!.copyWith(color: colors.text2),
            ),
            const SizedBox(height: Space.s24),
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
            if (android && !state.busy && error == null) ...[
              const SizedBox(height: Space.s16),
              Center(child: FincyPill(label: l10n.otpAutoRead)),
            ],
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
            if (_left > 0)
              Center(
                child: Text(
                  l10n.otpResendIn(_clock),
                  style: text.titleMedium!.copyWith(color: colors.text2),
                ),
              )
            else
              FincyButton(
                label: l10n.otpResend,
                kind: FincyButtonKind.secondary,
                onPressed: state.busy ? null : _resend,
              ),
            const SizedBox(height: Space.s12),
            FincyButton(
              label: l10n.otpVerify,
              onPressed:
                  state.busy || state.error == SignInFailureKind.tooManyAttempts
                  ? null
                  : () => unawaited(controller.confirm(_code.text)),
            ),
            if (!widget.reverify)
              FincyButton(
                label: l10n.otpChangeNumber,
                kind: FincyButtonKind.text,
                onPressed: () {
                  controller.changeNumber();
                  context.pop();
                },
              ),
          ],
        ),
      ),
    );
  }
}
