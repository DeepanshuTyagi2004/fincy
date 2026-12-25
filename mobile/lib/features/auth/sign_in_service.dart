import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Why a sign-in step did not finish.
enum SignInFailureKind {
  /// The user closed the sheet; shown as nothing.
  cancelled,

  /// The method is not set up in this build (missing Firebase or Truecaller
  /// config) or not on this device.
  unavailable,
  invalidPhone,
  invalidCode,

  /// The code is too old to be accepted: a new one is needed.
  codeExpired,
  tooManyAttempts,
  network,

  /// The backend says this sign-in belongs to another Fincy account (409).
  identityConflict,

  /// The backend says the provider is not configured or down (503).
  providerUnavailable,

  /// The invite code typed on the sign-in screen is not shaped like one.
  invalidReferral,
  ownerUnreadable,
  failed,
}

class SignInFailure implements Exception {
  const SignInFailure(this.kind);

  final SignInFailureKind kind;

  /// Never carries provider text: it can include phone numbers or tokens.
  @override
  String toString() => 'SignInFailure($kind)';
}

/// What a provider hands back: a Firebase ID token, or a Truecaller
/// authorization code with its PKCE verifier. [displayName] pre-fills the name
/// step.
class SignInResult {
  const SignInResult.firebase(String this.idToken, {this.displayName})
    : authorizationCode = null,
      codeVerifier = null;

  const SignInResult.truecaller({
    required String this.authorizationCode,
    required String this.codeVerifier,
    this.displayName,
  }) : idToken = null;

  final String? idToken;
  final String? authorizationCode;
  final String? codeVerifier;
  final String? displayName;

  bool get isTruecaller => authorizationCode != null;
}

/// The Firebase sign-in method of the current user.
enum SignInProvider { phone, google, apple }

/// The sign-in providers behind one seam. The real one wraps the Truecaller,
/// Firebase, Google and Apple SDKs; tests fake it. Every method throws
/// [SignInFailure] and nothing else.
abstract interface class SignInService {
  Future<bool> truecallerAvailable();
  Future<SignInResult> truecaller();

  /// The phone number the SIM picker returns (Android), or null.
  Future<String?> phoneHint();

  /// Sends the code to [e164Phone]. On Android the code may be read from the
  /// SMS by the system: then [onAutoVerified] is called with the result.
  Future<void> sendCode(
    String e164Phone, {
    required void Function(SignInResult result) onAutoVerified,
  });

  Future<SignInResult> confirmCode(String code);
  Future<SignInResult> google();
  Future<SignInResult> apple();

  /// How the current Firebase user signed in; null for none (Truecaller-only).
  Future<SignInProvider?> currentProvider();

  /// The current user's ID token when they signed in within the last few
  /// minutes (what account deletion needs); null otherwise.
  Future<String?> recentIdToken();

  /// Signs the Firebase and Google SDKs out, so the next person on this phone
  /// starts with no identity left behind. Never throws.
  Future<void> signOut();
}

/// Stands in until the platform service is provided (tests, builds without
/// the SDK config): every method reports "unavailable".
class UnavailableSignInService implements SignInService {
  const UnavailableSignInService();

  static const _no = SignInFailure(SignInFailureKind.unavailable);

  @override
  Future<bool> truecallerAvailable() async => false;
  @override
  Future<SignInResult> truecaller() => Future.error(_no);
  @override
  Future<String?> phoneHint() async => null;
  @override
  Future<void> sendCode(
    String e164Phone, {
    required void Function(SignInResult result) onAutoVerified,
  }) => Future.error(_no);
  @override
  Future<SignInResult> confirmCode(String code) => Future.error(_no);
  @override
  Future<SignInResult> google() => Future.error(_no);
  @override
  Future<SignInResult> apple() => Future.error(_no);
  @override
  Future<SignInProvider?> currentProvider() async => null;
  @override
  Future<String?> recentIdToken() async => null;
  @override
  Future<void> signOut() async {}
}

final signInServiceProvider = Provider<SignInService>(
  (ref) => const UnavailableSignInService(),
);
