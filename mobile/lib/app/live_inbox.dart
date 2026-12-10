import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../platform/contract.g.dart';
import 'catch_up.dart';

/// Turns the native live signals into reads while the app is open (#134). The
/// signals carry no message data; each asks [CatchUp.live] for one read of its
/// source. Registered by `ImportLifecycle` on Android.
final liveInboxProvider = Provider<LiveInbox>(LiveInbox.new);

class LiveInbox implements FincyEventsApi {
  LiveInbox(this._ref);

  final Ref _ref;

  @override
  void inboxChanged() =>
      unawaited(_ref.read(catchUpProvider).live(LiveSource.sms));

  @override
  void notificationQueued() =>
      unawaited(_ref.read(catchUpProvider).live(LiveSource.notifications));

  // Wired by a later task; the signals are ignored until then.
  @override
  void readInBackground() {}

  @override
  void ledgerChanged() {}
}
