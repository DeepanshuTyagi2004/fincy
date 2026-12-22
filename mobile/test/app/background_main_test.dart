import 'dart:io';

import 'package:fincy/app/api/session_store.dart';
import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/background_main.dart';
import 'package:fincy/app/bootstrap.dart';
import 'package:fincy/app/clock.dart';
import 'package:fincy/app/gmail/gmail_sync.dart';
import 'package:fincy/app/import_controller.dart';
import 'package:fincy/app/live_inbox.dart';
import 'package:fincy/app/engine_container.dart';
import 'package:fincy/app/ledger_writes.dart';
import 'package:fincy/app/local_data.dart';
import 'package:fincy/app/notification_ingest.dart';
import 'package:fincy/app/onboarding_flag.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/alerts/payment_alerts.dart';
import 'package:fincy/features/splits/pending_people.dart';
import 'package:fincy_engine/fincy_engine.dart' show FincyEngine;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_api.dart';
import '../support/fake_host_api.dart';
import '../support/memory_key_store.dart';
import '../support/shell_harness.dart';

/// Appends to the shared [log] so the order of the steps is visible.
class _Import extends ImportController {
  _Import(this.log);

  final List<String> log;

  @override
  Future<void> start() async => log.add('sms');
}

class _Access extends NotificationAccess {
  _Access(this.log);

  final List<String> log;

  @override
  Future<void> sync() async => log.add('notifications');
}

class _Gmail extends GmailSync {
  _Gmail(super.ref, this.log);

  final List<String> log;

  @override
  Future<void> poll() async => log.add('gmail');

  @override
  Future<void> pollBackground() async => log.add('gmail');

  @override
  Future<void> rescan() async => log.add('gmail');
}

class _Alerts extends PaymentAlerts {
  _Alerts(super.ref, this.log);

  final List<String> log;

  @override
  Future<void> sync() async => log.add('alerts');
}

class _Rig {
  _Rig(AuthState auth) {
    container = ProviderContainer(
      overrides: [
        initialAuthStateProvider.overrideWithValue(auth),
        engineProvider.overrideWithValue(engine),
        hostApiProvider.overrideWithValue(host),
        importControllerProvider.overrideWith(() => _Import(log)),
        notificationAccessProvider.overrideWith(() => _Access(log)),
        gmailSyncProvider.overrideWith((ref) => _Gmail(ref, log)),
        paymentAlertsProvider.overrideWith((ref) => _Alerts(ref, log)),
        keyStoreProvider.overrideWithValue(MemoryKeyStore()),
        clockSourceProvider.overrideWithValue(DateTime.now),
      ],
    );
  }

  static late FincyEngine engine;
  final host = FakeHostApi();
  final log = <String>[];
  late final ProviderContainer container;

  /// The host calls, then what the read did, in one list.
  List<String> get all => [...host.alertCalls, ...log];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('entry', _entryTests);
  setUp(() async {
    _Rig.engine = await openMemoryEngine();
    addTearDown(_Rig.engine.close);
  });

  test(
    'background read does nothing when not Ready, but reports done',
    () async {
      final rig = _Rig(const SignedOut());
      addTearDown(rig.container.dispose);
      await runBackgroundRead(rig.container);
      expect(rig.host.alertCalls, ['bgDone']);
      expect(rig.log, isEmpty);
    },
  );

  test('background read runs the local and Gmail catch-up, then the alerts '
      'sync, under the lease', () async {
    final rig = _Rig(const Ready());
    addTearDown(rig.container.dispose);
    await runBackgroundRead(rig.container);
    expect(rig.host.alertCalls, [
      'acquire:15000',
      'release',
      'ledgerChanged',
      'bgDone',
    ]);
    expect(rig.log, containsAll(['sms', 'notifications', 'gmail']));
    expect(rig.log.indexOf('gmail'), greaterThan(rig.log.indexOf('sms')));
    expect(rig.log.last, 'alerts');
  });

  test(
    'a lease that is not acquired skips the read but reports done',
    () async {
      final rig = _Rig(const Ready());
      addTearDown(rig.container.dispose);
      rig.host.leaseGranted = false;
      await runBackgroundRead(rig.container);
      expect(rig.host.alertCalls, ['acquire:15000', 'bgDone']);
      expect(rig.log, isEmpty);
    },
  );

  test('a failing read still releases the lease and reports done', () async {
    final rig = _Rig(const Ready());
    addTearDown(rig.container.dispose);
    final failing = ProviderContainer(
      overrides: [
        initialAuthStateProvider.overrideWithValue(const Ready()),
        engineProvider.overrideWithValue(_Rig.engine),
        hostApiProvider.overrideWithValue(rig.host),
        importControllerProvider.overrideWith(_Boom.new),
        notificationAccessProvider.overrideWith(() => _Access(rig.log)),
        keyStoreProvider.overrideWithValue(MemoryKeyStore()),
        clockSourceProvider.overrideWithValue(DateTime.now),
      ],
    );
    addTearDown(failing.dispose);
    await runBackgroundRead(failing);
    expect(rig.host.alertCalls, [
      'acquire:15000',
      'release',
      'ledgerChanged',
      'bgDone',
    ]);
  });

  test('readInBackground runs a background read and reports done', () async {
    final rig = _Rig(const Ready());
    addTearDown(rig.container.dispose);
    rig.container.read(liveInboxProvider).readInBackground();
    await pumpEventQueue();
    expect(rig.host.alertCalls, [
      'acquire:15000',
      'release',
      'ledgerChanged',
      'bgDone',
    ]);
    expect(rig.log.last, 'alerts');
  });

  test('ledgerChanged tells the engine another engine wrote', () async {
    final rig = _Rig(const Ready());
    addTearDown(rig.container.dispose);
    var emissions = 0;
    final sub = _Rig.engine
        .watchTodayPayments(now: DateTime.now)
        .listen((_) => emissions++);
    addTearDown(sub.cancel);
    await pumpEventQueue();
    final before = emissions;
    rig.container.read(liveInboxProvider).ledgerChanged();
    await pumpEventQueue();
    expect(emissions, greaterThan(before));
  });
}

void _entryTests() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('fincy_bg'));
  tearDown(() => dir.deleteSync(recursive: true));

  /// The ledger the app made on an earlier run: only the app creates one.
  Future<MemoryKeyStore> seededKeys() async {
    final keys = MemoryKeyStore();
    final start = await bootstrap(
      keys: keys,
      dataDir: dir,
      bundleJson: File('assets/parser/bundle.json').readAsStringSync(),
      merchantsJson: File('assets/parser/merchants.json').readAsStringSync(),
      shopWordsJson: File('assets/parser/shop_words.json').readAsStringSync(),
      host: FakeHostApi(),
    );
    await start.engine.close();
    return keys;
  }

  Future<ProviderContainer?> run(
    FakeHostApi host, {
    bool brokenBundle = false,
    required MemoryKeyStore keys,
  }) => runBackgroundEntry(
    keys: keys,
    host: host,
    dataDir: () async => dir,
    bundleJson: () async => brokenBundle
        ? throw StateError('no asset')
        : File('assets/parser/bundle.json').readAsStringSync(),
    merchantsJson: () async =>
        File('assets/parser/merchants.json').readAsStringSync(),
    shopWordsJson: () async =>
        File('assets/parser/shop_words.json').readAsStringSync(),
  );

  test('the entry opens the ledger, reads once (signed out: nothing) and '
      'reports done', () async {
    final host = FakeHostApi();
    final container = await run(host, keys: await seededKeys());
    expect(container, isNotNull);
    addTearDown(() async {
      await container!.read(engineProvider).close();
      container.dispose();
    });
    expect(host.alertCalls, ['bgDone']);
  });

  test('a ledger that cannot be opened still reports done', () async {
    final host = FakeHostApi();
    expect(
      await run(host, brokenBundle: true, keys: await seededKeys()),
      isNull,
    );
    expect(host.alertCalls, ['bgDone']);
  });

  test(
    'missing keys never create a ledger: done, keys and folder untouched',
    () async {
      final host = FakeHostApi();
      final keys = MemoryKeyStore();
      expect(await run(host, keys: keys), isNull);
      expect(host.alertCalls, ['bgDone']);
      expect(keys.values, isEmpty);
      expect(dir.listSync(), isEmpty);
    },
  );

  for (final (owner, reads) in [('uB', true), ('uA', false)]) {
    test(
      'uB\'s session on $owner\'s data: background reads is $reads',
      () async {
        final keys = await seededKeys();
        await markOnboarded(keys);
        await SessionStore(
          keys,
        ).write(Session(accessToken: accessTokenFor('uB'), refreshToken: 'r'));
        await keys.write(dataOwnerKeyName, owner.codeUnits);
        final host = FakeHostApi()..leaseGranted = false;
        final container = await run(host, keys: keys);
        addTearDown(() async {
          await container!.read(engineProvider).close();
          container.dispose();
        });
        // A read that is allowed asks for the lease first.
        expect(host.alertCalls, [if (reads) 'acquire:15000', 'bgDone']);
      },
    );
  }

  // #69: the app was killed mid-wipe. Only the app may say the wipe is over:
  // a headless engine can start while the app is wiping.
  test(
    'a headless start leaves a wipe\'s block; an app start ends it',
    () async {
      final keys = await seededKeys();
      await blockLedgerWrites(keys);
      Future<bool> writable() async => (await ledgerWriteGuard(keys))();

      final headless = await run(FakeHostApi(), keys: keys);
      addTearDown(() async {
        await headless!.read(engineProvider).close();
        headless.dispose();
      });
      expect(await writable(), isFalse);

      final opened = await openContainer(
        keys: keys,
        dataDir: dir,
        bundleJson: await File('assets/parser/bundle.json').readAsString(),
        merchantsJson: await File(
          'assets/parser/merchants.json',
        ).readAsString(),
        shopWordsJson: await File(
          'assets/parser/shop_words.json',
        ).readAsString(),
        host: FakeHostApi(),
      );
      addTearDown(() async {
        await opened.container.read(engineProvider).close();
        opened.container.dispose();
      });
      expect(await writable(), isTrue);
    },
  );

  test("a background engine never wipes the app's pending people", () async {
    final keys = await seededKeys();
    await PendingStore(keys, 'u1').write(
      const PendingState(
        members: [PendingMember(id: 'p1', name: 'Asha', phone: '')],
      ),
    );
    final container = await run(FakeHostApi(), keys: keys);
    addTearDown(() async {
      await container!.read(engineProvider).close();
      container.dispose();
    });
    expect((await PendingStore(keys, 'u1').read()).members, hasLength(1));
  });
}

class _Boom extends ImportController {
  @override
  Future<void> start() async => throw StateError('read failed');
}
