import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../platform/contract.g.dart';
import 'auth/auth_state.dart';
import 'import_controller.dart';
import 'ledger_writes.dart';
import 'providers.dart';

/// How many queued notifications one native call hands over.
const notificationBatch = 100;

/// Whether the user has switched Fincy on under Android's Notification access:
/// null until the first check, always false on iPhone. [NotificationAccess.sync]
/// runs on app open and every resume (from `ImportLifecycle`): it pushes the
/// gate patterns down, re-checks access, and when access is on reads what the
/// listener queued into the engine. Queued text only ever lives in `RawText`.
final notificationAccessProvider = NotifierProvider<NotificationAccess, bool?>(
  NotificationAccess.new,
);

/// True while queued notifications are read into the engine: one of the reads
/// the progress glow shows (#115).
final notificationDrainProvider = NotifierProvider<NotificationDrain, bool>(
  NotificationDrain.new,
);

class NotificationDrain extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool draining) => state = draining;
}

class NotificationAccess extends Notifier<bool?> {
  bool _running = false;
  Future<void>? _inFlight;

  /// The [requestSync] loop in flight, and whether a request came in during
  /// it.
  Future<void>? _requests;
  bool _again = false;

  bool get _android => ref.read(platformProvider) == TargetPlatform.android;

  /// Signed in, whatever the lock: signed out, the host is never called.
  bool get _allowed {
    final auth = ref.read(authStateProvider);
    return auth is Ready || auth is Locked || auth is Onboarding;
  }

  @override
  bool? build() =>
      ref.read(platformProvider) == TargetPlatform.android ? null : false;

  /// Opens Android's Notification access screen.
  Future<void> openSettings() =>
      ref.read(hostApiProvider).openNotificationAccessSettings();

  /// Re-reads only whether access is on, with no drain: the cheap check on
  /// resume, so Home and Settings follow a switch made in Android's screen
  /// even when the full read was skipped (#160). A platform failure leaves the
  /// state as it was.
  Future<void> recheck() async {
    if (!_android || !_allowed) return;
    try {
      final access = await ref.read(hostApiProvider).notificationAccessState();
      if (ref.mounted) state = access;
    } on Object {
      // The next resume or read checks again.
    }
  }

  /// Does nothing on iPhone, while signed out, or while a run is going. A
  /// locked app drains too: the background alerts need it, and the drain needs
  /// no key the lock withholds. A platform failure leaves the state and the
  /// queue as they were.
  Future<void> sync() async {
    if (!_android || _running || !_allowed) return;
    _running = true;
    final run = _drain();
    _inFlight = run;
    try {
      await run;
    } finally {
      _running = false;
      _inFlight = null;
    }
  }

  /// A drain that cannot miss a notification queued while it ran (#134):
  /// during a drain it returns the same future and marks one more drain for
  /// when the current one ends, however many requests come in.
  Future<void> requestSync() {
    if (_requests != null) {
      _again = true;
      return _requests!;
    }
    return _requests = _syncRequested().whenComplete(() => _requests = null);
  }

  /// Never throws: it is fired without an await from the live signal, and
  /// [sync] treats a failed drain as nothing read.
  Future<void> _syncRequested() async {
    try {
      do {
        _again = false;
        try {
          await _inFlight;
        } on Object {
          // That drain reports its own failure.
        }
        await sync();
      } while (_again && ref.mounted);
    } on Object {
      // The queue stays as it was; the next signal or resume reads it.
    }
  }

  Future<void> _drain() async {
    try {
      final host = ref.read(hostApiProvider);
      final engine = ref.read(engineProvider);
      final mayWrite = await ledgerWriteGuard(ref.read(keyStoreProvider));
      // Pushed before the access check, so the listener has the patterns the
      // moment the user switches access on, even with the app closed.
      final wire = engine.gatePolicy.toWire();
      await host.applyGatePolicy(
        GatePolicyWireMsg(
          senderPattern: wire.senderPattern,
          currencyPattern: wire.currencyPattern,
          credentialPatterns: wire.credentialPatterns,
        ),
      );
      final access = await host.notificationAccessState();
      if (ref.mounted) state = access;
      if (!access) {
        // Nothing may sit queued while the user has switched this off.
        await host.clearNotifications();
        return;
      }
      final drain = ref.read(notificationDrainProvider.notifier);
      while (ref.mounted) {
        final batch = await host.peekNotifications(notificationBatch);
        // A wipe elsewhere since the drain began: these are no longer ours.
        if (batch.isEmpty || !await mayWrite()) break;
        drain.set(true);
        await engine.ingestNotifications([
          for (final m in batch)
            IncomingNotification(
              key: m.key,
              packageName: m.packageName,
              title: RawText(m.title),
              text: RawText(m.text),
              postedAt: DateTime.fromMillisecondsSinceEpoch(
                m.postedAtMillis,
                isUtc: true,
              ),
            ),
        ], classify: false);
        // Acked only now: a failed ingest above leaves the batch queued, and a
        // crash before this line just re-ingests it (the engine dedupes).
        await host.ackNotifications([for (final m in batch) m.id]);
        if (batch.length < notificationBatch) break;
      }
      // One classify for the whole drain; a no-op when nothing was added.
      await engine.classifyIfDirty();
    } on PlatformException {
      // Recoverable: the next open or resume tries again.
    } finally {
      if (ref.mounted) ref.read(notificationDrainProvider.notifier).set(false);
    }
  }
}
