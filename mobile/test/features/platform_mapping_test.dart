import 'package:fincy/features/auth/sign_in_errors.dart';
import 'package:fincy/features/auth/sign_in_service.dart';
import 'package:fincy/features/lock/app_lock.dart';
import 'package:fincy/features/lock/device_authenticator.dart';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuthException;
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:local_auth/local_auth.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

class _FakeLocalAuth extends LocalAuthentication {
  _FakeLocalAuth({this.supported = true, this.result = true, this.throws});

  final bool supported;
  final bool result;
  final Object? throws;

  @override
  Future<bool> isDeviceSupported() async => supported;

  @override
  Future<bool> authenticate({
    required String localizedReason,
    Iterable<Object?> authMessages = const [],
    bool biometricOnly = false,
    bool sensitiveTransaction = true,
    bool persistAcrossBackgrounding = false,
  }) async {
    if (throws != null) throw throws!;
    return result;
  }
}

SignInFailureKind _kind(Object e) => mapSignInError(e).kind;

void main() {
  group('mapSignInError', () {
    test('Firebase codes', () {
      for (final (code, kind) in [
        ('invalid-verification-code', SignInFailureKind.invalidCode),
        ('invalid-credential', SignInFailureKind.invalidCode),
        ('too-many-requests', SignInFailureKind.tooManyAttempts),
        ('quota-exceeded', SignInFailureKind.tooManyAttempts),
        ('network-request-failed', SignInFailureKind.network),
        ('invalid-phone-number', SignInFailureKind.invalidPhone),
        ('anything-else', SignInFailureKind.failed),
      ]) {
        expect(
          _kind(FirebaseAuthException(code: code, message: '+919876543210')),
          kind,
          reason: code,
        );
      }
    });

    test('Google and Apple: a cancel is a cancel, the rest failed', () {
      expect(
        _kind(
          const GoogleSignInException(code: GoogleSignInExceptionCode.canceled),
        ),
        SignInFailureKind.cancelled,
      );
      expect(
        _kind(
          const GoogleSignInException(
            code: GoogleSignInExceptionCode.unknownError,
          ),
        ),
        SignInFailureKind.failed,
      );
      expect(
        _kind(
          const SignInWithAppleAuthorizationException(
            code: AuthorizationErrorCode.canceled,
            message: 'x',
          ),
        ),
        SignInFailureKind.cancelled,
      );
      expect(
        _kind(
          const SignInWithAppleAuthorizationException(
            code: AuthorizationErrorCode.failed,
            message: 'x',
          ),
        ),
        SignInFailureKind.failed,
      );
    });

    test('a failure passes through; anything else is failed, no text kept', () {
      const own = SignInFailure(SignInFailureKind.network);
      expect(identical(mapSignInError(own), own), isTrue);
      final e = mapSignInError(StateError('token abc'));
      expect(e.kind, SignInFailureKind.failed);
      expect(e.toString(), isNot(contains('abc')));
    });

    test('Truecaller: declined is a cancel, other failures are real', () {
      expect(
        truecallerFailure(failure: true, code: truecallerUserDeniedCode).kind,
        SignInFailureKind.cancelled,
      );
      expect(
        truecallerFailure(failure: true, code: 5).kind,
        SignInFailureKind.failed,
      );
      expect(truecallerFailure(failure: true).kind, SignInFailureKind.failed);
      expect(
        truecallerFailure(failure: false).kind,
        SignInFailureKind.unavailable,
      );
    });
  });

  group('DeviceAuthenticator', () {
    Future<UnlockResult> run(LocalAuthentication auth) =>
        DeviceAuthenticator(auth).authenticate('why');

    test('a pass, a miss, and a phone that cannot check', () async {
      expect(await run(_FakeLocalAuth()), UnlockResult.success);
      expect(await run(_FakeLocalAuth(result: false)), UnlockResult.failed);
      expect(
        await run(_FakeLocalAuth(supported: false)),
        UnlockResult.unavailable,
      );
    });

    test('no credential or biometric set up is unavailable', () async {
      for (final code in [
        LocalAuthExceptionCode.noCredentialsSet,
        LocalAuthExceptionCode.noBiometricHardware,
        LocalAuthExceptionCode.noBiometricsEnrolled,
      ]) {
        expect(
          await run(_FakeLocalAuth(throws: LocalAuthException(code: code))),
          UnlockResult.unavailable,
          reason: '$code',
        );
      }
    });

    test('a cancel, a timeout or any other error is a failure', () async {
      expect(
        await run(
          _FakeLocalAuth(
            throws: const LocalAuthException(
              code: LocalAuthExceptionCode.userCanceled,
            ),
          ),
        ),
        UnlockResult.failed,
      );
      expect(
        await run(_FakeLocalAuth(throws: StateError('x'))),
        UnlockResult.failed,
      );
    });

    test('builds its own plugin handle by default', () {
      expect(DeviceAuthenticator(), isA<Authenticator>());
    });
  });
}
