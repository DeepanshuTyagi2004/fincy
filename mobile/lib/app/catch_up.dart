import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth/auth_state.dart';
import 'clock.dart';
import 'gmail/gmail_state.dart';
import 'gmail/gmail_sync.dart';
import '../features/alerts/alert_accepts.dart';
import '../features/alerts/payment_alerts.dart';
import 'import_controller.dart';
import 'notification_ingest.dart';
import 'providers.dart';

/// A read that began this recently counts as the same start: the cold-start
/// `now()` and the first-frame `auto()` must not start two.
const catchUpDoubleStart = Duration(seconds: 5);

/// The shortest gap between two hard refreshes, each a read of the whole SMS
/// inbox and the whole Gmail window. Inside it a hard refresh is a pull.
const hardRefreshEvery = Duration(minutes: 10);

/// The longest pull to refresh shows its spinner. A longer read goes on under
/// the progress glow.
const pullRefreshCap = Duration(seconds: 10);

/// When the last full re-read began (same format as [_lastRunKey]).
const _lastFullKey = 'catch_up_last_full';

/// How long a catch-up waits for the native ingest lease before it skips: the
/// other engine (app or background worker) may be mid-read.
const ingestLeaseWait = 15000;

/// Which read a live signal asks for (#134).
enum LiveSource { sms, notifications }

/// What [CatchUp.hardRefresh] did.
enum HardRefreshResult {
  /// Every read started.
  started,

  /// The last full re-read began less than [hardRefreshEvery] ago: a pull ran
  /// instead.
  tooSoon,

  /// Nobody is signed in and ready.
  notAllowed,
}

/// Starts the message reads: the SMS catch-up (or the backfill it resumes,
/// and a rescan after a parser update), the payment-app notification drain
/// and a linked Gmail account's catch-up. Each read is single-flight itself.
final catchUpProvider = Provider<CatchUp>(CatchUp.new);

class CatchUp {
  CatchUp(this._ref);

  final Ref _ref;
  Future<void>? _pull;
  Future<HardRefreshResult>? _hard;
  Completer<HardRefreshResult>? _decision;
  DateTime? _lastBegan;

  /// Leased catch-ups that were asked for and have not ended (including the
  /// wait behind an earlier one and the wait for the lease).
  int _leasedInFlight = 0;

  /// The end of the last leased catch-up asked for: the next one starts when
  /// it ends, so this engine never has two waiting on the native lease (the
  /// holder's release needs the platform thread the waiter would block).
  Future<void> _tail = Future.value();

  /// Leased catch-ups queued behind the running one and not started yet, by
  /// kind: a second ask of the same kind joins the queued one.
  final Map<String, Future<bool>> _queued = {};

  /// Reads run only for a signed-in user whose app is open (Ready) or
  /// finishing first-run setup.
  bool get _allowed {
    final auth = _ref.read(authStateProvider);
    return auth is Ready || auth is Onboarding;
  }

  /// On app open and resume: reads new SMS and queued notifications every
  /// time (a read with nothing new is one cheap check, #134), and polls Gmail
  /// (one profile call, a catch-up only if it changed, #141). A
  /// call within [catchUpDoubleStart] of a start only re-checks the SMS
  /// permission (one cheap platform call, so a grant or a revoke in system
  /// settings is seen even right after a start).
  Future<void> auto() async {
    if (!_allowed) return;
    final now = _ref.read(clockSourceProvider)();
    if (_startedWithin(now, catchUpDoubleStart)) {
      // A leased read in flight (or waiting for the lease) already checks the
      // permission; a recheck beside it could start an import unleased. With
      // none in flight the recheck runs under the lease itself.
      if (_leasedInFlight == 0) {
        await _leased(
          _ref.read(importControllerProvider.notifier).recheckPermission,
        );
      }
      return;
    }
    _begin(now);
  }

  /// Starts the reads at once, whatever the last start: the moment the user
  /// becomes ready (sign-in, end of setup).
  void now() {
    if (_allowed) _begin(_ref.read(clockSourceProvider)());
  }

  /// A signal that the inbox or the notification queue changed while the app
  /// is open (#134): one read of that source, never Gmail (the open app's
  /// 15 s poll covers it), no spinner. Does
  /// nothing unless the user is signed in, unlocked and past setup. A signal
  /// during a read makes it read once more, so nothing that arrived meanwhile
  /// is missed.
  Future<void> live(LiveSource source) {
    if (_ref.read(authStateProvider) is! Ready) return Future.value();
    return _leased(
      () => switch (source) {
        LiveSource.sms =>
          _ref.read(importControllerProvider.notifier).requestRun(),
        LiveSource.notifications =>
          _ref.read(notificationAccessProvider.notifier).requestSync(),
      },
      kind: 'live-${source.name}',
    );
  }

  /// The headless read (the background worker, or the open app asked by it):
  /// the SMS and notification reads, then a Gmail catch-up for a linked
  /// mailbox (#159), a classify of what they added and the alerts sync. Banks
  /// send no SMS under 500 rupees, only mail, so mail must alert with the app
  /// closed. The Gmail part is [GmailSync.pollBackground]: a silent token
  /// only, never a screen, never a change to the Gmail state the user sees,
  /// never a backfill or rescan, and it never throws; no link, no token, a
  /// quota stop or a mailbox without a finished first run skips it quietly.
  /// It runs inside the ingest lease on purpose, so the open app's catch-ups
  /// and this one do not read the inbox and the mailbox at once. The foreground
  /// Gmail poll is not leased; the dedup of the ingest is what protects the
  /// data from a mail read twice. The price is a lease held for the Gmail run;
  /// [gmailBackgroundBudget] (30 s) bounds it, and a run that spends it still
  /// ends with the classify and the alerts sync. Does nothing unless the user
  /// is Ready or Locked (a locked app still owes the user the alerts; the read
  /// needs no key the lock withholds). True when the read ran (the lease was
  /// granted).
  Future<bool> background() {
    final auth = _ref.read(authStateProvider);
    if (auth is! Ready && auth is! Locked) return Future.value(false);
    return _leased(() async {
      await _readLocal();
      await _ref.read(gmailSyncProvider).pollBackground();
      await _ref.read(engineProvider).classifyIfDirty();
    }, kind: 'background');
  }

  /// Runs [body] under the native ingest lease (after applying the Yes taps
  /// of the notifications, [applyAlertAccepts]), then syncs the payment
  /// alerts, so two engines never read the inbox at once and every catch-up
  /// ends with the alerts equal to the ledger. A lease that is not granted
  /// skips the whole catch-up and answers false. The lease is always
  /// released; a failing alert sync never fails the read (the next catch-up
  /// syncs again).
  ///
  /// Catch-ups of one engine run one after another, never two at the native
  /// lease. One with a [kind] that waits behind a running one is joined by a
  /// later ask of the same kind (it would read the same things).
  Future<bool> _leased(Future<void> Function() body, {String? kind}) {
    final queued = kind == null ? null : _queued[kind];
    if (queued != null) return queued;
    final waits = _leasedInFlight > 0;
    _leasedInFlight++;
    final run = _tail.then((_) {
      if (kind != null) _queued.remove(kind);
      return _leasedNow(body);
    });
    if (kind != null && waits) _queued[kind] = run;
    _tail = run.then<void>((_) {}, onError: (Object _) {});
    return run.whenComplete(() => _leasedInFlight--);
  }

  Future<bool> _leasedNow(Future<void> Function() body) async {
    final host = _ref.read(hostApiProvider);
    if (!await host.acquireIngestLease(ingestLeaseWait)) return false;
    try {
      try {
        // First: the Yes taps made on notifications since the last catch-up,
        // so the alerts sync below already sees those payments as handled.
        await applyAlertAccepts(_ref);
      } on Object {
        // Never logged; a failing answer never fails the read.
      }
      await body();
      try {
        await _ref.read(paymentAlertsProvider).sync();
      } on Object {
        // Never logged: the text may carry amounts or merchants.
      }
      return true;
    } finally {
      await host.releaseIngestLease();
    }
  }

  /// Pull to refresh: reads new SMS and queued notifications at once
  /// (single-flight) and completes when they and the classify have ended, or
  /// after [pullRefreshCap]. It never waits for Gmail: that runs alongside and
  /// its rows appear when written.
  Future<void> pull() => _pull ??= _pullOnce().whenComplete(() => _pull = null);

  Future<void> _pullOnce() async {
    if (!_allowed) return;
    final now = _ref.read(clockSourceProvider)();
    _lastBegan = now;
    _pollGmail();
    try {
      await _leased(
        () => _readLocal().then(
          (_) => _ref.read(engineProvider).classifyIfDirty(),
        ),
        kind: 'local',
      ).timeout(pullRefreshCap);
    } on TimeoutException {
      // The read goes on under the progress glow; only the spinner ends.
    }
  }

  Future<void> _readLocal() => Future.wait([
    _ref.read(importControllerProvider.notifier).requestRun(),
    // Android only: reads what the notification listener queued.
    _ref.read(notificationAccessProvider.notifier).requestSync(),
  ]);

  /// Hard refresh: re-reads the whole SMS inbox and Gmail's 12 months, drains
  /// the notifications, and completes when the reads have ended and the ledger
  /// is settled, or after [pullRefreshCap]. Inside [hardRefreshEvery] of the
  /// last one it runs [pull] and answers [HardRefreshResult.tooSoon]. A call
  /// while one runs joins it. Nothing is deleted; each read ends with its own
  /// classify of the whole ledger.
  ///
  /// [onDecided] gets the answer as soon as it is known (reads started, or
  /// too soon), before the reads settle, so a note can show at once.
  Future<HardRefreshResult> hardRefresh({
    void Function(HardRefreshResult)? onDecided,
  }) {
    if (_hard == null) {
      final decision = _decision = Completer<HardRefreshResult>();
      _hard = _hardOnce(decision).whenComplete(() {
        _hard = null;
        _decision = null;
      });
    }
    if (onDecided != null) unawaited(_decision!.future.then(onDecided));
    return _hard!;
  }

  Future<HardRefreshResult> _hardOnce(
    Completer<HardRefreshResult> decision,
  ) async {
    if (!_allowed) {
      decision.complete(HardRefreshResult.notAllowed);
      return HardRefreshResult.notAllowed;
    }
    final now = _ref.read(clockSourceProvider)();
    final last = await _readTime(_lastFullKey);
    if (last != null &&
        !now.isBefore(last) &&
        now.difference(last) < hardRefreshEvery) {
      decision.complete(HardRefreshResult.tooSoon);
      await pull();
      return HardRefreshResult.tooSoon;
    }
    Future<void>? gmail;
    // Only a granted lease starts the reads, saves the time and decides
    // `started`; Gmail's network call runs beside the lease, not inside it.
    final runs = _leased(() {
      unawaited(_saveTime(_lastFullKey, now));
      if (!decision.isCompleted) decision.complete(HardRefreshResult.started);
      if (_ref.read(authStateProvider) is Ready) {
        gmail = _ref.read(gmailSyncProvider).rescan();
      }
      return Future.wait([
        _ref.read(importControllerProvider.notifier).rereadAll(),
        _ref.read(notificationAccessProvider.notifier).sync(),
      ]);
    });
    try {
      final granted = await runs
          .then((granted) async {
            if (!granted) return false;
            await gmail;
            await _settled();
            return true;
          })
          .timeout(pullRefreshCap);
      if (!granted) return _notStarted(decision);
    } on TimeoutException {
      // The reads go on under the progress glow; only the spinner ends. No
      // answer yet means the lease is still awaited: nothing started.
      if (!decision.isCompleted) return _notStarted(decision);
    }
    return HardRefreshResult.started;
  }

  /// The lease was not granted: no read ran and the time was not saved, so
  /// the next refresh is not held off.
  HardRefreshResult _notStarted(Completer<HardRefreshResult> decision) {
    if (!decision.isCompleted) decision.complete(HardRefreshResult.tooSoon);
    return HardRefreshResult.tooSoon;
  }

  bool _startedWithin(DateTime now, Duration span) {
    final began = _lastBegan;
    return began != null &&
        !now.isBefore(began) &&
        now.difference(began) < span;
  }

  void _begin(DateTime now) {
    _lastBegan = now;
    unawaited(_leased(_readLocal, kind: 'auto').then((_) => _finishClassify()));
    _pollGmail();
  }

  /// A background read only runs the quick classify and its process may end
  /// before the full one (groups, patterns): the open or resume runs it.
  Future<void> _finishClassify() async {
    try {
      await _ref.read(engineProvider).flushClassify();
    } on Object {
      // Never logged. Still pending: the next open or resume tries again.
    }
  }

  /// Polls a linked Gmail account, never awaited by a caller that shows a
  /// spinner: only for a Ready user.
  void _pollGmail() {
    if (_ref.read(authStateProvider) is! Ready) return;
    unawaited(_ref.read(gmailSyncProvider).poll());
  }

  Future<void> _saveTime(String key, DateTime now) async {
    try {
      await _ref
          .read(keyStoreProvider)
          .write(key, utf8.encode('${now.millisecondsSinceEpoch}'));
    } on Object {
      // A time that cannot be stored only means the next open catches up
      // again; the reads themselves go on.
    }
  }

  Future<DateTime?> _readTime(String key) async {
    final bytes = await _ref.read(keyStoreProvider).read(key);
    final millis = bytes == null
        ? null
        : int.tryParse(utf8.decode(bytes, allowMalformed: true));
    return millis == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true);
  }

  Future<void> _settled() {
    final settled = Completer<void>();
    final sub = _ref.listen(settledProvider, (_, next) {
      if (next.value == true && !settled.isCompleted) settled.complete();
    }, fireImmediately: true);
    return settled.future.whenComplete(sub.close);
  }
}

/// A message read is going: the SMS import, catch-up or rescan, a Gmail
/// sync, the notification drain, or the classify that ends any of them. It
/// shows the progress glow (#115).
final readGoingProvider = Provider<bool>((ref) {
  if (ref.watch(settledProvider).value == false) return true;
  if (ref.watch(notificationDrainProvider)) return true;
  if (ref.watch(gmailStateProvider) is Syncing) return true;
  return switch (ref.watch(importControllerProvider)) {
    ImportRunning() || ImportRescanning() => true,
    _ => false,
  };
});
