import 'gmail_client.dart';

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

  /// A short-lived `gmail.readonly` token from Google's account-less client,
  /// never with a screen: background syncs and the wipe use it. The client may
  /// answer for any Google account on the phone, so the caller checks the
  /// mailbox ([GmailClient.opensMailbox]) before using it. Null when Google
  /// needs the user (consent revoked or expired, or no grant on the phone).
  Future<String?> silentToken();

  /// Drops a token Gmail refused from Google's local cache.
  Future<void> invalidate(String token);

  /// Revokes the consent of [email] at Google and signs the plugin out. Only
  /// from a user tap (the Unlink screen): it rebuilds the account first, since
  /// a restarted app has none cached, and may show the account picker. True
  /// only when Google confirmed the revoke.
  Future<bool> revoke(String email);
}
