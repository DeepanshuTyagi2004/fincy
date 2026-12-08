import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';
import 'gmail_client.dart';
import 'gmail_providers.dart';
import 'gmail_state.dart';

/// The first run reads this far back.
const gmailBackfillWindow = Duration(days: 365);

/// A catch-up starts this long before the last run, so mail that arrived
/// while it ran is not missed. Duplicates are ignored by message id.
const gmailOverlap = Duration(days: 1);

/// The longest `q` sent to Gmail; longer sender lists use several queries.
const gmailMaxQuery = 1500;

/// Messages fetched at once.
const _fetchBatch = 8;

final gmailSyncProvider = Provider<GmailSync>(GmailSync.new);

/// The sender queries for Gmail: one `from:(a OR b …) after:<epoch>` per
/// group of [senders] that fits [maxLength]. A `@domain` entry loses its `@`.
List<String> gmailQueries(
  List<String> senders,
  DateTime since, {
  int maxLength = gmailMaxQuery,
}) {
  final after = ' after:${since.millisecondsSinceEpoch ~/ 1000}';
  final names = {
    for (final s in senders) s.startsWith('@') ? s.substring(1) : s,
  };
  final queries = <String>[];
  var group = <String>[];
  String build(List<String> g) => 'from:(${g.join(' OR ')})$after';
  for (final name in names) {
    if (group.isNotEmpty && build([...group, name]).length > maxLength) {
      queries.add(build(group));
      group = [];
    }
    group.add(name);
  }
  if (group.isNotEmpty) queries.add(build(group));
  return queries;
}

/// Reads bank mail from Gmail into the engine. One run at a time: a start
/// while one is going joins it. Mail text is parsed in memory and dropped.
class GmailSync {
  GmailSync(this._ref);

  final Ref _ref;
  Future<void>? _running;

  /// The first run (12 months, newest first) or a catch-up from the last
  /// run minus a day. Never throws: the outcome is the [GmailState].
  Future<void> catchUp() =>
      _running ??= _guarded().whenComplete(() => _running = null);

  /// A new sender needs its own history: forget the last run and read the
  /// whole 12 months again (mail already read is skipped by message id).
  Future<void> rescan() async {
    await _ref.read(gmailStoreProvider).clearLastSync();
    await catchUp();
  }

  Future<void> _guarded() async {
    try {
      await _run();
    } on Object {
      // A store or engine failure: leave the state as it is, try next open.
    }
  }

  void _set(GmailState s) => _ref.read(gmailStateProvider.notifier).set(s);

  Future<void> _run() async {
    final store = _ref.read(gmailStoreProvider);
    final email = await store.email();
    if (email == null) return;
    final last = await store.lastSync();
    final started = _ref.read(nowProvider);
    final since = last == null
        ? started.subtract(gmailBackfillWindow)
        : last.subtract(gmailOverlap);
    final auth = _ref.read(gmailAuthorizerProvider);
    _set(Syncing(email, last, 0));
    try {
      for (var attempt = 0; attempt < 2; attempt++) {
        final token = await auth.silentToken();
        if (token == null) return _set(NeedsReconnect(email, last));
        try {
          final done = await _read(token, email, last, since);
          // Unlinked while it ran: keep nothing.
          if (!done) return;
          await store.saveLastSync(started);
          _set(Linked(email, started));
          return;
        } on GmailAuthError {
          // An expired cached token: drop it and ask once more.
          await auth.invalidate(token);
        }
      }
      _set(NeedsReconnect(email, last));
    } on GmailQuotaStop {
      _set(Linked(email, last));
    } on Object {
      // Offline, or any other failure: the next open or resume tries again.
      _set(Offline(email, last));
    }
  }

  Future<bool> _read(
    String token,
    String email,
    DateTime? last,
    DateTime since,
  ) async {
    final client = _ref.read(gmailClientProvider);
    final engine = _ref.read(engineProvider);
    final seen = <String>{};
    var fetched = 0;
    for (final q in gmailQueries(await engine.emailSenderQuery(), since)) {
      String? page;
      do {
        final ids = await client.list(token, q, pageToken: page);
        page = ids.nextPageToken;
        final fresh = [
          for (final id in ids.ids)
            if (seen.add(id)) id,
        ];
        for (var i = 0; i < fresh.length; i += _fetchBatch) {
          final batch = fresh.skip(i).take(_fetchBatch);
          final mails = await Future.wait([
            for (final id in batch) client.get(token, id),
          ]);
          await engine.ingestEmails([...mails.nonNulls]);
          fetched += mails.length;
          // Unlinked mid-run: stop reading.
          if (_ref.read(gmailStateProvider) is NotLinked) return false;
          _set(Syncing(email, last, fetched));
        }
      } while (page != null);
    }
    return true;
  }
}
