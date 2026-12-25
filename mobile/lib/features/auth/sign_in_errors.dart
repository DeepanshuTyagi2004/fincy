import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuthException;
import 'package:google_sign_in/google_sign_in.dart'
    show GoogleSignInException, GoogleSignInExceptionCode;
import 'package:sign_in_with_apple/sign_in_with_apple.dart'
    show AuthorizationErrorCode, SignInWithAppleAuthorizationException;

import 'sign_in_service.dart';

/// Turns what a provider SDK threw into a [SignInFailure]. Never keeps the
/// SDK's message: it can carry a phone number or a token.
SignInFailure mapSignInError(Object e) {
  if (e is SignInFailure) return e;
  if (e is FirebaseAuthException) {
    return SignInFailure(switch (e.code) {
      'invalid-verification-code' ||
      'invalid-credential' => SignInFailureKind.invalidCode,
      'session-expired' || 'code-expired' => SignInFailureKind.codeExpired,
      'too-many-requests' ||
      'quota-exceeded' => SignInFailureKind.tooManyAttempts,
      'network-request-failed' => SignInFailureKind.network,
      'invalid-phone-number' => SignInFailureKind.invalidPhone,
      _ => SignInFailureKind.failed,
    });
  }
  if (e is GoogleSignInException) {
    return SignInFailure(
      e.code == GoogleSignInExceptionCode.canceled
          ? SignInFailureKind.cancelled
          : SignInFailureKind.failed,
    );
  }
  if (e is SignInWithAppleAuthorizationException) {
    return SignInFailure(
      e.code == AuthorizationErrorCode.canceled
          ? SignInFailureKind.cancelled
          : SignInFailureKind.failed,
    );
  }
  return const SignInFailure(SignInFailureKind.failed);
}

/// Truecaller's error code for "the user declined the consent sheet".
const truecallerUserDeniedCode = 2;

/// A Truecaller callback that was not a success. A declined sheet is a
/// cancel; any other failure is a real one and says so. [failure] is false
/// for the "verification needed" callback, which this flow does not use.
SignInFailure truecallerFailure({required bool failure, int? code}) =>
    SignInFailure(
      !failure
          ? SignInFailureKind.unavailable
          : code == truecallerUserDeniedCode
          ? SignInFailureKind.cancelled
          : SignInFailureKind.failed,
    );
