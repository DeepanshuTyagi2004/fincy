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

  /// An access token without any screen, or null when Google needs the user
  /// again (consent revoked or expired).
  Future<String?> silentToken();

  /// Drops a token Gmail refused from Google's local cache.
  Future<void> invalidate(String token);

  /// Revokes the consent at Google and signs the account out of the plugin.
  Future<void> revoke();
}
