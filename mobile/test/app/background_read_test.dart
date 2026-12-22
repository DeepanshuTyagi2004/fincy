import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/catch_up.dart';
import 'package:fincy/app/clock.dart';
import 'package:fincy/app/import_controller.dart';
import 'package:fincy/app/notification_ingest.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/onboarding/notification_permission.dart';
import 'package:fincy/platform/contract.g.dart';
import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_host_api.dart';
import '../support/flow_harness.dart';
import '../support/memory_key_store.dart';
import '../support/shell_harness.dart';

/// The live app engine (not the headless one, which maps Locked to Ready)
/// asked by the background worker to read.
void main() {
  /// 2026-12-10 11:30 IST.
  final now = DateTime.utc(2026, 12, 10, 6);

  // A debit today at a shop the directory does not know, so Home's Today list
  // (and so the alerts) holds it.
  InboxSmsMsg newPayment() {
    final row = inboxRow(10, 'hdfc_upi_sent', now);
    return InboxSmsMsg(
      id: row.id,
      sender: row.sender,
      body: row.body.replaceAll('SWIGGY', 'RAJU KIRANA'),
      receivedAtMillis: row.receivedAtMillis,
    );
  }

  Future<(FakeHostApi, ProviderContainer)> open(
    AuthState auth, {
    Duration fullClassifyDelay = Duration.zero,
  }) async {
    final engine = await openMemoryEngine(fullClassifyDelay: fullClassifyDelay);
    addTearDown(engine.close);
    final host = FakeHostApi(inbox: [newPayment()]);
    final c = ProviderContainer(
      overrides: [
        initialAuthStateProvider.overrideWithValue(auth),
        engineProvider.overrideWithValue(engine),
        hostApiProvider.overrideWithValue(host),
        platformProvider.overrideWithValue(TargetPlatform.android),
        keyStoreProvider.overrideWithValue(MemoryKeyStore()),
        notificationPermissionProvider.overrideWithValue(FakeNotifications()),
        clockSourceProvider.overrideWithValue(() => now),
        emptyReadRetriesProvider.overrideWithValue(const [Duration.zero]),
      ],
    );
    addTearDown(c.dispose);
    return (host, c);
  }

  for (final auth in [const Ready(), const Locked()]) {
    test(
      'background read posts the alert for a new SMS while ${auth.runtimeType}',
      () async {
        final (host, c) = await open(auth);
        expect(await c.read(catchUpProvider).background(), isTrue);
        expect(host.postedBatches, hasLength(1));
        expect(host.postedBatches.single.alerts, hasLength(1));
      },
    );
  }

  // The quick classify of a background read leaves groups and patterns behind.
  test('the next open runs the full classify once', () async {
    final (_, c) = await open(
      const Ready(),
      fullClassifyDelay: const Duration(hours: 1),
    );
    final engine = c.read(engineProvider);
    await c.read(catchUpProvider).background();
    final runs = engine.classifyRuns;
    Future<void> openApp() async {
      c.read(catchUpProvider).now();
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }

    await openApp();
    expect(engine.classifyRuns, runs + 1);
    await openApp();
    expect(engine.classifyRuns, runs + 1);
  });

  for (final auth in [
    const SignedOut(),
    const Onboarding(OnboardingStep.name),
  ]) {
    test('background read posts nothing while ${auth.runtimeType}', () async {
      final (host, c) = await open(auth);
      expect(await c.read(catchUpProvider).background(), isFalse);
      expect(host.postedBatches, isEmpty);
    });
  }

  test(
    'a locked app drains the notification queue; a signed-out one not',
    () async {
      for (final auth in [const Locked(), const SignedOut()]) {
        final (host, c) = await open(auth);
        host.notificationAccess = true;
        await c.read(notificationAccessProvider.notifier).sync();
        expect(host.drainLimits.isNotEmpty, auth is Locked);
      }
    },
  );

  // The foreground live read (InboxWatcher signal) posts too; decision #143
  // has no foreground exception.
  test('a live read in the foreground posts the alert for a new SMS', () async {
    final (host, c) = await open(const Ready());
    await c.read(catchUpProvider).live(LiveSource.sms);
    expect(host.postedBatches, hasLength(1));
    expect(host.postedBatches.single.alerts, hasLength(1));
  });

  // A kick after a finished run is read again, not dropped.
  test('a second SMS after a finished read is read and posted', () async {
    final (host, c) = await open(const Locked());
    final catchUp = c.read(catchUpProvider);
    await catchUp.background();
    final row = inboxRow(
      20,
      'sbi_upi_debit',
      now.add(const Duration(minutes: 1)),
    );
    host.inbox.add(
      InboxSmsMsg(
        id: row.id,
        sender: row.sender,
        body: row.body.replaceAll('CHAI POINT', 'MOHAN STALL'),
        receivedAtMillis: row.receivedAtMillis,
      ),
    );
    await catchUp.background();
    expect(host.postedBatches.last.alerts, hasLength(1));
    expect(host.postedBatches, hasLength(2));
  });
}
