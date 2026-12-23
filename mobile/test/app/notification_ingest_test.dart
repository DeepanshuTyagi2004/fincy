import 'dart:async';

import 'package:fincy/app/app.dart';
import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/import_controller.dart';
import 'package:fincy/app/local_data.dart';
import 'package:fincy/app/notification_ingest.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/platform/contract.g.dart';
import 'package:fincy_engine/fincy_engine.dart' show FincyEngine, LedgerEntry;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_host_api.dart';
import '../support/memory_key_store.dart';
import '../support/shell_harness.dart';

NotificationMsg _gpay(String key) => NotificationMsg(
  id: key,
  key: key,
  packageName: 'com.google.android.apps.nbu.paisa.user',
  title: 'Paid ₹499 to Swiggy',
  text: 'Payment successful',
  postedAtMillis: DateTime.utc(2026, 12, 8, 4, 30).millisecondsSinceEpoch,
);

Future<List<LedgerEntry>> _ledger(
  WidgetTester tester,
  FincyEngine engine,
) async => (await tester.runAsync(() => engine.watchLedger().first))!;

Future<void> _real(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 150)),
  );
  await tester.pump(const Duration(seconds: 1));
}

void _resume(WidgetTester tester) {
  for (final s in [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(s);
  }
}

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(FincyApp)));

void main() {
  shellTest('drain on resume ingests and clears', (tester) async {
    final engine = await openEngine(tester);
    final host = FakeHostApi(inbox: [])
      ..notificationAccess = true
      ..notificationQueue.add(_gpay('k1'));
    var now = DateTime.utc(2026, 12, 9, 6);
    await pumpApp(
      tester,
      engine,
      host: host,
      importOnOpen: true,
      clock: () => now,
    );
    await _real(tester);
    expect(host.notificationQueue, isEmpty);
    expect(host.drainLimits, isNotEmpty);
    expect(await _ledger(tester, engine), hasLength(1));
    expect(_container(tester).read(notificationAccessProvider), true);

    host.notificationQueue.add(
      NotificationMsg(
        id: 'k2',
        key: 'k2',
        packageName: 'com.google.android.apps.nbu.paisa.user',
        title: 'Paid ₹120 to Cafe',
        text: 'Payment successful',
        postedAtMillis: DateTime.utc(2026, 12, 8, 6).millisecondsSinceEpoch,
      ),
    );
    // Past the catch-up gap (#115): a resume reads again.
    now = now.add(const Duration(minutes: 16));
    _resume(tester);
    await _real(tester);
    expect(host.notificationQueue, isEmpty);
    // The gate patterns went down so the listener can use them while closed.
    expect(host.policies, isNotEmpty);
    expect(await _ledger(tester, engine), hasLength(2));
  });

  shellTest('successful ingest acks the ids', (tester) async {
    final engine = await openEngine(tester);
    final host = FakeHostApi(inbox: [])
      ..notificationAccess = true
      ..notificationQueue.addAll([_gpay('k1'), _gpay('k2')]);
    await pumpApp(tester, engine, host: host, importOnOpen: true);
    await _real(tester);
    expect(host.ackedIds, ['k1', 'k2']);
    expect(host.notificationQueue, isEmpty);
  });

  shellTest('failed ingest keeps the queue (no ack)', (tester) async {
    final engine = await openEngine(tester);
    final host = FakeHostApi(inbox: [])
      ..notificationAccess = true
      ..notificationQueue.add(_gpay('k1'));
    await pumpApp(tester, engine, host: host);
    // A closed engine makes ingestNotifications throw.
    await tester.runAsync(engine.close);
    final sync = _container(tester).read(notificationAccessProvider.notifier);
    final failed = await tester.runAsync(() async {
      try {
        await sync.sync();
        return false;
      } on StateError {
        return true;
      }
    });
    expect(failed, isTrue);
    expect(host.drainLimits, isNotEmpty);
    expect(host.ackedIds, isEmpty);
    expect(host.notificationQueue, hasLength(1));
  });

  shellTest('a queue bigger than one batch is drained in batches', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    final host = FakeHostApi(inbox: [])
      ..notificationAccess = true
      ..notificationQueue.addAll([for (var i = 0; i < 120; i++) _gpay('k$i')]);
    await pumpApp(tester, engine, host: host, importOnOpen: true);
    await _real(tester);
    expect(host.notificationQueue, isEmpty);
    expect(host.drainLimits.length, greaterThanOrEqualTo(2));
    // The batches only insert; the drain classifies once at its end (#125).
    // The SMS import that ran alongside may add at most one more.
    expect(engine.classifyRuns, lessThanOrEqualTo(2));
  });

  shellTest('no access shows nothing and empties the queue', (tester) async {
    final engine = await openEngine(tester);
    final host = FakeHostApi(inbox: [])..notificationQueue.add(_gpay('k1'));
    await pumpApp(tester, engine, host: host, importOnOpen: true);
    await _real(tester);
    expect(host.drainLimits, isEmpty);
    expect(host.notificationQueue, isEmpty);
    expect(await _ledger(tester, engine), isEmpty);
    expect(_container(tester).read(notificationAccessProvider), false);
  });

  shellTest('iPhone never asks the host', (tester) async {
    final engine = await openEngine(tester);
    final host = FakeHostApi(inbox: [])..notificationAccess = true;
    await pumpApp(
      tester,
      engine,
      host: host,
      importOnOpen: true,
      platform: TargetPlatform.iOS,
    );
    await _real(tester);
    final c = _container(tester);
    expect(c.read(notificationAccessProvider), false);
    await c.read(notificationAccessProvider.notifier).sync();
    expect(host.drainLimits, isEmpty);
    expect(host.policies, isEmpty);
  });

  shellTest('nothing is read while signed out', (tester) async {
    final engine = await openEngine(tester);
    final host = FakeHostApi(inbox: [])
      ..notificationAccess = true
      ..notificationQueue.add(_gpay('k1'));
    await pumpApp(
      tester,
      engine,
      host: host,
      importOnOpen: true,
      initialLocation: '/signin',
      settle: false,
      overrides: [
        initialAuthStateProvider.overrideWithValue(const SignedOut()),
      ],
    );
    await _real(tester);
    expect(host.drainLimits, isEmpty);
    expect(host.notificationQueue, hasLength(1));
  });

  shellTest('recheck does nothing while signed out', (tester) async {
    final engine = await openEngine(tester);
    final host = FakeHostApi(inbox: [])..notificationAccess = true;
    await pumpApp(
      tester,
      engine,
      host: host,
      importOnOpen: true,
      initialLocation: '/signin',
      settle: false,
      overrides: [
        initialAuthStateProvider.overrideWithValue(const SignedOut()),
      ],
    );
    final c = _container(tester);
    await c.read(notificationAccessProvider.notifier).recheck();
    expect(c.read(notificationAccessProvider), isNull);
  });

  shellTest('a host failure is swallowed', (tester) async {
    final engine = await openEngine(tester);
    final host = FakeHostApi(inbox: [])
      ..notificationAccess = true
      ..drainFails = true
      ..notificationQueue.add(_gpay('k1'));
    await pumpApp(tester, engine, host: host, importOnOpen: true);
    await _real(tester);
    expect(tester.takeException(), isNull);
    expect(host.notificationQueue, hasLength(1));
  });

  shellTest('wiping local data empties the queue', (tester) async {
    final engine = await openEngine(tester);
    final host = FakeHostApi(inbox: [])..notificationQueue.add(_gpay('k1'));
    await pumpApp(tester, engine, host: host);
    final wipe = FutureProvider<void>(wipeLocalData);
    await tester.runAsync(() => _container(tester).read(wipe.future));
    expect(host.notificationQueue, isEmpty);
  });

  shellTest('a wipe empties the queued Yes taps', (tester) async {
    final engine = await openEngine(tester);
    final host = FakeHostApi(inbox: [])
      ..accepts.add(AlertAcceptMsg(txnId: 7, category: 'food'));
    await pumpApp(tester, engine, host: host);
    final wipe = FutureProvider<void>(wipeLocalData);
    await tester.runAsync(() => _container(tester).read(wipe.future));
    expect(host.accepts, isEmpty);
  });

  shellTest('a wipe goes on when the Yes taps cannot be read', (tester) async {
    final engine = await openEngine(tester);
    final host = FakeHostApi(inbox: [])..acceptsFail = true;
    await pumpApp(tester, engine, host: host);
    final wipe = FutureProvider<void>(wipeLocalData);
    await tester.runAsync(() => _container(tester).read(wipe.future));
    expect(host.acceptTakes, 1);
  });

  shellTest('openSettings goes to the host', (tester) async {
    final engine = await openEngine(tester);
    final host = FakeHostApi(inbox: []);
    await pumpApp(tester, engine, host: host, importOnOpen: true);
    await _container(
      tester,
    ).read(notificationAccessProvider.notifier).openSettings();
    expect(host.notificationSettingsOpened, 1);
  });

  group('requestSync', () {
    late FincyEngine engine;
    late FakeHostApi host;
    late ProviderContainer container;

    setUp(() async {
      engine = await openMemoryEngine();
      host = FakeHostApi(inbox: [])..notificationAccess = true;
      container = ProviderContainer(
        overrides: [
          initialAuthStateProvider.overrideWithValue(const Ready()),
          engineProvider.overrideWithValue(engine),
          hostApiProvider.overrideWithValue(host),
          keyStoreProvider.overrideWithValue(MemoryKeyStore()),
          platformProvider.overrideWithValue(TargetPlatform.android),
        ],
      );
      addTearDown(container.dispose);
    });
    tearDown(() => engine.close());

    NotificationAccess access() =>
        container.read(notificationAccessProvider.notifier);
    int syncs() => host.policies.length;

    test('idle: it drains once', () async {
      host.notificationQueue.add(_gpay('k1'));
      await access().requestSync();
      expect(syncs(), 1);
      expect(host.notificationQueue, isEmpty);
    });

    test('during a drain it joins it and drains once more, however many '
        'requests', () async {
      final hold = Completer<void>();
      host
        ..notificationHold = hold.future
        ..notificationQueue.add(_gpay('k1'));
      final first = access().requestSync();
      await Future<void>.delayed(Duration.zero);
      final others = [access().requestSync(), access().requestSync()];
      expect(others.every((f) => identical(f, first)), isTrue);
      expect(syncs(), 1);
      hold.complete();
      await first;
      expect(syncs(), 2, reason: 'exactly one rerun');
    });

    test('a drain that throws does not throw from requestSync; a later '
        'one still runs', () async {
      host.accessError = StateError('boom');
      await access().requestSync();
      expect(syncs(), 1);
      host.accessError = null;
      host.notificationQueue.add(_gpay('k1'));
      await access().requestSync();
      expect(syncs(), 2);
      expect(host.notificationQueue, isEmpty);
    });

    test('an update under the same key that arrives mid-drain is read too, '
        'and a plain repeat of the text makes no second payment', () async {
      NotificationMsg post(String id, String title, int minute) =>
          NotificationMsg(
            id: id,
            key: 'k1',
            packageName: 'com.google.android.apps.nbu.paisa.user',
            title: title,
            text: 'Payment successful',
            postedAtMillis: DateTime.utc(
              2026,
              12,
              8,
              4,
              minute,
            ).millisecondsSinceEpoch,
          );
      host
        ..notificationQueue.add(post('a', 'Paid ₹499 to Swiggy', 30))
        ..onPeek = () {
          host
            ..onPeek = null
            ..notificationQueue.addAll([
              post('b', 'Paid ₹499 to Swiggy', 31),
              post('c', 'Paid ₹120 to Cafe', 32),
            ]);
        };
      await access().sync();
      expect(host.notificationQueue.map((m) => m.id), ['b', 'c']);
      await access().sync();
      expect(host.ackedIds, ['a', 'b', 'c']);
      expect(await engine.watchLedger().first, hasLength(2));
    });

    test('a request during a direct sync waits for it, then drains', () async {
      final hold = Completer<void>();
      host.notificationHold = hold.future;
      final direct = access().sync();
      await Future<void>.delayed(Duration.zero);
      final requested = access().requestSync();
      hold.complete();
      await direct;
      await requested;
      expect(syncs(), 2);
    });
  });
}
