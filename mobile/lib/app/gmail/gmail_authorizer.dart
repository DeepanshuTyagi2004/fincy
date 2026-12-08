/// The result of a successful consent: the account and a short-lived token.
class GmailGrant {
  const GmailGrant(this.email, this.accessToken);

  final String email;
  final String accessToken;
}

/// The user closed the Google account or consent screen.
class GmailLinkCancelled implements Exception {
  const GmailLinkCancelled();
}

/// Google's side of the Gmail link, behind an interface so tests use a fake.
/// The real one (`GoogleGmailAuthorizer`) wraps `google_sign_in` 7.x.
abstract interface class GmailAuthorizer {
  /// Asks the user to pick an account and approve `gmail.readonly`. Throws
  /// [GmailLinkCancelled] when they back out.
  Future<GmailGrant> link();

  /// A short-lived access token for the mailbox [email] without any screen,
  /// with the address it belongs to. Null when Google needs the user again
  /// (consent revoked or expired, or [email] is not signed in on the phone).
  Future<GmailGrant?> silentToken(String email);

  /// Drops a token Gmail refused from Google's local cache.
  Future<void> invalidate(String token);

  /// Revokes the consent of [email] at Google and signs the plugin out.
  /// Rebuilds the account first, since a restarted app has none cached; with
  /// [interactive] it may show the account picker when that fails. True only
  /// when Google confirmed the revoke.
  Future<bool> revoke(String email, {required bool interactive});
}
