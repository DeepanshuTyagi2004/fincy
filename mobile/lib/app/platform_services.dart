import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:local_auth/local_auth.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:sms_autofill/sms_autofill.dart';
import 'package:truecaller_sdk/truecaller_sdk.dart';

import '../features/auth/sign_in_service.dart';
import '../features/lock/app_lock.dart';
import '../features/onboarding/notification_permission.dart';

/// The real sign-in providers. Platform glue only: every call needs a device
/// and the owner's Firebase and Truecaller config, so it is not unit tested;
/// the controller and screens are tested against a fake [SignInService].
///
/// Firebase starts on first use. Without `google-services.json` and
/// `GoogleService-Info.plist` it fails to start, and that is reported as
/// [SignInFailureKind.unavailable] instead of crashing the app.
class PlatformSignInService implements SignInService {
  Future<FirebaseAuth>? _firebase;
  String? _verificationId;
  int? _resendToken;
  Future<void>? _googleInit;
  String? _verifier;
  bool _truecallerStarted = false;

  Future<FirebaseAuth> _auth() => _firebase ??= _startFirebase();

  Future<FirebaseAuth> _startFirebase() async {
    try {
      if (Firebase.apps.isEmpty) await Firebase.initializeApp();
      return FirebaseAuth.instance;
    } on Object {
      _firebase = null;
      throw const SignInFailure(SignInFailureKind.unavailable);
    }
  }

  SignInFailure _map(Object e) {
    if (e is SignInFailure) return e;
    if (e is FirebaseAuthException) {
      return SignInFailure(switch (e.code) {
        'invalid-verification-code' ||
        'invalid-credential' => SignInFailureKind.invalidCode,
        'too-many-requests' ||
        'quota-exceeded' => SignInFailureKind.tooManyAttempts,
        'network-request-failed' => SignInFailureKind.network,
        'invalid-phone-number' => SignInFailureKind.invalidPhone,
        _ => SignInFailureKind.failed,
      });
    }
    return const SignInFailure(SignInFailureKind.failed);
  }

  Future<SignInResult> _firebaseResult(UserCredential credential) async {
    final token = await credential.user?.getIdToken();
    if (token == null) throw const SignInFailure(SignInFailureKind.failed);
    return SignInResult.firebase(
      token,
      displayName: credential.user?.displayName,
    );
  }

  @override
  Future<bool> truecallerAvailable() async {
    if (defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      if (!_truecallerStarted) {
        _truecallerStarted = true;
        await TcSdk.initializeSDK(
          sdkOption: TcSdkOptions.OPTION_VERIFY_ONLY_TC_USERS,
        );
      }
      return await TcSdk.isOAuthFlowUsable == true;
    } on Object {
      return false;
    }
  }

  @override
  Future<SignInResult> truecaller() async {
    try {
      final verifier = await TcSdk.generateRandomCodeVerifier as String;
      final challenge = await TcSdk.generateCodeChallenge(verifier) as String?;
      if (challenge == null) {
        throw const SignInFailure(SignInFailureKind.unavailable);
      }
      _verifier = verifier;
      await TcSdk.setOAuthState(base64Url.encode(_randomBytes(16)));
      await TcSdk.setOAuthScopes(['phone', 'openid']);
      await TcSdk.setCodeChallenge(challenge);
      final first = TcSdk.streamCallbackData.first;
      unawaited(TcSdk.getAuthorizationCode);
      final callback = await first;
      final data = callback.tcOAuthData;
      if (callback.result != TcSdkCallbackResult.success || data == null) {
        throw SignInFailure(
          callback.result == TcSdkCallbackResult.failure
              ? SignInFailureKind.cancelled
              : SignInFailureKind.unavailable,
        );
      }
      return SignInResult.truecaller(
        authorizationCode: data.authorizationCode,
        codeVerifier: _verifier!,
      );
    } on Object catch (e) {
      throw _map(e);
    }
  }

  @override
  Future<String?> phoneHint() async {
    if (defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      return await SmsAutoFill().hint;
    } on Object {
      return null;
    }
  }

  @override
  Future<void> sendCode(
    String e164Phone, {
    required void Function(SignInResult result) onAutoVerified,
  }) async {
    final auth = await _auth();
    final sent = Completer<void>();
    try {
      await auth.verifyPhoneNumber(
        phoneNumber: e164Phone,
        forceResendingToken: _resendToken,
        verificationCompleted: (credential) async {
          try {
            onAutoVerified(
              await _firebaseResult(
                await auth.signInWithCredential(credential),
              ),
            );
          } on Object {
            // The user can still type the code.
          }
        },
        verificationFailed: (e) {
          if (!sent.isCompleted) sent.completeError(_map(e));
        },
        codeSent: (id, token) {
          _verificationId = id;
          _resendToken = token;
          if (!sent.isCompleted) sent.complete();
        },
        codeAutoRetrievalTimeout: (id) => _verificationId = id,
      );
      await sent.future;
    } on Object catch (e) {
      throw _map(e);
    }
  }

  @override
  Future<SignInResult> confirmCode(String code) async {
    final id = _verificationId;
    if (id == null) throw const SignInFailure(SignInFailureKind.failed);
    try {
      final auth = await _auth();
      return _firebaseResult(
        await auth.signInWithCredential(
          PhoneAuthProvider.credential(verificationId: id, smsCode: code),
        ),
      );
    } on Object catch (e) {
      throw _map(e);
    }
  }

  @override
  Future<SignInResult> google() async {
    try {
      final auth = await _auth();
      await (_googleInit ??= GoogleSignIn.instance.initialize());
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      return _firebaseResult(
        await auth.signInWithCredential(
          GoogleAuthProvider.credential(idToken: idToken),
        ),
      );
    } on GoogleSignInException catch (e) {
      throw SignInFailure(
        e.code == GoogleSignInExceptionCode.canceled
            ? SignInFailureKind.cancelled
            : SignInFailureKind.failed,
      );
    } on Object catch (e) {
      throw _map(e);
    }
  }

  @override
  Future<SignInResult> apple() async {
    try {
      final auth = await _auth();
      final raw = base64Url.encode(_randomBytes(32));
      final apple = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.fullName,
          AppleIDAuthorizationScopes.email,
        ],
        nonce: sha256.convert(utf8.encode(raw)).toString(),
      );
      final credential = await auth.signInWithCredential(
        OAuthProvider(
          'apple.com',
        ).credential(idToken: apple.identityToken, rawNonce: raw),
      );
      final result = await _firebaseResult(credential);
      return SignInResult.firebase(
        result.idToken!,
        displayName: apple.givenName ?? result.displayName,
      );
    } on SignInWithAppleAuthorizationException catch (e) {
      throw SignInFailure(
        e.code == AuthorizationErrorCode.canceled
            ? SignInFailureKind.cancelled
            : SignInFailureKind.failed,
      );
    } on Object catch (e) {
      throw _map(e);
    }
  }

  List<int> _randomBytes(int n) {
    final random = Random.secure();
    return List<int>.generate(n, (_) => random.nextInt(256));
  }
}

/// Biometric with the device PIN, pattern or password as the fallback.
class PlatformAuthenticator implements Authenticator {
  PlatformAuthenticator([LocalAuthentication? auth])
    : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  @override
  Future<UnlockResult> authenticate(String reason) async {
    try {
      if (!await _auth.isDeviceSupported()) return UnlockResult.unavailable;
      return await _auth.authenticate(localizedReason: reason)
          ? UnlockResult.success
          : UnlockResult.failed;
    } on LocalAuthException catch (e) {
      return switch (e.code) {
        LocalAuthExceptionCode.noCredentialsSet ||
        LocalAuthExceptionCode.noBiometricHardware ||
        LocalAuthExceptionCode.noBiometricsEnrolled => UnlockResult.unavailable,
        _ => UnlockResult.failed,
      };
    } on Object {
      return UnlockResult.failed;
    }
  }
}

class PlatformNotificationPermission implements NotificationPermission {
  const PlatformNotificationPermission();

  @override
  Future<bool> request() async {
    try {
      return (await Permission.notification.request()).isGranted;
    } on Object {
      return false;
    }
  }
}
