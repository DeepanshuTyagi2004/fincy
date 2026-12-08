import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';
import 'gmail_authorizer.dart';
import 'gmail_providers.dart';
import 'gmail_state.dart';
import 'gmail_sync.dart';

final gmailLinkProvider = Provider<GmailLink>(GmailLink.new);

/// Links and unlinks the Gmail account. Tokens are never kept: each sync asks
/// Google for a fresh short-lived one.
class GmailLink {
  GmailLink(this._ref);

  final Ref _ref;

  /// Asks for the account and consent, stores the address and starts the
  /// first run (the last 12 months). Returns false when the user backed out.
  /// Any other failure throws, with no state change.
  Future<bool> link() async {
    final GmailGrant grant;
    try {
      grant = await _ref.read(gmailAuthorizerProvider).link();
    } on GmailLinkCancelled {
      return false;
    }
    final store = _ref.read(gmailStoreProvider);
    await store.clear();
    await store.saveEmail(grant.email);
    _ref.read(gmailStateProvider.notifier).set(Linked(grant.email, null));
    unawaited(_ref.read(gmailSyncProvider).catchUp());
    return true;
  }

  /// Stops a running sync, revokes the consent, forgets the address, the
  /// last sync time and every trace of mail that was no payment, and, with
  /// [removeEmailOnly], deletes transactions found only in email too. Does
  /// nothing when no account is linked. [interactive] is for the Unlink
  /// screen: Google may show the account picker. Without it no screen ever
  /// shows: the revoke uses the account-less token, only when it opens the
  /// linked mailbox, and is skipped when Google has none. Returns false when
  /// Google did not confirm the revoke: the phone is unlinked all the same,
  /// and the caller must tell the user to remove Fincy at
  /// myaccount.google.com/permissions.
  Future<bool> unlink({
    required bool removeEmailOnly,
    bool interactive = false,
  }) async {
    final email = await detach();
    if (email == null) return true;
    var revoked = false;
    try {
      revoked = interactive
          ? await _ref.read(gmailAuthorizerProvider).revoke(email)
          : await revokeQuietly(email);
    } on Object {
      // See above: unlink anyway.
    }
    final engine = _ref.read(engineProvider);
    if (removeEmailOnly) {
      await engine.deleteEmailOnlyTransactions();
    } else {
      // Kept rows keep their own message ids; no other trace of mail stays.
      await engine.deleteUnusedEmailEvents();
    }
    return revoked;
  }

  /// Stops a running sync and forgets the link on the phone (address, last
  /// sync time, state), without asking Google. Returns the address that was
  /// linked, or null when none was.
  Future<String?> detach() async {
    final store = _ref.read(gmailStoreProvider);
    final email = await store.email();
    if (email == null) return null;
    final sync = _ref.read(gmailSyncProvider);
    // The run must end before anything is cleared or deleted, or it would
    // write after.
    await sync.cancel();
    await store.clear();
    _ref.read(gmailStateProvider.notifier).set(const NotLinked());
    // A run that began while the store was being cleared ends too.
    await sync.cancel();
    return email;
  }

  /// Revokes the grant of [email] with no screen: the account-less token,
  /// only when it opens that mailbox. A token for another account on the
  /// phone is left alone. False when Google has no token or did not confirm.
  Future<bool> revokeQuietly(String email) async {
    final token = await _ref.read(gmailAuthorizerProvider).silentToken();
    if (token == null) return false;
    final client = _ref.read(gmailClientProvider);
    if (!await client.opensMailbox(token, email)) return false;
    return client.revokeToken(token);
  }
}
