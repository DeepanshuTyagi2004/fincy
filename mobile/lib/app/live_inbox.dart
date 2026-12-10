import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../platform/contract.g.dart';
import '../features/splits/pending_people.dart';
import '../features/splits/person_view.dart';
import '../features/splits/splits_repository.dart';
import 'catch_up.dart';
import 'import_controller.dart' show hostApiProvider;
import 'providers.dart' show engineProvider;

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

  /// The worker asks the open app for a read: one background catch-up, then
  /// it is told the read is done (also when it failed or was skipped).
  @override
  void readInBackground() => unawaited(readBackground());

  /// [CatchUp.background], then (when it read) tells the other engines the
  /// ledger changed here, so an open app refreshes, then `backgroundReadDone`.
  /// Never throws: the worker must always hear back, and an error text may
  /// carry message data.
  Future<void> readBackground() async {
    // A read that failed midway may still have written some rows.
    var wrote = false;
    try {
      wrote = await _ref.read(catchUpProvider).background();
    } on Object {
      wrote = true;
    }
    try {
      if (wrote) await _ref.read(hostApiProvider).ledgerChangedElsewhere();
    } on Object {
      // The open app refreshes at its next read.
    }
    try {
      await _ref.read(hostApiProvider).backgroundReadDone();
    } on Object {
      // The worker times out by itself.
    }
  }

  /// Another engine wrote the ledger (or the pending people, or a split): the
  /// open streams and the splits screens read again.
  @override
  void ledgerChanged() {
    _ref.read(engineProvider).notifyExternalWrite();
    _ref
      ..invalidate(pendingPeopleProvider)
      ..invalidate(balancesProvider)
      ..invalidate(groupsProvider)
      ..invalidate(groupDetailProvider)
      ..invalidate(personViewProvider);
  }
}
