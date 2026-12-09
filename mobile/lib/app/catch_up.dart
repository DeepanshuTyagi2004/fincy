import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth/auth_state.dart';
import 'clock.dart';
import 'gmail/gmail_state.dart';
import 'gmail/gmail_sync.dart';
import 'import_controller.dart';
import 'notification_ingest.dart';
import 'providers.dart';

/// The shortest gap between two automatic catch-ups on app open and resume
/// (#125): only a guard against rapid app-switch thrash, since each catch-up
/// is incremental and cheap. Pull to refresh does not wait for it.
const catchUpMinGap = Duration(seconds: 30);

/// A read that began this recently counts as the same start: the cold-start
/// `now()` and the first-frame `auto()` must not start two.
const catchUpDoubleStart = Duration(seconds: 5);

/// The shortest gap between two hard refreshes, each a read of the whole SMS
/// inbox and the whole Gmail window. Inside it a hard refresh is a pull.
const hardRefreshEvery = Duration(minutes: 10);

/// The longest pull to refresh shows its spinner. A longer read goes on under
/// the progress glow.
const pullRefreshCap = Duration(seconds: 10);

/// When the last catch-up started (milliseconds since the epoch, UTC).
const _lastRunKey = 'catch_up_last_run';

/// When the last full re-read began (same format as [_lastRunKey]).
const _lastFullKey = 'catch_up_last_full';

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

  /// Reads run only for a signed-in user whose app is open (Ready) or
  /// finishing first-run setup.
  bool get _allowed {
    final auth = _ref.read(authStateProvider);
    return auth is Ready || auth is Onboarding;
  }

  /// On app open and resume: starts the reads when the last catch-up began
  /// [catchUpMinGap] ago or more (and none began in the last
  /// [catchUpDoubleStart]); otherwise it only re-checks the SMS
  /// permission (which is one cheap platform call, so a grant or a revoke in
  /// system settings is seen even right after a start).
  Future<void> auto() async {
    if (!_allowed) return;
    final now = _ref.read(clockSourceProvider)();
    final last = await _lastRun();
    final recent =
        last != null &&
        !now.isBefore(last) &&
        now.difference(last) < catchUpMinGap;
    if (_startedWithin(now, catchUpDoubleStart) || recent) {
      await _ref.read(importControllerProvider.notifier).recheckPermission();
      return;
    }
    _begin(now);
  }

  /// Starts the reads at once, whatever the last run: the moment the user
  /// becomes ready (sign-in, end of setup).
  void now() {
    if (_allowed) _begin(_ref.read(clockSourceProvider)());
  }

  /// Pull to refresh: starts the reads at once (single-flight) and completes
  /// when they have ended and the ledger is settled, or after
  /// [pullRefreshCap].
  Future<void> pull() => _pull ??= _pullOnce().whenComplete(() => _pull = null);

  Future<void> _pullOnce() async {
    if (!_allowed) return;
    final runs = Future.wait(_begin(_ref.read(clockSourceProvider)()));
    try {
      await runs.then((_) => _settled()).timeout(pullRefreshCap);
    } on TimeoutException {
      // The read goes on under the progress glow; only the spinner ends.
    }
  }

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
    unawaited(_saveTime(_lastFullKey, now));
    unawaited(_saveTime(_lastRunKey, now));
    final runs = Future.wait([
      _ref.read(importControllerProvider.notifier).rereadAll(),
      _ref.read(notificationAccessProvider.notifier).sync(),
      if (_ref.read(authStateProvider) is Ready)
        _ref.read(gmailSyncProvider).rescan(),
    ]);
    decision.complete(HardRefreshResult.started);
    try {
      await runs.then((_) => _settled()).timeout(pullRefreshCap);
    } on TimeoutException {
      // The reads go on under the progress glow; only the spinner ends.
    }
    return HardRefreshResult.started;
  }

  bool _startedWithin(DateTime now, Duration span) {
    final began = _lastBegan;
    return began != null &&
        !now.isBefore(began) &&
        now.difference(began) < span;
  }

  List<Future<void>> _begin(DateTime now) {
    _lastBegan = now;
    unawaited(_saveTime(_lastRunKey, now));
    return [
      _ref.read(importControllerProvider.notifier).start(),
      // Android only: reads what the notification listener queued.
      _ref.read(notificationAccessProvider.notifier).sync(),
      if (_ref.read(authStateProvider) is Ready)
        _ref.read(gmailSyncProvider).catchUpInBackground(),
    ];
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

  Future<DateTime?> _lastRun() => _readTime(_lastRunKey);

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
