import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../platform/contract.g.dart';
import 'auth/auth_state.dart';
import 'import_controller.dart';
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

  bool get _android => ref.read(platformProvider) == TargetPlatform.android;

  @override
  bool? build() =>
      ref.read(platformProvider) == TargetPlatform.android ? null : false;

  /// Opens Android's Notification access screen.
  Future<void> openSettings() =>
      ref.read(hostApiProvider).openNotificationAccessSettings();

  /// Does nothing on iPhone, while signed out or locked, or while a run is
  /// going. A platform failure leaves the state and the queue as they were.
  Future<void> sync() async {
    final auth = ref.read(authStateProvider);
    if (!_android || _running || !(auth is Ready || auth is Onboarding)) return;
    _running = true;
    try {
      final host = ref.read(hostApiProvider);
      final engine = ref.read(engineProvider);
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
        if (batch.isEmpty) break;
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
        await host.ackNotifications([for (final m in batch) m.key]);
        if (batch.length < notificationBatch) break;
      }
      // One classify for the whole drain; a no-op when nothing was added.
      await engine.classifyIfDirty();
    } on PlatformException {
      // Recoverable: the next open or resume tries again.
    } finally {
      _running = false;
      if (ref.mounted) ref.read(notificationDrainProvider.notifier).set(false);
    }
  }
}
