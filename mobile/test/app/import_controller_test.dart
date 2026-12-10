import 'dart:async';

import 'package:fincy/app/catch_up.dart' show readGoingProvider;
import 'package:fincy/app/engine_user_name.dart';
import 'package:fincy/app/import_controller.dart';
import 'package:fincy/app/user_name.dart';
import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/onboarding_flag.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/platform/android_bridge.dart';
import 'package:fincy/platform/contract.g.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_host_api.dart';
import '../support/memory_key_store.dart';
import '../support/shell_harness.dart';

void main() {
  late FincyEngine engine;
  late FakeHostApi host;
  late ProviderContainer container;
  late List<ImportStatus> seen;
  late MemoryKeyStore keys;

  ProviderContainer open({
    TargetPlatform platform = TargetPlatform.android,
    AuthState auth = const Ready(),
  }) {
    final c = ProviderContainer(
      overrides: [
        initialAuthStateProvider.overrideWithValue(auth),
        engineProvider.overrideWithValue(engine),
        hostApiProvider.overrideWithValue(host),
        platformProvider.overrideWithValue(platform),
        keyStoreProvider.overrideWithValue(keys),
        emptyReadRetriesProvider.overrideWithValue(const [
          Duration.zero,
          Duration.zero,
        ]),
      ],
    );
    seen = [];
    c.listen(importControllerProvider, (_, s) => seen.add(s));
    addTearDown(c.dispose);
    return c;
  }

  ImportController controller() =>
      container.read(importControllerProvider.notifier);
  ImportStatus status() => container.read(importControllerProvider);
  Future<List<LedgerEntry>> ledger() => engine.watchLedger().first;

  setUp(() async {
    engine = await openMemoryEngine();
    host = FakeHostApi(inbox: sampleInbox());
    keys = MemoryKeyStore();
    container = open();
  });
  tearDown(() => engine.close());

  test('starts idle on Android and unsupported elsewhere', () {
    expect(status(), isA<ImportIdle>());
    container = open(platform: TargetPlatform.iOS);
    expect(status(), isA<ImportUnsupported>());
  });

  test('iOS never touches the host', () async {
    container = open(platform: TargetPlatform.iOS);
    await controller().start();
    expect(status(), isA<ImportUnsupported>());
    expect(host.calls, isEmpty);
    expect(container.read(smsPermissionGrantedProvider), isTrue);
  });

  test('without permission it waits and asks for nothing', () async {
    host.permission = SmsPermissionStateMsg.denied;
    await controller().start();
    expect(status(), isA<ImportPermissionMissing>());
    expect(host.requests, 0);
    expect(host.pageCalls, 0);
    expect(container.read(smsPermissionGrantedProvider), isFalse);
  });

  test('permission is unknown until the first check', () {
    expect(container.read(smsPermissionGrantedProvider), isNull);
  });

  test('granted permission imports history with progress', () async {
    await controller().start();
    final running = seen.whereType<ImportRunning>().toList();
    expect(running.first.progress.scanned, 0);
    expect(running.last.progress.scanned, 5);
    final done = status() as ImportDone;
    expect(done.progress.scanned, 5);
    expect(done.progress.parsed, 5);
    expect(await ledger(), hasLength(5));
    expect((await engine.importState()).backfillDone, isTrue);
    expect(container.read(smsPermissionGrantedProvider), isTrue);
  });

  test('a cold-start catch-up with nothing new never shows running', () async {
    await controller().start();
    container = open();
    await controller().start();
    expect(seen, isNotEmpty);
    expect(seen, everyElement(isA<ImportDone>()));
  });

  test('a second start catches up on new messages only', () async {
    await controller().start();
    host.inbox.addAll([
      inboxRow(60, 'hdfc_card_spent', DateTime.utc(2026, 12, 10)),
      inboxRow(70, 'hdfc_refund_for_failed', DateTime.utc(2026, 12, 11)),
    ]);
    host.calls.clear();
    seen.clear();
    await controller().start();
    final done = status() as ImportDone;
    // The catch-up adds to the first run's totals. The five stored messages
    // are re-read by the overlap probe, which counts nothing for them.
    expect(done.progress.scanned, 5 + 2);
    expect(done.progress.duplicates, 0);
    expect(done.progress.parsed, 5 + 1);
    // A finished import stays finished: no flash back to running or zero.
    expect(seen, everyElement(isA<ImportDone>()));
    expect(
      seen.map((s) => (s as ImportDone).progress.scanned),
      everyElement(greaterThanOrEqualTo(5)),
    );
    // Only forward reads: the cheap top check and pages after the cursor.
    expect(
      host.calls.where((c) => c != 'policy' && c != 'top'),
      everyElement('page-after'),
    );
    expect(await ledger(), hasLength(6));
  });

  Future<void> markBundleUpdated() => engine.database.customStatement(
    "UPDATE cursors SET value = 0 WHERE name = 'bundleVersionScanned'",
  );

  test(
    'after a finished import, a bundle update runs one rescan and shows it',
    () async {
      await controller().start();
      await markBundleUpdated();
      expect(await engine.needsRescan(), isTrue);
      seen.clear();
      await controller().start();
      final rescans = seen.whereType<ImportRescanning>().toList();
      expect(rescans, isNotEmpty);
      // The rescan reads the same messages again: the earlier "checked" and
      // duplicate counts stay as they were, never doubled and never zero.
      expect(rescans.map((s) => s.progress.scanned), everyElement(5));
      expect(rescans.map((s) => s.progress.admitted), everyElement(5));
      final done = status() as ImportDone;
      expect(done.progress.scanned, 5);
      expect(done.progress.admitted, 5);
      expect(done.progress.duplicates, 0);
      expect(done.progress.parsed, greaterThanOrEqualTo(5));
      expect(await engine.needsRescan(), isFalse);
      expect(await ledger(), hasLength(5));
    },
  );

  group('rereadAll', () {
    test('rescans the whole inbox though no parser update asks', () async {
      await controller().start();
      expect(await engine.needsRescan(), isFalse);
      seen.clear();
      final before = await ledger();
      await controller().rereadAll();
      expect(seen.whereType<ImportRescanning>(), isNotEmpty);
      final done = status() as ImportDone;
      expect(done.progress.scanned, 5, reason: 'totals are not doubled');
      expect(await ledger(), hasLength(before.length));
    });

    test('the glow shows during it', () async {
      await controller().start();
      var going = false;
      container.listen(importControllerProvider, (_, _) {
        going = going || container.read(readGoingProvider);
      });
      await controller().rereadAll();
      expect(going, isTrue);
    });

    test('a first import with no backfill is that backfill', () async {
      await controller().rereadAll();
      expect(status(), isA<ImportDone>());
      expect(seen.whereType<ImportRescanning>(), isEmpty);
      expect(await ledger(), hasLength(5));
    });

    test('waits for a running import and never overlaps it', () async {
      final hold = Completer<void>();
      host.hold = hold.future;
      final start = controller().start();
      await Future<void>.delayed(Duration.zero);
      var reread = false;
      final all = controller().rereadAll().then((_) => reread = true);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(reread, isFalse);
      hold.complete();
      await start;
      await all;
      expect(reread, isTrue);
      expect(status(), isA<ImportDone>());
    });

    test('a second call joins the first', () async {
      await controller().start();
      final a = controller().rereadAll();
      expect(identical(a, controller().rereadAll()), isTrue);
      await a;
    });

    test('a start during a re-read does nothing', () async {
      await controller().start();
      final hold = Completer<void>();
      host.hold = hold.future;
      host.calls.clear();
      final all = controller().rereadAll();
      await Future<void>.delayed(Duration.zero);
      await controller().start().timeout(const Duration(seconds: 1));
      expect(host.calls.where((c) => c.startsWith('page')), isEmpty);
      hold.complete();
      await all;
    });

    test('does nothing on iPhone', () async {
      container = open(platform: TargetPlatform.iOS);
      await controller().rereadAll();
      expect(status(), isA<ImportUnsupported>());
      expect(host.calls, isEmpty);
    });

    test('does nothing when signed out', () async {
      container = open(auth: const SignedOut());
      await controller().rereadAll();
      expect(host.calls, isEmpty);
    });

    test('without permission it ends permission-missing', () async {
      host.permission = SmsPermissionStateMsg.denied;
      await controller().rereadAll();
      expect(status(), isA<ImportPermissionMissing>());
      expect(host.pageCalls, 0);
    });
  });

  test('a rescan that fails ends failed', () async {
    await controller().start();
    await markBundleUpdated();
    host.failFromPage = 1;
    host.pageError = PlatformException(code: 'read-failed');
    // The catch-up before the rescan reads page 1 and fails.
    await controller().start();
    expect(status(), isA<ImportFailed>());
  });

  test('no rescan when the bundle did not change', () async {
    await controller().start();
    seen.clear();
    await controller().start();
    expect(seen.whereType<ImportRescanning>(), isEmpty);
    expect(await engine.needsRescan(), isFalse);
  });

  test('the user name reaches the engine and updates on change', () async {
    await engine.ingest([
      fixtureSms(
        'hdfc_upi_sent',
        receivedAt: DateTime.utc(2026, 12, 6),
        rename: {'SWIGGY': 'ASHA DEVI RAO'},
      ),
    ]);
    Future<LedgerClass> klass() async => (await ledger()).single.ledgerClass;
    final name = NotifierProvider<_Name, String>(_Name.new);
    final c = ProviderContainer(
      overrides: [
        engineProvider.overrideWithValue(engine),
        userNameProvider.overrideWith((ref) => ref.watch(name)),
      ],
    );
    addTearDown(c.dispose);
    c.listen(engineUserNameProvider, (_, _) {});
    await pumpEventQueue();
    expect(await klass(), LedgerClass.spend);
    c.read(name.notifier).rename('Asha Rao');
    await pumpEventQueue();
    expect(await klass(), LedgerClass.transfer);
    c.read(name.notifier).rename('');
    await pumpEventQueue();
    expect(await klass(), LedgerClass.spend);
  });

  test(
    'a user name the engine cannot save is not an unhandled error',
    () async {
      final name = NotifierProvider<_Name, String>(_Name.new);
      final c = ProviderContainer(
        overrides: [
          engineProvider.overrideWithValue(engine),
          userNameProvider.overrideWith((ref) => ref.watch(name)),
        ],
      );
      addTearDown(c.dispose);
      c.listen(engineUserNameProvider, (_, _) {});
      await pumpEventQueue();
      await engine.database.customStatement('DROP TABLE transactions');
      c.read(name.notifier).rename('Asha Rao');
      // The failed save is swallowed; an escape would fail this test.
      await pumpEventQueue();
    },
  );

  test('an unfinished backfill resumes from its cursor', () async {
    host
      ..failFromPage = 2
      ..pageError = PlatformException(code: 'read-failed');
    await controller().start();
    expect(status(), isA<ImportFailed>());
    expect((await engine.importState()).backfillDone, isFalse);
    host.failFromPage = null;
    host.calls.clear();
    await controller().start();
    expect(status(), isA<ImportDone>());
    expect(host.calls.where((c) => c != 'policy'), everyElement('page-before'));
    expect(await ledger(), hasLength(5));
  });

  test('revoked permission stops import and keeps data', () async {
    host.failFromPage = 2;
    host.pageError = PlatformException(code: 'permission-denied');
    await controller().start();
    expect(status(), isA<ImportPermissionMissing>());
    expect(await ledger(), hasLength(5));
    expect(container.read(smsPermissionGrantedProvider), isFalse);
  });

  group('recheckPermission before any run', () {
    test('an unfinished backfill starts', () async {
      await controller().recheckPermission();
      expect(host.pageCalls, greaterThan(0));
      expect(status(), isA<ImportDone>());
    });

    test('a finished import is marked done without reading', () async {
      await controller().start();
      container = open();
      host.calls.clear();
      await controller().recheckPermission();
      expect(status(), isA<ImportDone>());
      expect(host.pageCalls, 0);
    });
  });

  group('requestRun', () {
    // One permission read per run; a run with nothing new reads no page
    // (the inbox top is unchanged, #134), so pages cannot count runs.
    int runs() => host.permissionChecks;

    test('idle: it starts a run', () async {
      await controller().requestRun();
      expect(status(), isA<ImportDone>());
      expect(runs(), 1);
    });

    test('during a run it joins it and reads once more, however many '
        'requests', () async {
      await controller().start();
      expect(runs(), 1);
      final hold = Completer<void>();
      host.hold = hold.future;
      final first = controller().requestRun();
      await Future<void>.delayed(Duration.zero);
      final second = controller().requestRun();
      final third = controller().requestRun();
      final fourth = controller().requestRun();
      expect(identical(first, second), isTrue);
      expect(identical(first, third) && identical(first, fourth), isTrue);
      expect(runs(), 2);
      hold.complete();
      await first;
      expect(runs(), 3, reason: 'exactly one rerun');
    });

    test('a request during a full re-read waits for it, then reads', () async {
      await controller().start();
      final hold = Completer<void>();
      host.hold = hold.future;
      final reread = controller().rereadAll();
      await Future<void>.delayed(Duration.zero);
      final before = runs();
      final requested = controller().requestRun();
      await Future<void>.delayed(Duration.zero);
      expect(runs(), before);
      hold.complete();
      await reread;
      await requested;
      expect(runs(), before + 1);
    });

    test('a queued rerun does not start after stop()', () async {
      await controller().start();
      final hold = Completer<void>();
      host.hold = hold.future;
      final requested = controller().requestRun();
      await Future<void>.delayed(Duration.zero);
      unawaited(controller().requestRun());
      final before = runs();
      final stopped = controller().stop();
      hold.complete();
      await stopped;
      await requested;
      expect(runs(), before, reason: 'no run after stop');
    });

    test(
      'without permission it ends permission-missing, no retry loop',
      () async {
        host.permission = SmsPermissionStateMsg.denied;
        await controller().requestRun();
        await controller().requestRun();
        expect(status(), isA<ImportPermissionMissing>());
        expect(host.pageCalls, 0);
        expect(host.calls.where((c) => c == 'top'), isEmpty);
      },
    );
  });

  test('a read error is recoverable: failed, data kept, retry works', () async {
    host
      ..failFromPage = 2
      ..pageError = PlatformException(code: 'query-failed', message: 'x');
    await controller().start();
    expect((status() as ImportFailed).message, 'query-failed');
    expect(await ledger(), hasLength(5));
    host.failFromPage = null;
    await controller().start();
    expect(status(), isA<ImportDone>());
  });

  test('a failure message never carries error or message text', () async {
    final body = host.inbox.first.body;
    host
      ..failFromPage = 1
      ..pageError = StateError(body);
    await controller().start();
    final message = (status() as ImportFailed).message;
    expect(message, 'StateError');
    expect(message, isNot(contains(body)));
  });

  test('an empty first read right after the grant is read again', () async {
    host.emptyReads = 2;
    await controller().start();
    final done = status() as ImportDone;
    expect(done.progress.scanned, 5);
    expect(done.progress.parsed, 5);
    expect(seen.whereType<ImportDone>(), hasLength(1));
    expect((await engine.importState()).backfillDone, isTrue);
  });

  test('the app waits about 3.5 s in all for an empty first read', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final waits = c.read(emptyReadRetriesProvider);
    expect(
      waits.fold(Duration.zero, (a, b) => a + b),
      const Duration(milliseconds: 3500),
    );
  });

  test('an inbox that stays empty ends done after the retries', () async {
    host.inbox.clear();
    await controller().start();
    expect((status() as ImportDone).progress.scanned, 0);
    // The first read and one per retry wait.
    expect(host.pageCalls, 3);
    expect((await engine.importState()).backfillDone, isFalse);
  });

  test('only one run at a time', () async {
    final first = controller().start();
    await controller().start();
    await first;
    // One backfill: two page calls (the page, then the empty one).
    expect(host.pageCalls, 2);
    expect(status(), isA<ImportDone>());
  });

  test(
    'an unreadable permission counts as missing, never as granted',
    () async {
      host = _BrokenPermission();
      container = open();
      await controller().start();
      expect(status(), isA<ImportPermissionMissing>());
      expect(container.read(smsPermissionGrantedProvider), isFalse);
      expect(host.pageCalls, 0);
    },
  );

  test('a granted check does not end the first-run flow', () async {
    host.permission = SmsPermissionStateMsg.granted;
    container = open(auth: const Onboarding(OnboardingStep.import));
    await controller().start();
    expect(status(), isA<ImportDone>());
    expect(await readOnboarded(keys), isFalse);
    expect(keys.values, isEmpty);
  });

  test('nothing runs while signed out', () async {
    host.permission = SmsPermissionStateMsg.granted;
    container = open(auth: const SignedOut());
    await controller().start();
    expect(status(), isA<ImportIdle>());
    expect(await ledger(), isEmpty);
    expect(host.pageCalls, 0);
  });

  test('a locked app still reads (the background alerts need it)', () async {
    host.permission = SmsPermissionStateMsg.granted;
    container = open(auth: const Locked());
    await controller().start();
    expect(status(), isA<ImportDone>());
    expect(await ledger(), hasLength(5));
  });

  test('signing out ends a run and clears its status', () async {
    host.permission = SmsPermissionStateMsg.granted;
    container = open();
    final progress = StreamController<ImportProgress>();
    final run = controller().follow(progress.stream);
    progress.add(
      const ImportProgress(
        scanned: 1,
        admitted: 0,
        parsed: 0,
        duplicates: 0,
        rejected: 0,
        unknown: 0,
        nonFinancial: 0,
        done: false,
      ),
    );
    await pumpEventQueue();
    expect(status(), isA<ImportRunning>());
    container.read(authStateProvider.notifier).signOut();
    await pumpEventQueue();
    expect(status(), isA<ImportIdle>());
    // A late event of the old run changes nothing.
    progress.add(
      const ImportProgress(
        scanned: 2,
        admitted: 0,
        parsed: 0,
        duplicates: 0,
        rejected: 0,
        unknown: 0,
        nonFinancial: 0,
        done: true,
      ),
    );
    await progress.close();
    await run;
    expect(status(), isA<ImportIdle>());
  });

  test(
    'stop waits for the run in flight, then the import is not resumed',
    () async {
      host.permission = SmsPermissionStateMsg.granted;
      final started = controller().start();
      await controller().stop();
      await started;
      final after = await ledger();
      await controller().stop();
      expect(await ledger(), after);
    },
  );

  test('a stream that ends without done still ends the run', () async {
    ImportProgress at(int n) => ImportProgress(
      scanned: n,
      admitted: n,
      parsed: n,
      duplicates: 0,
      rejected: 0,
      unknown: 0,
      nonFinancial: 0,
      done: false,
    );
    container.read(importControllerProvider);
    await controller().follow(Stream.fromIterable([at(1), at(2)]));
    expect((status() as ImportDone).progress.scanned, 2);
    container = open();
    await controller().follow(const Stream.empty());
    expect((status() as ImportDone).progress.scanned, 0);
  });

  test('every run pushes the gate again', () async {
    await controller().start();
    await controller().start();
    expect(host.policies, hasLength(2));
  });

  test(
    'the prompt result: granted keeps status, anything else blocks',
    () async {
      expect(
        await controller().requestPermission(),
        SmsPermissionStateMsg.granted,
      );
      expect(status(), isA<ImportIdle>());
      host.requestResult = SmsPermissionStateMsg.permanentlyDenied;
      expect(
        await controller().requestPermission(),
        SmsPermissionStateMsg.permanentlyDenied,
      );
      expect(status(), isA<ImportPermissionMissing>());
      expect(host.requests, 2);
    },
  );

  test('permission and settings go to the host', () async {
    expect(await controller().permission(), SmsPermissionStateMsg.granted);
    await controller().openSettings();
    expect(host.settingsOpened, 1);
  });

  test('the key store must be provided by the app', () {
    final bare = ProviderContainer();
    addTearDown(bare.dispose);
    expect(() => bare.read(keyStoreProvider), throwsA(anything));
  });

  test(
    'disposal mid-run stops it: no more pages, no engine left busy',
    () async {
      final release = Completer<void>();
      host.hold = release.future;
      final run = controller().start();
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      container.dispose();
      release.complete();
      await run;
      // Only the page in flight was read; the loop did not ask for another.
      expect(host.pageCalls, 1);
      // The engine's single-flight guard is free again (it throws if not).
      host.hold = null;
      await engine
          .catchUp(AndroidBridge(host, engine.gatePolicy))
          .drain<void>();
    },
  );
}

class _BrokenPermission extends FakeHostApi {
  @override
  Future<SmsPermissionStateMsg> smsPermissionState() =>
      throw PlatformException(code: 'channel-error');
}

class _Name extends Notifier<String> {
  @override
  String build() => '';

  void rename(String value) => state = value;
}
