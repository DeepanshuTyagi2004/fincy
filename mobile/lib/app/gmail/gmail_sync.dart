import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../clock.dart';
import '../format.dart';
import '../ledger_writes.dart';
import '../providers.dart';
import 'gmail_authorizer.dart';
import 'gmail_client.dart';
import 'gmail_providers.dart';
import 'gmail_state.dart';

/// The first run reads this far back.
const gmailBackfillWindow = Duration(days: 365);

/// A catch-up starts this long before the last run, so mail that arrived
/// while it ran is not missed. Duplicates are ignored by message id.
const gmailOverlap = Duration(minutes: 10);

/// How often the open app asks Gmail whether new mail came (#141).
const gmailPollEvery = Duration(seconds: 15);

/// How long polls pause after Gmail's quota stop (#141).
const gmailPollBackoff = Duration(minutes: 2);

/// The longest one background Gmail run works (#159): the background worker
/// gives the whole read 60 s. A run that spends it stops between requests and
/// saves no sync time; the next run skips what it already read.
const gmailBackgroundBudget = Duration(seconds: 30);

/// The longest a background run waits for Google's silent token.
const gmailTokenTimeout = Duration(seconds: 10);

/// The token wait [GmailSync.pollBackground] uses; tests shorten it.
final gmailTokenTimeoutProvider = Provider<Duration>(
  (ref) => gmailTokenTimeout,
);

/// The budget [GmailSync.pollBackground] uses; tests shorten it.
final gmailBackgroundBudgetProvider = Provider<Duration>(
  (ref) => gmailBackgroundBudget,
);

/// Sender-query groups read at once.
const _queryConcurrency = 3;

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

  /// Bumped by [cancel]; a run that started under an older number stops
  /// writing anything.
  int _generation = 0;

  /// A rescan came in while a run was going: that run saves no sync time and
  /// a fresh run follows it.
  bool _rerun = false;

  /// The account whose mailbox this session's token already opened; the
  /// profile call is skipped for it until a token is refused or the link
  /// changes.
  String? _verified;

  /// The poll that is going; a poll while one runs joins it.
  Future<void>? _polling;

  /// No poll starts before this time (after a quota stop).
  DateTime? _pausedUntil;

  /// Polls in a row that found no token; the second shows Reconnect, so one
  /// transient Google failure does not.
  int _noToken = 0;

  /// Whether the run just ended finished its read and saved its sync time.
  bool _completed = false;

  /// The run that is going is a background one: it shows nothing, so a
  /// foreground [catchUp] waits for it and then runs its own.
  bool _runningBackground = false;

  /// When the background run that is going must stop; null for a foreground
  /// run, which has no budget.
  DateTime? _budgetEnds;

  /// The background poll that is going.
  Future<void>? _backgroundPolling;

  /// Asked before the run that is going writes; false once the phone is
  /// wiped (another engine's sign-out cannot [cancel] this one).
  late Future<bool> Function() _mayWrite;

  /// The first run (12 months, newest first) or a catch-up from the last
  /// run minus [gmailOverlap]. Never throws: the outcome is the [GmailState].
  Future<void> catchUp() {
    final going = _running;
    if (going != null && _runningBackground) {
      // A silent run must not stand in for one the user can see.
      return going.then((_) => catchUp());
    }
    return _running ??= _loop(false).whenComplete(() => _running = null);
  }

  /// The cheap check behind the 15 s timer, an open, a resume and a pull
  /// (#141): one `users/me/profile` call. Only a changed `historyId` (or none
  /// stored) runs [catchUp]; the id read before that run is stored after it,
  /// so mail that lands during the run is caught by the next poll. Never
  /// throws and never asks for sign-in; a missing token shows Reconnect. Does nothing unless
  /// the account is linked and idle ([Linked], [Offline], [Unreachable]), and
  /// pauses [gmailPollBackoff] after a quota stop.
  Future<void> poll() =>
      _polling ??= _pollOnce().whenComplete(() => _polling = null);

  /// The poll of the headless read (the Android background worker, or the
  /// open app asked by it, #159): the same check and the same incremental
  /// catch-up as [poll], but it never changes what the user sees. A missing
  /// token, another mailbox, a quota stop or any error skips quietly: no
  /// Reconnect, no count toward one, no Syncing, no state change at all; only
  /// a foreground [poll] decides that Gmail needs the user. It never starts the
  /// first backfill, the 12-month re-read or a rescan: with no finished first
  /// run (or a newer bundle that wants a rescan) it skips. Its quota pause and
  /// miss counters live in memory, so a fresh headless engine starts without
  /// them. It has a time budget ([gmailBackgroundBudget], counting the waits
  /// before retries): when it is spent the run stops between requests, saves
  /// no sync time or history id, and keeps the rows already ingested; the next
  /// run lists again but skips the ids already read, so the work shrinks.
  /// Never throws.
  Future<void> pollBackground() => _backgroundPolling ??= _backgroundOnce()
      .whenComplete(() => _backgroundPolling = null);

  Future<void> _backgroundOnce() async {
    if (!_pollable || _running != null) return;
    final paused = _pausedUntil;
    if (paused != null && _ref.read(clockSourceProvider)().isBefore(paused)) {
      return;
    }
    final generation = _generation;
    final store = _ref.read(gmailStoreProvider);
    final client = _ref.read(gmailClientProvider);
    final auth = _ref.read(gmailAuthorizerProvider);
    final clock = _ref.read(clockSourceProvider);
    final ends = clock().add(_ref.read(gmailBackgroundBudgetProvider));
    String? token;
    try {
      final email = await store.email();
      if (email == null || generation != _generation) return;
      // A hung Google call skips the run like a missing token.
      token = await _boundedToken(auth, true);
      if (token == null || generation != _generation) return;
      final profile = await client.profile(
        token,
        expired: () => !clock().isBefore(ends),
      );
      final id = profile.historyId;
      if (generation != _generation ||
          profile.email?.toLowerCase() != email.toLowerCase() ||
          (id != null && id == await store.historyId()) ||
          !_pollable ||
          _running != null) {
        return;
      }
      _verified = email;
      _runningBackground = true;
      _budgetEnds = ends;
      _running = _loop(true).whenComplete(() {
        _running = null;
        _runningBackground = false;
        _budgetEnds = null;
      });
      await _running;
      if (_completed && id != null && generation == _generation) {
        await store.saveHistoryId(id);
      }
    } on GmailQuotaStop {
      _pausedUntil = _ref.read(clockSourceProvider)().add(gmailPollBackoff);
    } on GmailAuthError {
      _verified = null;
      try {
        await _bounded(auth.invalidate(token!), true);
      } on Object {
        // Nothing to drop; a background poll never throws.
      }
    } on Object {
      // Offline or any other failure: the next round tries again.
    }
  }

  /// A silent token. A background run holds the native ingest lease, so a hung
  /// Google call must not hold it for ever: it answers null (skip quietly).
  Future<String?> _boundedToken(GmailAuthorizer auth, bool background) {
    final token = auth.silentToken();
    return background
        ? token.timeout(
            _ref.read(gmailTokenTimeoutProvider),
            onTimeout: () => null,
          )
        : token;
  }

  /// [call] as is for a foreground run; a background run gives up on it after
  /// [gmailTokenTimeoutProvider] (same reason as [_boundedToken]).
  Future<void> _bounded(Future<void> call, bool background) => background
      ? call.timeout(_ref.read(gmailTokenTimeoutProvider), onTimeout: () {})
      : call;

  /// The background run's budget is spent.
  bool get _overBudget {
    final ends = _budgetEnds;
    return ends != null && !_ref.read(clockSourceProvider)().isBefore(ends);
  }

  /// What a request asks before it waits to retry: null for a foreground run.
  bool Function()? get _expired =>
      _budgetEnds == null ? null : () => _overBudget;

  bool get _pollable {
    final s = _ref.read(gmailStateProvider);
    // GmailLoading: the store is still being read (an open); the address
    // comes from the store itself.
    return s is Linked || s is Offline || s is Unreachable || s is GmailLoading;
  }

  Future<void> _pollOnce() async {
    if (!_pollable || _running != null) return;
    final now = _ref.read(clockSourceProvider)();
    final paused = _pausedUntil;
    if (paused != null && now.isBefore(paused)) return;
    final generation = _generation;
    final store = _ref.read(gmailStoreProvider);
    final s = _ref.read(gmailStateProvider);
    final String? email;
    try {
      email = s is GmailAccount ? s.email : await store.email();
    } on Object {
      return;
    }
    if (email == null || generation != _generation) return;
    final auth = _ref.read(gmailAuthorizerProvider);
    final client = _ref.read(gmailClientProvider);
    String? token;
    try {
      token = await auth.silentToken();
      if (generation != _generation) return;
      if (token == null) {
        // As catchUp(): Google no longer gives a token, so the user must
        // reconnect. Only the second poll in a row says so: a null can be a
        // transient Google failure, and polls come often.
        if (++_noToken >= 2) await _reconnect(email, generation);
        return;
      }
      _noToken = 0;
      final profile = await client.profile(token);
      final address = profile.email;
      if (generation != _generation) return;
      if (address == null || address.toLowerCase() != email.toLowerCase()) {
        // The token opens another mailbox: nothing is read, as catchUp().
        await _reconnect(email, generation);
        return;
      }
      final id = profile.historyId;
      final stuck = _ref.read(gmailStateProvider);
      // An unchanged id still runs a catch-up for Offline and Unreachable, so
      // a failed "Sync now" can recover, and while mail an older bundle read
      // is still to be read again.
      if (id != null &&
          id == await store.historyId() &&
          stuck is! Offline &&
          stuck is! Unreachable &&
          (await _ref.read(engineProvider).staleEmailIds()).isEmpty) {
        await _checked(email, now, generation);
        return;
      }
      if (generation != _generation || !_pollable || _running != null) return;
      _verified = email;
      await catchUp();
      if (_completed && id != null && generation == _generation) {
        await store.saveHistoryId(id);
      }
    } on GmailQuotaStop {
      _pausedUntil = _ref.read(clockSourceProvider)().add(gmailPollBackoff);
    } on GmailAuthError {
      // An expired cached token: drop it; the next tick asks again.
      _verified = null;
      try {
        await _bounded(auth.invalidate(token!), true);
      } on Object {
        // Nothing to drop; a poll never throws.
      }
    } on Object {
      // Offline or any other failure: the next tick tries again.
    }
  }

  /// No new mail: everything up to [at] has been read, so "Last synced" moves
  /// with it. It shows a date, so this writes once a day, not every poll.
  Future<void> _checked(String email, DateTime at, int generation) async {
    final s = _ref.read(gmailStateProvider);
    if (s is! Linked) return;
    final last = s.lastSync;
    if (last != null && formatIstDate(last) == formatIstDate(at)) return;
    await _ref.read(gmailStoreProvider).saveLastSync(at);
    if (generation != _generation) return;
    _ref.read(gmailStateProvider.notifier).set(Linked(email, at));
  }

  /// Shows Reconnect unless the link was cancelled meanwhile.
  Future<void> _reconnect(String email, int generation) async {
    _noToken = 0;
    final last = await _ref.read(gmailStoreProvider).lastSync();
    if (generation != _generation) return;
    _ref.read(gmailStateProvider.notifier).set(NeedsReconnect(email, last));
  }

  /// A new sender needs its own history: forget the last run and read the
  /// whole 12 months again (mail already read is skipped by message id). A run
  /// that is going does not count: another follows it.
  Future<void> rescan() async {
    if (_running != null) _rerun = true;
    await _ref.read(gmailStoreProvider).clearLastSync();
    await catchUp();
  }

  /// Stops the run that is going, if any, and waits until it has ended. From
  /// then on it ingests nothing and writes no state.
  Future<void> cancel() async {
    _generation++;
    _rerun = false;
    _verified = null;
    _noToken = 0;
    final running = _running;
    if (running != null) await running;
  }

  Future<void> _loop(bool background) async {
    final generation = _generation;
    do {
      _rerun = false;
      _completed = false;
      await _guarded(generation, background);
    } while (_rerun && generation == _generation);
  }

  Future<void> _guarded(int generation, bool background) async {
    try {
      await _run(generation, background);
    } on Object {
      // A store or engine failure: leave the state as it is, try next open.
    }
  }

  Future<void> _run(int generation, bool background) async {
    bool cancelled() => generation != _generation;
    void set(GmailState s) {
      // A background run shows nothing.
      if (!cancelled() && !background) {
        _ref.read(gmailStateProvider.notifier).set(s);
      }
    }

    final store = _ref.read(gmailStoreProvider);
    _mayWrite = await ledgerWriteGuard(_ref.read(keyStoreProvider));
    final email = await store.email();
    if (email == null || cancelled()) return;
    final last = await store.lastSync();
    final started = _ref.read(nowProvider);
    // A newer bundle lists the whole window again, so mail the older one
    // could not read is read now.
    final whole =
        last == null || await _ref.read(engineProvider).emailNeedsRescan();
    // A background run never backfills or rescans: only an incremental
    // catch-up after a finished first run.
    if (background && whole) return;
    final since = whole
        ? started.subtract(gmailBackfillWindow)
        : last.subtract(gmailOverlap);
    final auth = _ref.read(gmailAuthorizerProvider);
    final client = _ref.read(gmailClientProvider);
    set(Syncing(email, last, 0));
    try {
      for (var attempt = 0; attempt < 2; attempt++) {
        final token = await _boundedToken(auth, background);
        if (cancelled()) return;
        if (token == null) return set(NeedsReconnect(email, last));
        try {
          // The token may be for another Google account on the phone, which
          // would read another mailbox.
          if (_verified != email) {
            final mine = await client.opensMailbox(
              token,
              email,
              expired: _expired,
            );
            if (cancelled()) return;
            if (!mine) return set(NeedsReconnect(email, last));
            _verified = email;
          }
          final done = await _read(token, email, last, since, cancelled, set);
          // Unlinked or rescanned while it ran: save nothing.
          if (!done || _rerun || cancelled()) return;
          if (whole) await _ref.read(engineProvider).markEmailRescanned();
          await store.saveLastSync(started);
          if (!background && !await _reread(token, cancelled)) return;
          _completed = true;
          set(Linked(email, started));
          return;
        } on GmailAuthError {
          // An expired cached token: drop it and ask once more.
          _verified = null;
          await _bounded(auth.invalidate(token), background);
        }
      }
      set(NeedsReconnect(email, last));
    } on GmailQuotaStop {
      // Polls rest too, or the next tick would start the same run again.
      _pausedUntil = _ref.read(clockSourceProvider)().add(gmailPollBackoff);
      set(Linked(email, last));
    } on GmailConfigError {
      set(Unreachable(email, last));
    } on Object {
      // Offline, or any other failure: the next open or resume tries again.
      set(Offline(email, last));
    }
  }

  /// Fetches again the mail an older bundle may have misread, which only the
  /// mailbox still has. Each batch is saved as it goes, so a run that fails
  /// goes on from there next time. False when cancelled or unlinked part-way.
  Future<bool> _reread(String token, bool Function() cancelled) async {
    final engine = _ref.read(engineProvider);
    final client = _ref.read(gmailClientProvider);
    final stale = await engine.staleEmailIds();
    if (stale.isEmpty) return true;
    try {
      for (var i = 0; i < stale.length; i += _fetchBatch) {
        final batch = stale.skip(i).take(_fetchBatch).toList();
        final got = await Future.wait([
          for (final id in batch) client.get(token, id),
        ]);
        if (cancelled() ||
            _ref.read(gmailStateProvider) is NotLinked ||
            !await _mayWrite()) {
          return false;
        }
        // A deleted mail comes back null, and is not asked for again.
        await engine.rereadEmails(Map.fromIterables(batch, got));
      }
    } finally {
      await engine.classifyIfDirty();
    }
    return true;
  }

  /// Reads every page of every sender query. The first run (no [last]) is a
  /// history read: from its first new row the totals stay unsettled until it
  /// ends (#95, #131) and it classifies once at the end. A catch-up ingests every page unclassified
  /// and classifies once at its end, only if it added rows (#125).
  /// False when it was cancelled or unlinked part-way.
  Future<bool> _read(
    String token,
    String email,
    DateTime? last,
    DateTime since,
    bool Function() cancelled,
    void Function(GmailState) set,
  ) async {
    final engine = _ref.read(engineProvider);
    final backfill = last == null;
    if (!backfill) {
      final added = _Added();
      try {
        return await _readPages(
          token,
          email,
          last,
          since,
          cancelled,
          set,
          added,
        );
      } finally {
        // One classify for the whole catch-up, only when a page added rows.
        if (added.rows > 0) await engine.classifyIfDirty();
      }
    }
    engine.beginExternalRun();
    try {
      return await _readPages(
        token,
        email,
        last,
        since,
        cancelled,
        set,
        _Added(),
      );
    } finally {
      await engine.endExternalRun();
    }
  }

  Future<bool> _readPages(
    String token,
    String email,
    DateTime? last,
    DateTime since,
    bool Function() cancelled,
    void Function(GmailState) set,
    _Added added,
  ) async {
    final engine = _ref.read(engineProvider);
    final seen = <String>{};
    final queries = gmailQueries(await engine.emailSenderQuery(), since);
    var fetched = 0;
    var stopped = false;
    var next = 0;

    Future<void> worker() async {
      while (!stopped && next < queries.length) {
        final q = queries[next++];
        final ok = await _readQuery(token, q, seen, cancelled, (n) {
          fetched += n;
          set(Syncing(email, last, fetched));
        }, added);
        if (!ok) stopped = true;
      }
    }

    await Future.wait([
      for (var i = 0; i < _queryConcurrency && i < queries.length; i++)
        worker(),
    ]);
    return !stopped;
  }

  /// Reads every page of one sender query. False when cancelled or unlinked.
  Future<bool> _readQuery(
    String token,
    String q,
    Set<String> seen,
    bool Function() cancelled,
    void Function(int) fetchedMore,
    _Added added,
  ) async {
    final client = _ref.read(gmailClientProvider);
    final engine = _ref.read(engineProvider);
    String? page;
    do {
      if (_overBudget) return false;
      final GmailPage ids;
      try {
        ids = await client.list(token, q, pageToken: page, expired: _expired);
      } on GmailBudgetSpent {
        return false;
      }
      page = ids.nextPageToken;
      final listed = [
        for (final id in ids.ids)
          if (seen.add(id)) id,
      ];
      // Mail an earlier (failed) run already read is not fetched again.
      final known = await engine.knownEmailIds(listed);
      final fresh = [
        for (final id in listed)
          if (!known.contains(id)) id,
      ];
      final mails = <IncomingEmail>[];
      var spent = false;
      try {
        for (var i = 0; i < fresh.length && !spent; i += _fetchBatch) {
          final batch = fresh.skip(i).take(_fetchBatch);
          final got = await Future.wait([
            for (final id in batch) client.get(token, id, expired: _expired),
          ]);
          // Unlinked mid-run: ingest nothing more.
          if (cancelled() || _ref.read(gmailStateProvider) is NotLinked) {
            return false;
          }
          mails.addAll(got.nonNulls);
          fetchedMore(got.length);
          spent = _overBudget;
        }
      } on GmailBudgetSpent {
        spent = true;
      }
      // One ingest per page, never classifying: the first run classifies at
      // the end of its external run, a catch-up once at its end.
      if (mails.isNotEmpty) {
        if (!await _mayWrite()) return false;
        final report = await engine.ingestEmails(mails, classify: false);
        added.rows += report.parsed;
      }
      // Out of time: what was read is in; the next run skips it.
      if (spent) return false;
    } while (page != null);
    return true;
  }
}

/// Rows a catch-up added, counted across its concurrent query groups.
class _Added {
  int rows = 0;
}
