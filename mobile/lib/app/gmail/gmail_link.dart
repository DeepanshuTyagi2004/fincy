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

  /// Revokes the consent, forgets the address and the last sync time, and,
  /// with [removeEmailOnly], deletes transactions found only in email. Does
  /// nothing when no account is linked. A revoke that fails (offline) still
  /// unlinks here: the user can remove the grant in their Google account.
  Future<void> unlink({required bool removeEmailOnly}) async {
    final store = _ref.read(gmailStoreProvider);
    if (await store.email() == null) return;
    try {
      await _ref.read(gmailAuthorizerProvider).revoke();
    } on Object {
      // See above: unlink anyway.
    }
    await store.clear();
    _ref.read(gmailStateProvider.notifier).set(const NotLinked());
    if (removeEmailOnly) {
      await _ref.read(engineProvider).deleteEmailOnlyTransactions();
    }
  }
}
