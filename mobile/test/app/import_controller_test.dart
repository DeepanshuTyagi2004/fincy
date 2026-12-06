import 'package:fincy/app/import_controller.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/platform/contract.g.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_host_api.dart';
import '../support/shell_harness.dart';

void main() {
  late FincyEngine engine;
  late FakeHostApi host;
  late ProviderContainer container;
  late List<ImportStatus> seen;

  ProviderContainer open({TargetPlatform platform = TargetPlatform.android}) {
    final c = ProviderContainer(
      overrides: [
        engineProvider.overrideWithValue(engine),
        hostApiProvider.overrideWithValue(host),
        platformProvider.overrideWithValue(platform),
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
    expect(done.progress.scanned, 2);
    expect(done.progress.parsed, 1);
    expect(host.calls, everyElement('page-after'));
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
    expect(host.calls, everyElement('page-before'));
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

  test('a failing permission check is a failure, not a crash', () async {
    host = _BrokenPermission();
    container = open();
    await controller().start();
    expect((status() as ImportFailed).message, 'channel-error');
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
    expect(() => container.read(keyStoreProvider), throwsA(anything));
  });

  test('a run finishing after disposal does nothing', () async {
    final run = controller().start();
    container.dispose();
    await run;
  });
}

class _BrokenPermission extends FakeHostApi {
  @override
  Future<SmsPermissionStateMsg> smsPermissionState() =>
      throw PlatformException(code: 'channel-error');
}
