import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:sms_autofill/sms_autofill.dart';
import 'package:truecaller_sdk/truecaller_sdk.dart';

import '../features/auth/firebase_user.dart';
import '../features/auth/sign_in_errors.dart';
import '../features/auth/sign_in_service.dart';
import '../features/onboarding/notification_permission.dart';
import 'gmail/gmail_client.dart' show gmailReadonlyScope;
import 'gmail/gmail_authorizer.dart';

Future<void>? _googleInit;

/// Starts the Google Sign-In plugin once for the process. Sign-in and the
/// Gmail link share it: `initialize` must not run twice.
Future<void> ensureGoogleSignIn() => _googleInit ??= _initGoogle();

/// A failed `initialize` is forgotten, so the next call tries again.
Future<void> _initGoogle() async {
  try {
    await GoogleSignIn.instance.initialize();
  } on Object {
    _googleInit = null;
    rethrow;
  }
}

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
        // truecaller_sdk 1.2.0's Android side never answers initializeSDK
        // (nor the set* calls below), so awaiting them hangs for ever.
        // Platform calls run in order, so the next call sees the SDK ready.
        unawaited(
          TcSdk.initializeSDK(
            sdkOption: TcSdkOptions.OPTION_VERIFY_ONLY_TC_USERS,
          ),
        );
      }
      final usable = await TcSdk.isOAuthFlowUsable == true;
      if (kDebugMode) debugPrint('truecaller: isOAuthFlowUsable=$usable');
      return usable;
    } on Object catch (e) {
      if (kDebugMode) {
        debugPrint('truecaller: init failed ${e.runtimeType}: $e');
      }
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
      // Never answered by the plugin (see truecallerAvailable): don't await.
      unawaited(TcSdk.setOAuthState(base64Url.encode(_randomBytes(16))));
      unawaited(TcSdk.setOAuthScopes(['phone', 'openid']));
      unawaited(TcSdk.setCodeChallenge(challenge));
      // No answer from the SDK must not leave the screen busy for ever.
      final first = TcSdk.streamCallbackData.first.timeout(
        const Duration(minutes: 2),
      );
      unawaited(TcSdk.getAuthorizationCode);
      final callback = await first;
      final data = callback.tcOAuthData;
      if (kDebugMode) {
        debugPrint(
          'truecaller: result=${callback.result} '
          'error=${callback.error?.code} ${callback.error?.message}',
        );
      }
      if (callback.result != TcSdkCallbackResult.success || data == null) {
        throw truecallerFailure(
          failure: callback.result == TcSdkCallbackResult.failure,
          code: callback.error?.code,
        );
      }
      return SignInResult.truecaller(
        authorizationCode: data.authorizationCode,
        codeVerifier: _verifier!,
      );
    } on Object catch (e) {
      if (kDebugMode) debugPrint('truecaller: failed ${e.runtimeType}: $e');
      throw mapSignInError(e);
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
          } on Object catch (e) {
            // Once a code was sent the user can still type it; before that,
            // sendCode must end.
            if (!sent.isCompleted) sent.completeError(mapSignInError(e));
          }
        },
        verificationFailed: (e) {
          if (!sent.isCompleted) sent.completeError(mapSignInError(e));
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
      throw mapSignInError(e);
    }
  }

  @override
  Future<SignInResult> confirmCode(String code) async {
    final id = _verificationId;
    if (id == null) throw const SignInFailure(SignInFailureKind.failed);
    try {
      final auth = await _auth();
      return await _firebaseResult(
        await auth.signInWithCredential(
          PhoneAuthProvider.credential(verificationId: id, smsCode: code),
        ),
      );
    } on Object catch (e) {
      throw mapSignInError(e);
    }
  }

  @override
  Future<SignInResult> google() async {
    try {
      final auth = await _auth();
      await ensureGoogleSignIn();
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      // Awaited here, so a token failure is mapped too.
      return await _firebaseResult(
        await auth.signInWithCredential(
          GoogleAuthProvider.credential(idToken: idToken),
        ),
      );
    } on Object catch (e) {
      throw mapSignInError(e);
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
    } on Object catch (e) {
      throw mapSignInError(e);
    }
  }

  Future<FirebaseUserFacts?> _currentUser() async {
    final user = (await _auth()).currentUser;
    if (user == null) return null;
    return FirebaseUserFacts(
      providerIds: [for (final info in user.providerData) info.providerId],
      lastSignInTime: user.metadata.lastSignInTime,
      freshToken: () async => (await user.getIdToken(true))!,
    );
  }

  @override
  Future<SignInProvider?> currentProvider() async {
    try {
      return providerOf((await _currentUser())?.providerIds ?? const []);
    } on Object {
      return null;
    }
  }

  @override
  Future<String?> recentIdToken() async {
    try {
      return await recentToken(await _currentUser(), DateTime.now());
    } on Object {
      return null;
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await (await _auth()).signOut();
    } on Object {
      // Nothing signed in, or Firebase is not set up in this build.
    }
    try {
      await ensureGoogleSignIn();
      await GoogleSignIn.instance.signOut();
    } on Object {
      // No Google session to end.
    }
    _verificationId = null;
    _resendToken = null;
  }

  List<int> _randomBytes(int n) {
    final random = Random.secure();
    return List<int>.generate(n, (_) => random.nextInt(256));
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

  @override
  Future<bool> isGranted() async {
    try {
      return (await Permission.notification.status).isGranted;
    } on Object {
      return false;
    }
  }
}

/// The real Gmail consent, over Google Sign-In's authentication and
/// authorization clients. Platform glue only: every call needs a device and
/// the owner's Google Cloud config (`docs/GMAIL_SETUP.md`).
class GoogleGmailAuthorizer implements GmailAuthorizer {
  const GoogleGmailAuthorizer();

  static const _scopes = [gmailReadonlyScope];

  @override
  Future<GmailGrant> link() async {
    await ensureGoogleSignIn();
    try {
      final account = await GoogleSignIn.instance.authenticate(
        scopeHint: _scopes,
      );
      final authz = await account.authorizationClient.authorizeScopes(_scopes);
      return GmailGrant(account.email, authz.accessToken);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled ||
          e.code == GoogleSignInExceptionCode.interrupted) {
        throw const GmailLinkCancelled();
      }
      rethrow;
    }
  }

  /// The signed-in account whose address is [email] (any case), or null. A
  /// user tap only: on Android `attemptLightweightAuthentication` falls back
  /// to a bottom-sheet account picker, and `authenticate` is the picker.
  Future<GoogleSignInAccount?> _account(String email) async {
    await ensureGoogleSignIn();
    bool same(GoogleSignInAccount? a) =>
        a != null && a.email.toLowerCase() == email.toLowerCase();
    final quiet = await GoogleSignIn.instance
        .attemptLightweightAuthentication();
    if (same(quiet)) return quiet;
    final asked = await GoogleSignIn.instance.authenticate(scopeHint: _scopes);
    return same(asked) ? asked : null;
  }

  @override
  Future<String?> silentToken() async {
    try {
      await ensureGoogleSignIn();
      // Account-less and without a prompt: never a screen. The caller checks
      // whose mailbox the token opens.
      final authz = await GoogleSignIn.instance.authorizationClient
          .authorizationForScopes(_scopes);
      return authz?.accessToken;
    } on GoogleSignInException catch (e) {
      // Null means "the user must act" (no consent is already null). Anything
      // else (no network, Play services) is thrown, so the caller retries.
      if (e.code == GoogleSignInExceptionCode.canceled ||
          e.code == GoogleSignInExceptionCode.userMismatch) {
        return null;
      }
      rethrow;
    }
  }

  @override
  Future<void> invalidate(String token) async {
    await ensureGoogleSignIn();
    await GoogleSignIn.instance.authorizationClient.clearAuthorizationToken(
      accessToken: token,
    );
  }

  @override
  Future<bool> revoke(String email) async {
    try {
      // After an app restart the plugin has no account cached, and on Android
      // `disconnect` only revokes cached accounts: rebuild it first.
      final account = await _account(email);
      if (account == null) return false;
      await GoogleSignIn.instance.disconnect();
      return true;
    } on Object {
      return false;
    }
  }
}
