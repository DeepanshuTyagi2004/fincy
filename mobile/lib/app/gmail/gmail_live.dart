import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_state.dart';
import 'gmail_sync.dart';

/// Polls Gmail every [gmailPollEvery] while the app is resumed and the user
/// is [Ready] (#141). Nothing runs in the background: the timer stops the
/// moment either condition ends. `ImportLifecycle` reports the app's
/// resumed state; the sign-in state is watched here.
final gmailLiveProvider = Provider<GmailLive>((ref) {
  final live = GmailLive(ref);
  ref.listen(
    authStateProvider,
    (_, next) => live._set(ready: next is Ready),
    fireImmediately: true,
  );
  ref.onDispose(live.stop);
  return live;
});

class GmailLive {
  GmailLive(this._ref);

  final Ref _ref;
  Timer? _timer;
  bool _resumed = false;
  bool _ready = false;

  /// The app is in the foreground ([resumed]) or not.
  void setResumed(bool resumed) => _set(resumed: resumed);

  /// Stops the timer for good (the app view is gone).
  void stop() {
    _resumed = false;
    _sync();
  }

  void _set({bool? resumed, bool? ready}) {
    _resumed = resumed ?? _resumed;
    _ready = ready ?? _ready;
    _sync();
  }

  void _sync() {
    if (_resumed && _ready) {
      _timer ??= Timer.periodic(
        gmailPollEvery,
        (_) => unawaited(_ref.read(gmailSyncProvider).poll()),
      );
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }
}
