import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/import_controller.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/first_run_tokens.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../profile/profile_providers.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/first_run_scaffold.dart';
import '../../widgets/morph.dart';
import '../../widgets/reveal.dart';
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
    final state = ref.watch(_provider);
    final error = signInErrorText(l10n, state.error);
    ref.listen(_provider.select((s) => s.verifiedToken), (_, token) {
      if (token != null) context.pop(token);
    });
    final entry = widget.reverify && state.phone == null;
    // System back forgets the number, like the page's own buttons.
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) ref.read(_provider.notifier).changeNumber();
      },
      child: Morph(
        fill: true,
        child: KeyedSubtree(
          key: ValueKey(entry),

          child: entry
              ? _reverifyEntry(context, state, error)
              : _codeScreen(context, state, error),
        ),
      ),
    );
  }

  Widget _codeScreen(BuildContext context, SignInState state, String? error) {
    final l10n = AppLocalizations.of(context);
    final controller = ref.read(_provider.notifier);
    final android = ref.watch(platformProvider) == TargetPlatform.android;
    void changeNumber() {
      controller.changeNumber();
      if (widget.reverify) {
        _code.clear();
      } else {
        context.pop();
      }
    }

    const ink = FirstRunSilkCard.ink;
    return FirstRunScaffold(
      top: FirstRunBack(
        onPressed: () {
          controller.changeNumber();
          context.pop();
        },
      ),
      hero: FirstRunSilkCard(
        minHeight: FirstRunTokens.codeCardHeight,
        children: [
          FirstRunHero(
            title: widget.reverify ? l10n.reverifyTitle : l10n.otpTitle,
            subtitle: l10n.otpSentTo(_spaced(state.phone ?? '')),
            color: ink,
          ),
          const SizedBox(height: Space.s24),
          _CodeField(
            controller: _code,
            label: l10n.otpFieldLabel,
            onChanged: _changed,
          ),
        ],
      ),
      body: [
        Reveal(
          child: error == null && !(android && !state.busy)
              ? null
              : Morph(
                  child: KeyedSubtree(
                    key: ValueKey(error == null),
                    child: error != null
                        ? AuthError(error)
                        : FirstRunText(l10n.otpAutoRead),
                  ),
                ),
        ),
        const SizedBox(height: Space.s8),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: Space.s8,
          children: [
            FincyButton(
              label: l10n.otpChangeNumber,
              kind: FincyButtonKind.text,
              expand: false,
              onPressed: changeNumber,
            ),
            if (_left > 0)
              FirstRunText(l10n.otpResendIn(_clock), small: true)
            else
              FincyButton(
                label: l10n.otpResend,
                kind: FincyButtonKind.text,
                expand: false,
                onPressed: state.busy ? null : _resend,
              ),
          ],
        ),
      ],
      actions: [
        Semantics(
          liveRegion: state.busy,
          label: state.busy ? l10n.signInBusy : null,
          child: ListenableBuilder(
            listenable: _code,
            builder: (context, _) => FincyButton(
              label: l10n.otpVerify,
              busy: state.busy,
              onPressed:
                  _code.text.length < otpDigits ||
                      state.error == SignInFailureKind.tooManyAttempts
                  ? null
                  : () => unawaited(controller.confirm(_code.text)),
            ),
          ),
        ),
      ],
    );
  }

  /// Re-verify before a code was sent: the account's masked number on silk,
  /// the field for it and the button at the bottom.
  Widget _reverifyEntry(
    BuildContext context,
    SignInState state,
    String? error,
  ) {
    final l10n = AppLocalizations.of(context);
    final masked = ref.watch(profileProvider).value?.phone;
    const ink = FirstRunSilkCard.ink;
    return FirstRunScaffold(
      top: FirstRunBack(onPressed: context.pop),
      hero: FirstRunSilkCard(
        minHeight: FirstRunTokens.reverifyCardHeight,
        children: [
          const Align(
            alignment: AlignmentDirectional.centerStart,
            child: Icon(
              Icons.verified_user_outlined,
              size: FirstRunTokens.cardGlyph,
            ),
          ),
          const SizedBox(height: Space.s24),
          FirstRunHero(
            title: l10n.reverifyTitle,
            subtitle: l10n.reverifyBody,
            color: ink,
          ),
          Reveal(
            child: masked == null
                ? null
                : Padding(
                    padding: const EdgeInsets.only(top: Space.s16),
                    child: Text(
                      l10n.reverifyHint(_spaced(masked)),
                      style: FincyType.heading.copyWith(color: ink),
                    ),
                  ),
          ),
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
          formatters: [FilteringTextInputFormatter.digitsOnly],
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

/// Six ruled cells on a dark box, over one real field that takes the typing,
/// the paste and the code the phone reads from the SMS.
class _CodeField extends StatelessWidget {
  const _CodeField({
    required this.controller,
    required this.label,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    // Light digits on a dark box.
    final digit = FincyType.n32.copyWith(color: FirstRunSilkCard.ink);
    final clear = digit.color!.withValues(alpha: 0);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: Space.s12,
        vertical: Space.s8,
      ),
      decoration: BoxDecoration(
        color: context.fincyColors.ask,
        borderRadius: BorderRadius.circular(Radii.tile),
      ),
      child: Stack(
        children: [
          ExcludeSemantics(
            child: ListenableBuilder(
              listenable: controller,
              builder: (context, _) => Row(
                children: [
                  for (var i = 0; i < otpDigits; i++) ...[
                    if (i > 0) const SizedBox(width: Space.s8),
                    Expanded(
                      child: Container(
                        height: FirstRunTokens.codeCellHeight,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(
                              width: FirstRunTokens.codeCellRule,
                              color: i == controller.text.length
                                  ? digit.color!
                                  : digit.color!.withValues(
                                      alpha: FirstRunTokens.silkLine,
                                    ),
                            ),
                          ),
                        ),
                        child: i < controller.text.length
                            ? FittedBox(
                                child: Text(controller.text[i], style: digit),
                              )
                            : null,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Positioned.fill(
            child: MergeSemantics(
              child: Semantics(
                label: label,
                child: TextField(
                  controller: controller,
                  keyboardType: TextInputType.number,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  maxLength: otpDigits,
                  onChanged: onChanged,
                  showCursor: false,
                  expands: true,
                  maxLines: null,
                  style: digit.copyWith(color: clear),
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    counterText: '',
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// An Indian number as people read it: `+91 98765 43210`. Anything else
/// (a masked number, another country) stays as it is.
String _spaced(String phone) {
  final m = RegExp(r'^\+91(\d{5})(\d{5})$').firstMatch(phone);
  return m == null ? phone : '+91 ${m[1]} ${m[2]}';
}
