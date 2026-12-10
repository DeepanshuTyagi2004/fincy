import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../key_store.dart';
import '../providers.dart';

/// Where the Gmail link stands. Only the linked address and the last sync
/// time are ever stored; mail text never is.
sealed class GmailState {
  const GmailState();
}

/// A state with a linked account.
sealed class GmailAccount extends GmailState {
  const GmailAccount(this.email, this.lastSync);

  /// The linked address.
  final String email;

  /// When the last complete run began; null before the first.
  final DateTime? lastSync;
}

/// The store has not been read yet, so nothing is known: screens show neither
/// "Link Gmail" nor a linked account.
final class GmailLoading extends GmailState {
  const GmailLoading();
}

/// No Gmail account is linked.
final class NotLinked extends GmailState {
  const NotLinked();
}

/// A linked account, idle. [lastSync] is null until the first run ends.
final class Linked extends GmailAccount {
  const Linked(super.email, super.lastSync);
}

/// A run is reading mail. [fetched] counts the messages read so far.
final class Syncing extends GmailAccount {
  const Syncing(super.email, super.lastSync, this.fetched);

  final int fetched;
}

/// Google no longer honours the consent (the user revoked it, or the grant
/// expired). Nothing is lost; linking again resumes.
final class NeedsReconnect extends GmailAccount {
  const NeedsReconnect(super.email, super.lastSync);
}

/// The last run could not reach Gmail; the next open or resume tries again.
final class Offline extends GmailAccount {
  const Offline(super.email, super.lastSync);
}

/// Gmail answers but cannot be used (the API is off for the app, or the grant
/// lacks the scope). Reconnecting would not help, so it is no reconnect state.
final class Unreachable extends GmailAccount {
  const Unreachable(super.email, super.lastSync);
}

/// Whether Gmail may drive the background read: an account is linked and its
/// consent still stands. [NeedsReconnect] cannot read, so it counts as not
/// linked; [Offline] is only a passing network failure. While the store is
/// still loading nothing is known, so this is false.
bool gmailLinkedForBackground(GmailState s) =>
    s is GmailAccount && s is! NeedsReconnect;

const _emailKey = 'gmail_email';
const _syncKey = 'gmail_last_sync';
const _historyKey = 'gmail_history_id';

/// The values kept for the link, in secure storage. The key store cannot
/// delete, so a cleared value is an empty one.
class GmailStore {
  const GmailStore(this._keys);

  final KeyStore _keys;

  /// The linked address, or null.
  Future<String?> email() async {
    final bytes = await _keys.read(_emailKey);
    if (bytes == null || bytes.isEmpty) return null;
    return utf8.decode(bytes, allowMalformed: true);
  }

  /// When the last complete run began (UTC), or null before the first.
  Future<DateTime?> lastSync() async {
    final bytes = await _keys.read(_syncKey);
    if (bytes == null || bytes.isEmpty) return null;
    final millis = int.tryParse(utf8.decode(bytes, allowMalformed: true));
    return millis == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true);
  }

  /// The Gmail `historyId` read before the last complete run, or null.
  Future<String?> historyId() async {
    final bytes = await _keys.read(_historyKey);
    if (bytes == null || bytes.isEmpty) return null;
    return utf8.decode(bytes, allowMalformed: true);
  }

  Future<void> saveHistoryId(String id) =>
      _keys.write(_historyKey, utf8.encode(id));

  Future<void> saveEmail(String email) =>
      _keys.write(_emailKey, utf8.encode(email));

  Future<void> saveLastSync(DateTime at) => _keys.write(
    _syncKey,
    utf8.encode('${at.toUtc().millisecondsSinceEpoch}'),
  );

  /// Forgets the last run, so the next one reads the whole 12 months again.
  Future<void> clearLastSync() async {
    await _keys.write(_syncKey, const []);
    await _keys.write(_historyKey, const []);
  }

  Future<void> clear() async {
    await _keys.write(_emailKey, const []);
    await clearLastSync();
  }
}

final gmailStoreProvider = Provider<GmailStore>(
  (ref) => GmailStore(ref.watch(keyStoreProvider)),
);

/// Holds the [GmailState]. Starts as [GmailLoading] and reads the store once,
/// unless a link or run has already set it.
class GmailController extends Notifier<GmailState> {
  @override
  GmailState build() {
    // After build returns, so a store that throws at once can still set state.
    unawaited(Future.microtask(_load));
    return const GmailLoading();
  }

  Future<void> _load() async {
    GmailState found = const NotLinked();
    try {
      final store = ref.read(gmailStoreProvider);
      final email = await store.email();
      if (email != null) found = Linked(email, await store.lastSync());
    } on Object {
      // An unreadable store looks like no link; the Settings page offers it.
    }
    if (ref.mounted && state is GmailLoading) state = found;
  }

  void set(GmailState next) => state = next;
}

final gmailStateProvider = NotifierProvider<GmailController, GmailState>(
  GmailController.new,
);
