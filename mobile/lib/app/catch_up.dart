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
/// (#115). Pull to refresh does not wait for it.
const catchUpEvery = Duration(minutes: 15);

/// The longest pull to refresh shows its spinner. A longer read goes on under
/// the progress glow.
const pullRefreshCap = Duration(seconds: 10);

/// When the last catch-up started (milliseconds since the epoch, UTC).
const _lastRunKey = 'catch_up_last_run';

/// Starts the message reads: the SMS catch-up (or the backfill it resumes,
/// and a rescan after a parser update), the payment-app notification drain
/// and a linked Gmail account's catch-up. Each read is single-flight itself.
final catchUpProvider = Provider<CatchUp>(CatchUp.new);

class CatchUp {
  CatchUp(this._ref);

  final Ref _ref;
  Future<void>? _pull;

  /// Reads run only for a signed-in user whose app is open (Ready) or
  /// finishing first-run setup.
  bool get _allowed {
    final auth = _ref.read(authStateProvider);
    return auth is Ready || auth is Onboarding;
  }

  /// On app open and resume: starts the reads when the last catch-up began
  /// [catchUpEvery] ago or more; otherwise it only re-checks the SMS
  /// permission, which is one cheap platform call.
  Future<void> auto() async {
    if (!_allowed) return;
    final now = _ref.read(clockSourceProvider)();
    final last = await _lastRun();
    final recent =
        last != null &&
        !now.isBefore(last) &&
        now.difference(last) < catchUpEvery;
    if (recent) {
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

  List<Future<void>> _begin(DateTime now) {
    unawaited(_saveLastRun(now));
    return [
      _ref.read(importControllerProvider.notifier).start(),
      // Android only: reads what the notification listener queued.
      _ref.read(notificationAccessProvider.notifier).sync(),
      if (_ref.read(authStateProvider) is Ready)
        _ref.read(gmailSyncProvider).catchUpInBackground(),
    ];
  }

  Future<void> _saveLastRun(DateTime now) async {
    try {
      await _ref
          .read(keyStoreProvider)
          .write(_lastRunKey, utf8.encode('${now.millisecondsSinceEpoch}'));
    } on Object {
      // A time that cannot be stored only means the next open catches up
      // again; the reads themselves go on.
    }
  }

  Future<DateTime?> _lastRun() async {
    final bytes = await _ref.read(keyStoreProvider).read(_lastRunKey);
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
