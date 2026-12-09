import 'package:fincy/platform/android_bridge.dart';
import 'package:fincy/platform/contract.g.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_host_api.dart';
import '../support/shell_harness.dart';

void main() {
  late FincyEngine engine;
  late FakeHostApi host;
  late AndroidBridge bridge;

  setUp(() async {
    engine = await openMemoryEngine();
    host = FakeHostApi(inbox: sampleInbox());
    bridge = AndroidBridge(host, engine.gatePolicy);
  });
  tearDown(() => engine.close());

  test('a page becomes IncomingSms with UTC time and the inbox id', () async {
    final page = await bridge.pageBefore(null, 3);
    expect(page.scanned, 3);
    expect([page.lowestId, page.highestId], [30, 50]);
    final first = page.admitted.first;
    expect(first.inboxId, 50);
    expect(first.receivedAt, DateTime.utc(2026, 12, 9));
    expect(first.receivedAt.isUtc, isTrue);
    expect(first.sender, host.inbox.last.sender);
    expect(first.body.length, host.inbox.last.body.length);
  });

  test(
    'findSmsBody passes sender, time, window and amount to the host',
    () async {
      host.foundBody = SmsBodyMsg(
        body: 'Rs.250 debited',
        sender: 'VM-SBIINB',
        found: true,
      );
      final msg = await bridge.findSmsBody(
        address: 'SBIINB',
        receivedAt: DateTime.utc(2026, 12, 9),
        amountText: '250.00',
      );
      expect(
        [msg.found, msg.body, msg.sender],
        [true, 'Rs.250 debited', 'VM-SBIINB'],
      );
      expect(host.findArgs, [
        'SBIINB',
        DateTime.utc(2026, 12, 9).millisecondsSinceEpoch,
        120000,
        '250.00',
      ]);
    },
  );

  test('findSmsBody honours a custom window and answers not found', () async {
    final msg = await bridge.findSmsBody(
      receivedAt: DateTime.utc(2026, 12, 9),
      window: const Duration(seconds: 30),
    );
    expect(msg.found, isFalse);
    expect(host.findArgs, [
      null,
      DateTime.utc(2026, 12, 9).millisecondsSinceEpoch,
      30000,
      null,
    ]);
  });

  test('pageAfter reads newer rows, oldest first', () async {
    final page = await bridge.pageAfter(30, 10);
    expect(page.admitted.map((m) => m.inboxId), [40, 50]);
  });

  test('top is the newest row, null for an empty inbox', () async {
    final top = await bridge.top();
    expect(
      [top!.id, top.receivedAtMillis],
      [50, DateTime.utc(2026, 12, 9).millisecondsSinceEpoch],
    );
    host.inbox.clear();
    expect(await bridge.top(), isNull);
  });

  test('top maps permission-denied and other failures like a page', () async {
    host.permission = SmsPermissionStateMsg.denied;
    await expectLater(bridge.top(), throwsA(isA<SmsPermissionRevoked>()));
  });

  test('an empty page has no ids', () async {
    final page = await bridge.pageAfter(50, 10);
    expect([page.scanned, page.lowestId, page.highestId], [0, null, null]);
  });

  test('the gate policy goes down once, before the first page', () async {
    await bridge.pageBefore(null, 2);
    await bridge.pageAfter(10, 2);
    expect(host.calls, ['policy', 'page-before', 'page-after']);
    final wire = engine.gatePolicy.toWire();
    expect(host.policies.single.senderPattern, wire.senderPattern);
    expect(host.policies.single.currencyPattern, wire.currencyPattern);
    expect(host.policies.single.credentialPatterns, wire.credentialPatterns);
  });

  test('a new run pushes the gate again, a long-lived bridge too', () async {
    await bridge.pageBefore(null, 2);
    bridge.newRun();
    await bridge.pageAfter(10, 2);
    expect(host.calls, ['policy', 'page-before', 'policy', 'page-after']);
  });

  test('permission calls reach the host', () async {
    host.permission = SmsPermissionStateMsg.permanentlyDenied;
    expect(
      await bridge.permissionState(),
      SmsPermissionStateMsg.permanentlyDenied,
    );
    host.requestResult = SmsPermissionStateMsg.denied;
    expect(await bridge.requestPermission(), SmsPermissionStateMsg.denied);
    await bridge.openSettings();
    expect([host.requests, host.settingsOpened], [1, 1]);
  });

  group('errors', () {
    test('the permission-denied code means revoked, on both queries', () async {
      host.permission = SmsPermissionStateMsg.denied;
      await expectLater(
        bridge.pageBefore(null, 2),
        throwsA(isA<SmsPermissionRevoked>()),
      );
      await expectLater(
        bridge.pageAfter(0, 2),
        throwsA(isA<SmsPermissionRevoked>()),
      );
    });

    test('any other platform error is a recoverable read failure', () async {
      host
        ..failFromPage = 1
        ..pageError = PlatformException(code: 'query-failed', message: 'x');
      await expectLater(
        bridge.pageBefore(null, 2),
        throwsA(
          isA<SmsReadFailure>().having((e) => e.code, 'code', 'query-failed'),
        ),
      );
      await expectLater(bridge.pageAfter(0, 2), throwsA(isA<SmsReadFailure>()));
    });

    test('a gate that is refused is a read failure and is retried', () async {
      final refusing = _RefusingGate(host);
      final b = AndroidBridge(refusing, engine.gatePolicy);
      await expectLater(
        b.pageBefore(null, 2),
        throwsA(
          isA<SmsReadFailure>().having(
            (e) => e.code,
            'code',
            'bad-gate-policy',
          ),
        ),
      );
      refusing.refuse = false;
      expect((await b.pageBefore(null, 2)).scanned, 2);
    });

    test('gate-not-applied is recoverable and pushes the gate again', () async {
      host
        ..failFromPage = 1
        ..pageError = PlatformException(code: gateNotAppliedCode);
      await expectLater(
        bridge.pageBefore(null, 2),
        throwsA(
          isA<SmsReadFailure>().having(
            (e) => e.code,
            'code',
            'gate-not-applied',
          ),
        ),
      );
      host.failFromPage = null;
      final applied = host.policies.length;
      expect((await bridge.pageBefore(null, 2)).scanned, 2);
      expect(host.policies.length, applied + 1);
    });

    test('error text names the code only', () {
      expect(const SmsReadFailure('c').toString(), 'SmsReadFailure(c)');
      expect(const SmsPermissionRevoked().toString(), 'SmsPermissionRevoked');
    });
  });
}

class _RefusingGate extends FakeHostApi {
  _RefusingGate(FakeHostApi from) : super(inbox: from.inbox);

  bool refuse = true;

  @override
  Future<void> applyGatePolicy(GatePolicyWireMsg policy) async {
    if (refuse) throw PlatformException(code: 'bad-gate-policy');
    await super.applyGatePolicy(policy);
  }
}
