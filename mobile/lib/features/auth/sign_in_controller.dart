import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/api/api_exception.dart';
import '../../app/api/api_providers.dart';
import '../../app/auth/auth_state.dart';
import '../../app/import_controller.dart';
import '../../app/ledger_writes.dart';
import '../../app/local_data.dart';
import '../../app/onboarding_flag.dart';
import '../../app/providers.dart';
import '../lock/app_lock.dart';
import '../onboarding/onboarding_flow.dart';
import 'sign_in_service.dart';

/// Digits of an Indian mobile number, and of the sign-in code.
const phoneDigits = 10;
const otpDigits = 6;

/// How long before a new code may be asked for.
const otpResendSeconds = 30;

enum SignInPhase { idle, busy, otp }

/// The sign-in screens' state. [error] is the last failure to show (null for
/// none or a cancel); [phone] is the number the code went to. [verifiedToken]
/// is set only in re-verify mode, once the code was accepted.
@immutable
class SignInState {
  const SignInState({
    this.phase = SignInPhase.idle,
    this.error,
    this.phone,
    this.verifiedToken,
  });

  final SignInPhase phase;
  final SignInFailureKind? error;
  final String? phone;
  final String? verifiedToken;

  bool get busy => phase == SignInPhase.busy;
}

/// The name the provider or the server already knows, to pre-fill the name
/// step. Null when nothing is known.
class SignedInName extends Notifier<String?> {
  @override
  String? build() => null;

  void set(String? name) =>
      state = name == null || name.trim().isEmpty ? null : name.trim();
}

final signedInNameProvider = NotifierProvider<SignedInName, String?>(
  SignedInName.new,
);

/// Set when a sign-in erased another account's data from this phone; Home
/// says so once.
class DataClearedNotice extends Notifier<bool> {
  @override
  bool build() => false;

  void show() => state = true;
  void dismiss() => state = false;
}

final dataClearedNoticeProvider = NotifierProvider<DataClearedNotice, bool>(
  DataClearedNotice.new,
);

/// An invite code is 4 to 16 letters and digits (the server's are 6).
final _referralShape = RegExp(r'^[A-Za-z0-9]{4,16}$');

/// The invite code typed on the sign-in screen, as typed. Sent with a
/// sign-in; the server uses it only when that sign-in creates the account.
class ReferralInput extends Notifier<String> {
  @override
  String build() => '';

  void set(String value) => state = value.trim();
}

final referralInputProvider = NotifierProvider<ReferralInput, String>(
  ReferralInput.new,
);

final signInControllerProvider =
    NotifierProvider<SignInController, SignInState>(SignInController.new);

/// The same code screen in re-verify mode: the signed-in user confirms their
/// own number again (account deletion needs a fresh sign-in). No session is
/// made; the fresh Firebase ID token ends up in [SignInState.verifiedToken].
final reverifyControllerProvider =
    NotifierProvider<SignInController, SignInState>(
      () => SignInController(reverify: true),
    );

class SignInController extends Notifier<SignInState> {
  SignInController({this.reverify = false});

  /// Re-verify mode: only the user's own number, and no sign-in exchange.
  final bool reverify;

  SignInService get _service => ref.read(signInServiceProvider);

  /// Where to go back to after a failed confirm: stays on the OTP screen.
  String? _phone;

  /// A sign-in request is in flight (typed code, or one read from the SMS).
  bool _finishing = false;

  @override
  SignInState build() => const SignInState();

  /// Whether the Truecaller button shows.
  Future<bool> truecallerAvailable() async {
    try {
      return await _service.truecallerAvailable();
    } on Object {
      return false;
    }
  }

  /// The SIM's number without the country code, or null.
  Future<String?> phoneHint() async {
    try {
      final hint = await _service.phoneHint();
      if (hint == null) return null;
      final digits = hint.replaceAll(RegExp(r'\D'), '');
      return digits.length >= phoneDigits
          ? digits.substring(digits.length - phoneDigits)
          : null;
    } on Object {
      return null;
    }
  }

  /// A typed invite code that is not shaped like one stops the sign-in before
  /// it starts. Re-verify has no invite code.
  bool _referralOk() {
    final code = ref.read(referralInputProvider);
    if (reverify || code.isEmpty || _referralShape.hasMatch(code)) return true;
    state = const SignInState(error: SignInFailureKind.invalidReferral);
    return false;
  }

  Future<void> truecaller() => _run(_service.truecaller);
  Future<void> google() => _run(_service.google);
  Future<void> apple() => _run(_service.apple);

  /// Sends the code to the 10 digits in [number].
  Future<void> sendOtp(String number) async {
    if (!_referralOk()) return;
    if (!RegExp('^[6-9][0-9]{${phoneDigits - 1}}\$').hasMatch(number)) {
      state = const SignInState(error: SignInFailureKind.invalidPhone);
      return;
    }
    await _sendTo('+91$number');
  }

  Future<void> _sendTo(String phone) async {
    // A resend keeps the number on screen while it waits.
    state = SignInState(phase: SignInPhase.busy, phone: _phone);
    try {
      await _service.sendCode(
        phone,
        onAutoVerified: (result) => unawaited(_finish(result)),
      );
      _phone = phone;
      state = SignInState(phase: SignInPhase.otp, phone: phone);
    } on SignInFailure catch (e) {
      _fail(e.kind);
    }
  }

  /// Asks for another code to the same number.
  Future<void> resend() async {
    final phone = _phone;
    if (phone == null) return;
    await _sendTo(phone);
  }

  /// Back to the phone field. Nothing to go back from once a sign-in is being
  /// finished: that stays busy to its end.
  void changeNumber() {
    if (_finishing) return;
    _phone = null;
    state = const SignInState();
  }

  Future<void> confirm(String code) async {
    if (state.busy) return;
    state = SignInState(phase: SignInPhase.busy, phone: _phone);
    final SignInResult result;
    try {
      result = await _service.confirmCode(code);
    } on SignInFailure catch (e) {
      _fail(e.kind);
      return;
    }
    await _finish(result);
  }

  /// Back to the screen the failure came from: the code screen once a code
  /// was sent, else the sign-in screen. A cancel shows no error.
  void _fail(SignInFailureKind kind) {
    final shown = kind == SignInFailureKind.cancelled ? null : kind;
    state = _phone == null
        ? SignInState(error: shown)
        : SignInState(phase: SignInPhase.otp, phone: _phone, error: shown);
  }

  Future<void> _run(Future<SignInResult> Function() method) async {
    if (state.busy || !_referralOk()) return;
    // Another method leaves the code screen's number behind.
    _phone = null;
    state = const SignInState(phase: SignInPhase.busy);
    final SignInResult result;
    try {
      result = await method();
    } on SignInFailure catch (e) {
      _fail(e.kind);
      return;
    }
    await _finish(result);
  }

  /// Trades the provider's proof for a session, then moves on. A failure
  /// becomes the error state.
  Future<void> _finish(SignInResult result) async {
    if (_finishing) return;
    _finishing = true;
    try {
      if (reverify) {
        final token = result.idToken;
        if (token == null) {
          _fail(SignInFailureKind.failed);
        } else {
          state = SignInState(phone: _phone, verifiedToken: token);
        }
      } else {
        state = SignInState(phase: SignInPhase.busy, phone: _phone);
        await _exchange(result);
      }
    } finally {
      _finishing = false;
      // Busy lasts through the owner check and the wipe, then ends.
      if (state.busy) state = const SignInState();
    }
  }

  Future<void> _exchange(SignInResult result) async {
    final api = ref.read(apiClientProvider);
    final platform = ref.read(platformProvider) == TargetPlatform.iOS
        ? 'ios'
        : 'android';
    final referral = ref.read(referralInputProvider).toUpperCase();
    final bool isNew;
    final String? userId;
    try {
      final res = await api.authenticate(
        result.isTruecaller ? '/v1/auth/truecaller' : '/v1/auth/firebase',
        {
          if (result.isTruecaller) ...{
            'authorizationCode': result.authorizationCode,
            'codeVerifier': result.codeVerifier,
          } else
            'idToken': result.idToken,
          if (referral.isNotEmpty) 'referralCode': referral,
        },
        devicePlatform: platform,
      );
      isNew = res['isNew'] == true;
      final user = res['user'] as Map<String, Object?>?;
      userId = user?['id'] as String?;
      final known = user?['name'] as String?;
      ref
          .read(signedInNameProvider.notifier)
          .set(
            known == null || known.trim().isEmpty ? result.displayName : known,
          );
    } on ApiException catch (e) {
      _fail(
        e.noAnswer
            ? SignInFailureKind.network
            : e.status == 429
            ? SignInFailureKind.tooManyAttempts
            : e.status == 409 && e.code == 'identity_conflict'
            ? SignInFailureKind.identityConflict
            : e.status == 503
            ? SignInFailureKind.providerUnavailable
            : SignInFailureKind.failed,
      );
      return;
    } on Object {
      _fail(SignInFailureKind.failed);
      return;
    }
    // From here a failure shows on the sign-in screen.
    _phone = null;
    ref.read(referralInputProvider.notifier).set('');
    final keys = ref.read(keyStoreProvider);
    final auth = ref.read(authStateProvider.notifier);
    if (userId != null) {
      // Another person's data on this phone (a forced sign-out kept it) goes
      // before this one enters the app; the same person keeps theirs.
      final String? owner;
      try {
        owner = await readDataOwner(keys);
      } on Object {
        // Not "no owner": nothing is wiped and the app is not entered. The
        // session is dropped too, so a restart cannot enter without this
        // check; the next sign-in tap runs the whole check again.
        await api.signOut();
        _fail(SignInFailureKind.ownerUnreadable);
        return;
      }
      if (owner != null && owner != userId) {
        try {
          await wipeLocalData(ref);
        } on LocalWipeFailed {
          await api.signOut();
          _fail(SignInFailureKind.failed);
          return;
        }
        ref.read(dataClearedNoticeProvider.notifier).show();
      }
      // The next start lets this session in only if the data is its own.
      if (owner != userId && !await writeDataOwner(ref, userId)) {
        await api.signOut();
        _fail(SignInFailureKind.ownerUnreadable);
        return;
      }
    }
    // A wipe (the sign-out before, or the one above) stopped every read.
    try {
      await allowLedgerWrites(keys);
    } on Object {
      await api.signOut();
      _fail(SignInFailureKind.ownerUnreadable);
      return;
    }
    if (isNew) {
      // A new account always gets the first-run steps, whatever an earlier
      // account left on this phone.
      await clearOnboarded(keys);
      auth.startOnboarding(OnboardingStep.name);
    } else if (await readOnboarded(keys)) {
      // The lock covers a sign-in too: a signed-out cold start must not skip it.
      ref.read(appLockProvider) ? auth.lock() : auth.ready();
    } else {
      auth.startOnboarding(await readOnboardingStep(keys));
    }
  }
}
