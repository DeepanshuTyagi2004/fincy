import 'sign_in_service.dart';

/// What the platform reports about the current Firebase user. The decisions
/// about it ([providerOf], [recentToken]) live here so they are tested; the
/// platform service only reads the raw values.
class FirebaseUserFacts {
  const FirebaseUserFacts({
    required this.providerIds,
    required this.lastSignInTime,
    required this.freshToken,
  });

  /// `providerId` of each linked sign-in method, as Firebase lists them.
  final List<String> providerIds;
  final DateTime? lastSignInTime;

  /// Fetches a new ID token from Firebase.
  final Future<String> Function() freshToken;
}

/// The server accepts a sign-in up to 5 minutes old for account deletion; one
/// minute is left for the request itself.
const _recentMinutes = 4;
const recentSignInWindow = Duration(minutes: _recentMinutes);

/// How the user signs in again. A user with several methods linked gets the
/// one with a sheet to reopen: Google, then Apple, then the phone code.
SignInProvider? providerOf(List<String> providerIds) {
  if (providerIds.contains('google.com')) return SignInProvider.google;
  if (providerIds.contains('apple.com')) return SignInProvider.apple;
  if (providerIds.contains('phone')) return SignInProvider.phone;
  return null;
}

/// A fresh ID token, only when [user] signed in inside [recentSignInWindow]
/// of [now]; null otherwise (including a clock-skewed future sign-in time).
Future<String?> recentToken(FirebaseUserFacts? user, DateTime now) async {
  final at = user?.lastSignInTime;
  if (user == null || at == null) return null;
  final age = now.difference(at);
  if (age.isNegative || age >= recentSignInWindow) return null;
  return user.freshToken();
}
