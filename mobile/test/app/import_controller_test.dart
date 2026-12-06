import 'dart:async';

import 'package:fincy/app/import_controller.dart';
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

  ProviderContainer open({TargetPlatform platform = TargetPlatform.android}) {
    final c = ProviderContainer(
      overrides: [
        engineProvider.overrideWithValue(engine),
        hostApiProvider.overrideWithValue(host),
        platformProvider.overrideWithValue(platform),
        keyStoreProvider.overrideWithValue(keys),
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

  test('a second start catches up on new messages only', () async {
    await controller().start();
    host.inbox.addAll([
      inboxRow(60, 'hdfc_card_spent', DateTime.utc(2026, 12, 10)),
      inboxRow(70, 'kotak_no_template', DateTime.utc(2026, 12, 11)),
    ]);
    host.calls.clear();
    await controller().start();
    final done = status() as ImportDone;
    // The five stored messages sit inside the overlap window and are read
    // again, then skipped as duplicates.
    expect(done.progress.scanned, 7);
    expect(done.progress.duplicates, 5);
    expect(done.progress.parsed, 1);
    expect(host.calls.where((c) => c != 'policy'), everyElement('page-after'));
    expect(await ledger(), hasLength(6));
  });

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

  test('a granted check ends the first-run flow, once', () async {
    host.permission = SmsPermissionStateMsg.denied;
    await controller().start();
    expect(await readOnboarded(keys), isFalse);
    host.permission = SmsPermissionStateMsg.granted;
    await controller().start();
    expect(await readOnboarded(keys), isTrue);
    keys.values.clear();
    await controller().start();
    expect(keys.values, isEmpty);
  });

  test('a failing flag write does not stop the import', () async {
    keys = _BrokenWrites();
    container = open();
    await controller().start();
    expect(status(), isA<ImportDone>());
  });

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

class _BrokenWrites extends MemoryKeyStore {
  @override
  Future<void> write(String name, List<int> value) =>
      throw PlatformException(code: 'keystore-error');
}
