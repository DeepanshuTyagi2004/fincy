import 'dart:io';

import 'package:drift/native.dart';
import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/catch_up.dart';
import 'package:fincy/app/clock.dart';
import 'package:fincy/app/import_controller.dart';
import 'package:fincy/app/local_data.dart';
import 'package:fincy/app/notification_ingest.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/onboarding/notification_permission.dart';
import 'package:fincy/platform/contract.g.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_host_api.dart';
import '../support/flow_harness.dart';
import '../support/memory_key_store.dart';
import '../support/shell_harness.dart';

/// A background read in one engine while another engine wipes this phone on
/// sign-out (#69): the wipe cannot wait out a long read, so the read checks
/// before it writes.
class _Host extends FakeHostApi {
  _Host({super.inbox});

  /// Runs once, after the first page or batch is picked.
  Future<void> Function()? onPage;

  Future<void> _once() async {
    final run = onPage;
    onPage = null;
    await run?.call();
  }

  @override
  Future<InboxPageMsg> inboxPageBefore(int? beforeId, int limit) async {
    final page = await super.inboxPageBefore(beforeId, limit);
    await _once();
    return page;
  }

  @override
  Future<List<NotificationMsg>> peekNotifications(int limit) async {
    final batch = await super.peekNotifications(limit);
    if (batch.isNotEmpty) await _once();
    return batch;
  }
}

final _wipeProvider = Provider(
  (ref) =>
      () => wipeLocalData(ref),
);

void main() {
  final now = DateTime.utc(2026, 12, 10, 6);
  late FincyEngine engine;
  late MemoryKeyStore keys;

  setUp(() async {
    engine = await openMemoryEngine();
    keys = MemoryKeyStore();
  });
  tearDown(() => engine.close());

  ProviderContainer open(FakeHostApi host) {
    final c = ProviderContainer(
      overrides: [
        initialAuthStateProvider.overrideWithValue(const Ready()),
        engineProvider.overrideWithValue(engine),
        keyStoreProvider.overrideWithValue(keys),
        hostApiProvider.overrideWithValue(host),
        platformProvider.overrideWithValue(TargetPlatform.android),
        notificationPermissionProvider.overrideWithValue(FakeNotifications()),
        clockSourceProvider.overrideWithValue(() => now),
        emptyReadRetriesProvider.overrideWithValue(const [Duration.zero]),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  /// The app engine signs out: the lease is held by the read, so it wipes
  /// without it.
  Future<void> signOutElsewhere() =>
      open(FakeHostApi()..leaseGranted = false).read(_wipeProvider)();

  Future<int> rows() async => (await engine.watchLedger().first).length;

  _Host smsHost() => _Host(inbox: [inboxRow(10, 'hdfc_upi_sent', now)]);

  test('a read in flight across a wipe writes no SMS', () async {
    var wiped = false;
    final host = smsHost()
      ..onPage = () async {
        await signOutElsewhere();
        wiped = true;
      };
    await open(host).read(catchUpProvider).background();
    expect(wiped, isTrue);
    expect(await rows(), 0);
    expect((await engine.importState()).backfillDone, isFalse);
  });

  test('a read that starts after a wipe writes no SMS', () async {
    final c = open(smsHost());
    await signOutElsewhere();
    await c.read(catchUpProvider).background();
    expect(await rows(), 0);
  });

  test('a drain in flight across a wipe writes no notification', () async {
    final host = _Host()
      ..notificationAccess = true
      ..notificationQueue.add(
        NotificationMsg(
          id: 'n1',
          key: 'k1',
          packageName: 'com.phonepe.app',
          title: 'Paid',
          text: 'Paid ₹250 to Raju Kirana',
          postedAtMillis: now.millisecondsSinceEpoch,
        ),
      )
      ..onPage = signOutElsewhere;
    await open(host).read(notificationAccessProvider.notifier).sync();
    expect(await rows(), 0);
  });

  test('without a wipe the same reads write', () async {
    final host = smsHost();
    await open(host).read(catchUpProvider).background();
    expect(await rows(), 1);
  });

  test('a sign-out that could not erase leaves reads writing', () async {
    final executor = NativeDatabase.memory();
    final broken = await FincyEngine.open(
      executor: executor,
      parserBundleJson: File('assets/parser/bundle.json').readAsStringSync(),
      merchantsJson: File('assets/parser/merchants.json').readAsStringSync(),
      shopWordsJson: File('assets/parser/shop_words.json').readAsStringSync(),
      fingerprintKey: List.filled(32, 1),
    );
    addTearDown(broken.close);
    await broken.watchLedger().first;
    await executor.runCustom('DROP TABLE budgets');
    final real = engine;
    engine = broken;
    await expectLater(
      open(FakeHostApi()).read(_wipeProvider)(),
      throwsA(isA<LocalWipeFailed>()),
    );
    engine = real;
    await open(smsHost()).read(catchUpProvider).background();
    expect(await rows(), 1);
  });
}
