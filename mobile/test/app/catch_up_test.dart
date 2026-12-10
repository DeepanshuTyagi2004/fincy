import 'dart:async';

import 'package:fincy/widgets/refresh_pill.dart';
import 'package:fincy/app/app.dart';
import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/catch_up.dart';
import 'package:fincy/app/clock.dart';
import 'package:fincy/app/gmail/gmail_state.dart';
import 'package:fincy/app/gmail/gmail_sync.dart';
import 'package:fincy/app/key_store.dart';
import 'package:fincy/app/import_controller.dart';
import 'package:fincy/app/notification_ingest.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/app/theme/read_glow_tokens.dart';
import 'package:fincy/features/alerts/payment_alerts.dart';
import 'package:fincy/platform/contract.g.dart';
import 'package:fincy/widgets/fincy_refresh.dart';
import 'package:fincy/widgets/read_glow.dart';
import 'package:fincy_engine/fincy_engine.dart' show FincyEngine;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_host_api.dart';
import '../support/memory_key_store.dart';
import '../support/shell_harness.dart';
import '../support/splits_app.dart';
import '../support/splits_harness.dart';

/// Catch-up on open and resume (a 5 second double-start guard only), live
/// signals, pull to refresh that never waits for Gmail, and the progress glow
/// while any read runs (#115, #125, #134).
final _start = DateTime.utc(2026, 12, 9, 6);

Future<void> _real(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 150)),
  );
  await tester.pump(const Duration(seconds: 1));
}

void _resume(WidgetTester tester) {
  for (final s in [
    AppLifecycleState.inactive,
    AppLifecycleState.paused,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(s);
  }
}

/// Pulls the screen's list down far enough to refresh.
Future<void> _pull(WidgetTester tester, {double dy = 400}) async {
  await tester.fling(find.byType(FincyRefresh).first, Offset(0, dy), 1000);
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(FincyApp)));

class _Rig {
  _Rig(this.engine, this.host, this.keys);

  final FincyEngine engine;
  final FakeHostApi host;
  final MemoryKeyStore keys;
  DateTime now = _start;
}

Future<_Rig> _open(
  WidgetTester tester, {
  MemoryKeyStore? keys,
  FincyEngine? engine,
  AuthState auth = const Ready(),
}) async {
  final rig = _Rig(
    engine ?? await openEngine(tester),
    FakeHostApi(inbox: sampleInbox()),
    keys ?? MemoryKeyStore(),
  );
  await pumpApp(
    tester,
    rig.engine,
    host: rig.host,
    keys: rig.keys,
    smsGranted: null,
    importOnOpen: true,
    settle: false,
    clock: () => rig.now,
    overrides: [
      initialAuthStateProvider.overrideWithValue(auth),
      // The real sync is covered in the alerts tests; here it only must not
      // block the shell reads.
      paymentAlertsProvider.overrideWith((ref) => _FakeAlerts(ref, [])),
    ],
  );
  await _real(tester);
  return rig;
}

class _FakeImport extends ImportController {
  final calls = <String>[];
  Completer<void>? hold;
  Completer<void>? startHold;

  @override
  Future<void> start() async {
    calls.add('start');
    onCall?.call();
    await startHold?.future;
  }

  /// Called inside `start` and `recheckPermission`, to see what was held.
  void Function()? onCall;

  @override
  Future<void> recheckPermission() async {
    calls.add('recheck');
    onCall?.call();
  }

  @override
  Future<void> rereadAll() async {
    calls.add('reread');
    await hold?.future;
  }
}

/// A host whose lease can be held back, and that knows when it is held.
class _LeaseHost extends FakeHostApi {
  Completer<bool>? gate;
  bool held = false;

  @override
  Future<bool> acquireIngestLease(int timeoutMs) async {
    await super.acquireIngestLease(timeoutMs);
    final granted = await (gate?.future ?? Future.value(leaseGranted));
    held = granted;
    return granted;
  }

  @override
  Future<void> releaseIngestLease() async {
    held = false;
    await super.releaseIngestLease();
  }
}

class _FakeAccess extends NotificationAccess {
  int syncs = 0;

  @override
  Future<void> sync() async => syncs++;
}

class _FakeAlerts extends PaymentAlerts {
  _FakeAlerts(super.ref, this.log, {this.throwing = false});

  final List<String> log;
  final bool throwing;

  @override
  Future<void> sync() async {
    log.add('sync');
    if (throwing) throw StateError('sync failed');
  }
}

class _FakeGmail extends GmailSync {
  _FakeGmail(super.ref);

  final calls = <String>[];
  Completer<void>? hold;

  @override
  Future<void> rescan() async => calls.add('rescan');

  @override
  Future<void> poll() async {
    calls.add('poll');
    await hold?.future;
  }

  @override
  Future<void> pollBackground() async => calls.add('background');
}

class _FailingKeys implements KeyStore {
  @override
  Future<List<int>?> read(String name) async => null;

  @override
  Future<void> write(String name, List<int> value) =>
      Future.error(StateError('no storage'));
}

void main() {
  group('ingest lease and alerts sync', () {
    late _FakeImport import;
    late _LeaseHost host;
    late List<String> log;
    late FincyEngine engine;

    setUp(() async => engine = await openMemoryEngine());
    tearDown(() => engine.close());

    ProviderContainer open({
      bool throwing = false,
      KeyStore? store,
      AuthState auth = const Ready(),
    }) {
      import = _FakeImport();
      host = _LeaseHost();
      log = [];
      final c = ProviderContainer(
        overrides: [
          initialAuthStateProvider.overrideWithValue(auth),
          engineProvider.overrideWithValue(engine),
          hostApiProvider.overrideWithValue(host),
          importControllerProvider.overrideWith(() => import),
          notificationAccessProvider.overrideWith(_FakeAccess.new),
          gmailSyncProvider.overrideWith(_FakeGmail.new),
          paymentAlertsProvider.overrideWith(
            (ref) => _FakeAlerts(ref, log, throwing: throwing),
          ),
          keyStoreProvider.overrideWithValue(store ?? MemoryKeyStore()),
          clockSourceProvider.overrideWithValue(() => _start),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    test('a live read holds the lease around the read and the sync', () async {
      final c = open();
      await c.read(catchUpProvider).live(LiveSource.sms);
      expect(host.alertCalls, ['acquire:15000', 'release']);
      expect(import.calls, ['start']);
      expect(log, ['sync']);
    });

    test('two reads on one engine never wait on the native lease together; '
        'queued reads of one kind join', () async {
      final c = open();
      import.startHold = Completer<void>();
      final catchUp = c.read(catchUpProvider);
      final first = catchUp.live(LiveSource.sms);
      await Future<void>.delayed(Duration.zero);
      final second = catchUp.background();
      final third = catchUp.background();
      final fourth = catchUp.live(LiveSource.sms);
      await Future<void>.delayed(Duration.zero);
      expect(
        host.alertCalls.where((e) => e.startsWith('acquire')),
        hasLength(1),
        reason: 'the others wait in Dart, not at the native lease',
      );
      import.startHold!.complete();
      await Future.wait([first, second, third, fourth]);
      // first, one joined background read, one joined live read.
      expect(
        host.alertCalls.where((e) => e.startsWith('acquire')),
        hasLength(3),
      );
      expect(host.alertCalls.where((e) => e == 'release'), hasLength(3));
      expect(host.alertCalls.first, 'acquire:15000');
    });

    test(
      'a background read does not join a queued pull and skips Gmail',
      () async {
        final c = open();
        import.startHold = Completer<void>();
        final catchUp = c.read(catchUpProvider);
        final first = catchUp.live(LiveSource.sms);
        await Future<void>.delayed(Duration.zero);
        final pulled = catchUp.pull();
        final background = catchUp.background();
        import.startHold!.complete();
        await Future.wait([first, pulled, background]);
        final gmail = c.read(gmailSyncProvider) as _FakeGmail;
        expect(gmail.calls, contains('background'));
      },
    );

    test(
      'background() reads for a Locked app, not for a signed-out one',
      () async {
        final locked = open(auth: const Locked());
        await locked.read(catchUpProvider).background();
        expect(import.calls, isNotEmpty);
        final out = open(auth: const SignedOut());
        await out.read(catchUpProvider).background();
        expect(import.calls, isEmpty);
      },
    );

    test('a lease that is not granted skips the read and the sync', () async {
      final c = open();
      host.leaseGranted = false;
      await c.read(catchUpProvider).live(LiveSource.sms);
      expect(host.alertCalls, ['acquire:15000']);
      expect(import.calls, isEmpty);
      expect(log, isEmpty);
    });

    test('the lease is released when the read throws', () async {
      final c = open();
      import.startHold = Completer<void>();
      final read = c.read(catchUpProvider).live(LiveSource.sms);
      final failed = expectLater(read, throwsStateError);
      await Future<void>.delayed(Duration.zero);
      import.startHold!.completeError(StateError('x'));
      await failed;
      expect(host.alertCalls, ['acquire:15000', 'release']);
    });

    test('a failing alerts sync does not fail the read', () async {
      final c = open(throwing: true);
      await c.read(catchUpProvider).live(LiveSource.sms);
      expect(host.alertCalls, ['acquire:15000', 'release']);
    });

    test('a second auto() while the first waits for the lease starts '
        'no import outside the lease', () async {
      final c = open();
      final heldAt = <bool>[];
      import.onCall = () => heldAt.add(host.held);
      host.gate = Completer<bool>();
      final catchUp = c.read(catchUpProvider);
      await catchUp.auto();
      await catchUp.auto();
      await Future<void>.delayed(Duration.zero);
      expect(import.calls, isEmpty, reason: 'nothing before the lease');
      host.gate!.complete(true);
      await Future<void>.delayed(Duration.zero);
      expect(import.calls, ['start']);
      expect(heldAt, [true]);
    });

    test(
      'a re-check inside the double-start window runs under the lease',
      () async {
        final c = open();
        final heldAt = <bool>[];
        import.onCall = () => heldAt.add(host.held);
        final catchUp = c.read(catchUpProvider);
        await catchUp.auto();
        await Future<void>.delayed(Duration.zero);
        await catchUp.auto();
        expect(import.calls, ['start', 'recheck']);
        expect(heldAt, [true, true]);
        expect(host.alertCalls.where((e) => e == 'release'), hasLength(2));
      },
    );

    test('a hard refresh without the lease reads nothing, saves no time and '
        'does not say started', () async {
      final keys = MemoryKeyStore();
      final c = open(store: keys);
      host.leaseGranted = false;
      final seen = <HardRefreshResult>[];
      final result = await c
          .read(catchUpProvider)
          .hardRefresh(onDecided: seen.add);
      await Future<void>.delayed(Duration.zero);
      expect(result, HardRefreshResult.tooSoon);
      expect(seen, [HardRefreshResult.tooSoon]);
      expect(import.calls, isEmpty);
      expect(keys.values, isNot(contains('catch_up_last_full')));
    });

    test('pull and auto each sync the alerts once', () async {
      final c = open();
      final catchUp = c.read(catchUpProvider);
      await catchUp.pull();
      expect(log, ['sync']);
      catchUp.now();
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(log, ['sync', 'sync']);
      expect(host.alertCalls.where((e) => e == 'release'), hasLength(2));
    });
  });

  group('hardRefresh', () {
    late _FakeImport import;
    late _FakeAccess access;
    late _FakeGmail gmail;
    late MemoryKeyStore keys;
    late DateTime now;
    late StreamController<bool> settled;
    late FincyEngine engine;

    setUp(() async => engine = await openMemoryEngine());
    tearDown(() => engine.close());

    ProviderContainer open({AuthState auth = const Ready(), KeyStore? store}) {
      import = _FakeImport();
      access = _FakeAccess();
      keys = MemoryKeyStore();
      now = _start;
      settled = StreamController<bool>();
      addTearDown(() => unawaited(settled.close()));
      final c = ProviderContainer(
        overrides: [
          hostApiProvider.overrideWithValue(FakeHostApi()),
          initialAuthStateProvider.overrideWithValue(auth),
          engineProvider.overrideWithValue(engine),
          importControllerProvider.overrideWith(() => import),
          notificationAccessProvider.overrideWith(() => access),
          gmailSyncProvider.overrideWith(_FakeGmail.new),
          keyStoreProvider.overrideWithValue(store ?? keys),
          clockSourceProvider.overrideWithValue(() => now),
          settledProvider.overrideWith((ref) => settled.stream),
        ],
      );
      addTearDown(c.dispose);
      gmail = c.read(gmailSyncProvider) as _FakeGmail;
      return c;
    }

    Future<void> flush() => Future<void>.delayed(Duration.zero);

    test('not allowed while signed out', () async {
      final c = open(auth: const SignedOut());
      expect(
        await c.read(catchUpProvider).hardRefresh(),
        HardRefreshResult.notAllowed,
      );
      expect(import.calls, isEmpty);
      expect(access.syncs, 0);
    });

    test('started runs every read and ends once settled', () async {
      final c = open();
      settled.add(true);
      final result = await c.read(catchUpProvider).hardRefresh();
      expect(result, HardRefreshResult.started);
      expect(import.calls, ['reread']);
      expect(access.syncs, 1);
      expect(gmail.calls, ['rescan']);
      expect(keys.values, contains('catch_up_last_full'));
    });

    test('no Gmail catch-up time is kept any more (#141)', () async {
      final c = open();
      settled.add(true);
      await c.read(catchUpProvider).hardRefresh();
      expect(keys.values.keys, isNot(contains('catch_up_last_gmail')));
    });

    test('Gmail is read only for a Ready user', () async {
      final c = open(auth: const Onboarding(OnboardingStep.name));
      settled.add(true);
      await c.read(catchUpProvider).hardRefresh();
      expect(import.calls, ['reread']);
      expect(gmail.calls, isEmpty);
    });

    test('waits for the reads and for settled', () async {
      final c = open();
      import.hold = Completer<void>();
      var ended = false;
      unawaited(
        c.read(catchUpProvider).hardRefresh().then((_) => ended = true),
      );
      await flush();
      expect(ended, isFalse);
      import.hold!.complete();
      await flush();
      expect(ended, isFalse, reason: 'not settled yet');
      settled.add(true);
      await flush();
      expect(ended, isTrue);
    });

    test(
      'a read that never settles ends at the cap',
      () async {
        final c = open();
        final done = c.read(catchUpProvider).hardRefresh();
        expect(await done, HardRefreshResult.started);
      },
      timeout: const Timeout(Duration(seconds: 30)),
    );

    test('inside 10 minutes it pulls; after, it starts again', () async {
      final c = open();
      settled.add(true);
      final catchUp = c.read(catchUpProvider);
      await catchUp.hardRefresh();
      import.calls.clear();

      now = _start.add(hardRefreshEvery - const Duration(seconds: 1));
      expect(await catchUp.hardRefresh(), HardRefreshResult.tooSoon);
      expect(import.calls, ['start'], reason: 'a pull, not a full read');
      expect(gmail.calls, ['rescan', 'poll']);

      now = _start.add(hardRefreshEvery);
      expect(await catchUp.hardRefresh(), HardRefreshResult.started);
      expect(import.calls, ['start', 'reread']);
    });

    test(
      'onDecided answers before the reads settle, also when joined',
      () async {
        final c = open();
        import.hold = Completer<void>();
        final catchUp = c.read(catchUpProvider);
        final first = <HardRefreshResult>[];
        final second = <HardRefreshResult>[];
        final done = catchUp.hardRefresh(onDecided: first.add);
        unawaited(catchUp.hardRefresh(onDecided: second.add));
        await flush();
        expect(first, [HardRefreshResult.started]);
        expect(second, [HardRefreshResult.started]);
        import.hold!.complete();
        settled.add(true);
        await done;
      },
    );

    test('onDecided answers tooSoon and notAllowed at once', () async {
      final c = open();
      settled.add(true);
      final catchUp = c.read(catchUpProvider);
      await catchUp.hardRefresh();
      final seen = <HardRefreshResult>[];
      await catchUp.hardRefresh(onDecided: seen.add);
      expect(seen, [HardRefreshResult.tooSoon]);

      final out = open(auth: const SignedOut());
      final none = <HardRefreshResult>[];
      await out.read(catchUpProvider).hardRefresh(onDecided: none.add);
      expect(none, [HardRefreshResult.notAllowed]);
    });

    test('a clock that went back counts as long ago', () async {
      final c = open();
      settled.add(true);
      final catchUp = c.read(catchUpProvider);
      await catchUp.hardRefresh();
      now = _start.subtract(const Duration(minutes: 5));
      expect(await catchUp.hardRefresh(), HardRefreshResult.started);
    });

    test('a time that cannot be stored does not stop the reads', () async {
      final c = open(store: _FailingKeys());
      settled.add(true);
      expect(
        await c.read(catchUpProvider).hardRefresh(),
        HardRefreshResult.started,
      );
      expect(import.calls, ['reread']);
    });

    test('one at a time: a second call joins the first', () async {
      final c = open();
      settled.add(true);
      final catchUp = c.read(catchUpProvider);
      final a = catchUp.hardRefresh();
      final b = catchUp.hardRefresh();
      expect(identical(a, b), isTrue);
      await a;
      expect(import.calls, ['reread']);
    });
  });

  group('auto', () {
    late _FakeImport import;
    late _FakeAccess access;
    late _FakeGmail gmail;
    late MemoryKeyStore keys;
    late DateTime now;

    ProviderContainer open({AuthState auth = const Ready()}) {
      import = _FakeImport();
      access = _FakeAccess();
      keys = MemoryKeyStore();
      now = _start;
      final c = ProviderContainer(
        overrides: [
          hostApiProvider.overrideWithValue(FakeHostApi()),
          initialAuthStateProvider.overrideWithValue(auth),
          importControllerProvider.overrideWith(() => import),
          notificationAccessProvider.overrideWith(() => access),
          gmailSyncProvider.overrideWith(_FakeGmail.new),
          keyStoreProvider.overrideWithValue(keys),
          clockSourceProvider.overrideWithValue(() => now),
        ],
      );
      addTearDown(c.dispose);
      gmail = c.read(gmailSyncProvider) as _FakeGmail;
      return c;
    }

    Future<void> flush() => Future<void>.delayed(Duration.zero);

    test('now() then auto() at cold start starts the reads once', () async {
      final catchUp = open().read(catchUpProvider)..now();
      await catchUp.auto();
      await flush();
      // The start waits for the lease; the second call finds it in flight and
      // starts nothing, not even a permission re-check beside it.
      expect(import.calls, ['start']);
    });

    test('auto() reads again after 5 s, with no 30 s gap', () async {
      final catchUp = open().read(catchUpProvider);
      await catchUp.auto();
      await flush();
      now = _start.add(const Duration(seconds: 4));
      await catchUp.auto();
      expect(import.calls, ['start', 'recheck']);
      now = _start.add(catchUpDoubleStart);
      await catchUp.auto();
      await flush();
      expect(import.calls, ['start', 'recheck', 'start']);
      expect(access.syncs, 2);
    });

    test('a clock that went back does not count as a recent start', () async {
      final catchUp = open().read(catchUpProvider);
      await catchUp.auto();
      now = _start.subtract(const Duration(seconds: 1));
      await catchUp.auto();
      await flush();
      expect(import.calls, ['start', 'start']);
    });

    test('now() ignores the guard', () async {
      final catchUp = open().read(catchUpProvider)..now();
      catchUp.now();
      await flush();
      expect(import.calls, ['start', 'start']);
    });

    test('not allowed while signed out: nothing starts', () async {
      final catchUp = open(auth: const SignedOut()).read(catchUpProvider)
        ..now();
      await catchUp.auto();
      expect(import.calls, isEmpty);
    });

    test('auto() and now() poll Gmail; no time is stored', () async {
      final catchUp = open().read(catchUpProvider);
      await catchUp.auto();
      await flush();
      expect(gmail.calls, ['poll']);
      now = _start.add(const Duration(seconds: 10));
      await catchUp.auto();
      await flush();
      catchUp.now();
      await flush();
      expect(gmail.calls, ['poll', 'poll', 'poll']);
      expect(keys.values.keys, isNot(contains('catch_up_last_gmail')));
    });

    test('Gmail never starts for an Onboarding user', () async {
      open(
        auth: const Onboarding(OnboardingStep.name),
      ).read(catchUpProvider).now();
      await flush();
      expect(import.calls, ['start']);
      expect(gmail.calls, isEmpty);
    });

    test('a time that cannot be stored does not stop Gmail', () async {
      final c = ProviderContainer(
        overrides: [
          hostApiProvider.overrideWithValue(FakeHostApi()),
          initialAuthStateProvider.overrideWithValue(const Ready()),
          importControllerProvider.overrideWith(_FakeImport.new),
          notificationAccessProvider.overrideWith(_FakeAccess.new),
          gmailSyncProvider.overrideWith(_FakeGmail.new),
          keyStoreProvider.overrideWithValue(_FailingKeys()),
          clockSourceProvider.overrideWithValue(() => _start),
        ],
      );
      addTearDown(c.dispose);
      c.read(catchUpProvider).now();
      await flush();
      expect((c.read(gmailSyncProvider) as _FakeGmail).calls, ['poll']);
    });
  });

  group('live', () {
    late _FakeImport import;
    late _FakeAccess access;
    late _FakeGmail gmail;

    ProviderContainer open(AuthState auth) {
      import = _FakeImport();
      access = _FakeAccess();
      final c = ProviderContainer(
        overrides: [
          hostApiProvider.overrideWithValue(FakeHostApi()),
          initialAuthStateProvider.overrideWithValue(auth),
          importControllerProvider.overrideWith(() => import),
          notificationAccessProvider.overrideWith(() => access),
          gmailSyncProvider.overrideWith(_FakeGmail.new),
          keyStoreProvider.overrideWithValue(MemoryKeyStore()),
          clockSourceProvider.overrideWithValue(() => _start),
        ],
      );
      addTearDown(c.dispose);
      gmail = c.read(gmailSyncProvider) as _FakeGmail;
      return c;
    }

    test('sms reads SMS only: no notification sync, no Gmail', () async {
      final c = open(const Ready());
      await c.read(catchUpProvider).live(LiveSource.sms);
      expect(import.calls, ['start']);
      expect(access.syncs, 0);
      expect(gmail.calls, isEmpty);
    });

    test('notifications read the queue only', () async {
      final c = open(const Ready());
      await c.read(catchUpProvider).live(LiveSource.notifications);
      expect(import.calls, isEmpty);
      expect(access.syncs, 1);
      expect(gmail.calls, isEmpty);
    });

    for (final auth in [
      const SignedOut(),
      const Locked(),
      const Onboarding(OnboardingStep.name),
    ]) {
      test('does nothing while ${auth.runtimeType}', () async {
        final c = open(auth);
        await c.read(catchUpProvider).live(LiveSource.sms);
        await c.read(catchUpProvider).live(LiveSource.notifications);
        expect(import.calls, isEmpty);
        expect(access.syncs, 0);
      });
    }

    test('a signal during a read reads once more, never dropped', () async {
      final c = open(const Ready());
      import.startHold = Completer<void>();
      final catchUp = c.read(catchUpProvider);
      final first = catchUp.live(LiveSource.sms);
      await Future<void>.delayed(Duration.zero);
      final second = catchUp.live(LiveSource.sms);
      final third = catchUp.live(LiveSource.sms);
      expect(import.calls, ['start']);
      import.startHold!.complete();
      await Future.wait([first, second, third]);
      expect(import.calls, ['start', 'start']);
    });
  });

  group('live with permission revoked', () {
    shellTest('ends in permission-missing once, no loop', (tester) async {
      final rig = await _open(tester);
      rig.host.permission = SmsPermissionStateMsg.denied;
      final catchUp = _container(tester).read(catchUpProvider);
      await tester.runAsync(() => catchUp.live(LiveSource.sms));
      expect(
        _container(tester).read(importControllerProvider),
        isA<ImportPermissionMissing>(),
      );
      final reads = rig.host.pageCalls;
      await tester.runAsync(() => catchUp.live(LiveSource.sms));
      expect(rig.host.pageCalls, reads);
      expect(
        _container(tester).read(importControllerProvider),
        isA<ImportPermissionMissing>(),
      );
    });
  });

  group('debounce', () {
    shellTest('a resume at 10 s reads again, with no 30 s gap', (tester) async {
      final rig = await _open(tester);
      final opened = rig.host.pageCalls;
      expect(opened, greaterThan(0), reason: 'the first open reads');

      rig.now = _start.add(const Duration(seconds: 3));
      _resume(tester);
      await _real(tester);
      expect(rig.host.pageCalls, opened, reason: 'inside the 5 s guard');

      rig.now = _start.add(const Duration(seconds: 10));
      _resume(tester);
      await _real(tester);
      expect(rig.host.pageCalls, greaterThan(opened));
    });

    shellTest('a resume inside the guard still re-checks the permission', (
      tester,
    ) async {
      final rig = await _open(tester);
      rig.host.permission = SmsPermissionStateMsg.denied;
      rig.now = _start.add(const Duration(seconds: 1));
      _resume(tester);
      await _real(tester);
      expect(
        _container(tester).read(importControllerProvider),
        isA<ImportPermissionMissing>(),
      );

      // Granted in Android's settings: the import starts at once.
      final before = rig.host.pageCalls;
      rig.host.permission = SmsPermissionStateMsg.granted;
      rig.now = _start.add(const Duration(seconds: 2));
      _resume(tester);
      await _real(tester);
      expect(rig.host.pageCalls, greaterThan(before));
    });

    shellTest('a cold start reads, however soon after the last', (
      tester,
    ) async {
      final rig = await _open(tester);
      expect(rig.host.pageCalls, greaterThan(0));
    });

    shellTest('becoming ready reads at once; an unlock reads too', (
      tester,
    ) async {
      final rig = await _open(tester, auth: const SignedOut());
      expect(rig.host.pageCalls, 0);
      final auth = _container(tester).read(authStateProvider.notifier);

      auth.ready();
      await _real(tester);
      final signedIn = rig.host.pageCalls;
      expect(signedIn, greaterThan(0));

      rig.now = _start.add(const Duration(seconds: 30));
      auth
        ..lock()
        ..ready();
      await _real(tester);
      expect(rig.host.pageCalls, greaterThan(signedIn));
    });
  });

  group('pull to refresh', () {
    shellTest('starts a read at once and ends when it has finished', (
      tester,
    ) async {
      final rig = await _open(tester);
      final before = rig.host.pageCalls;
      rig.now = _start.add(const Duration(seconds: 1));

      await _pull(tester);
      await _real(tester);
      expect(rig.host.pageCalls, greaterThan(before));
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(RefreshProgressIndicator), findsNothing);
    });

    shellTest('one pull at a time', (tester) async {
      await _open(tester);
      final catchUp = _container(tester).read(catchUpProvider);
      expect(identical(catchUp.pull(), catchUp.pull()), isTrue);
      await _real(tester);
    });

    testWidgets('does not wait for Gmail, only SMS and notifications', (
      tester,
    ) async {
      final engine = (await tester.runAsync(openMemoryEngine))!;
      addTearDown(() => tester.runAsync(engine.close));
      final import = _FakeImport();
      final gmailHold = Completer<void>();
      final c = ProviderContainer(
        overrides: [
          hostApiProvider.overrideWithValue(FakeHostApi()),
          initialAuthStateProvider.overrideWithValue(const Ready()),
          engineProvider.overrideWithValue(engine),
          importControllerProvider.overrideWith(() => import),
          notificationAccessProvider.overrideWith(_FakeAccess.new),
          gmailSyncProvider.overrideWith(_FakeGmail.new),
          keyStoreProvider.overrideWithValue(MemoryKeyStore()),
          clockSourceProvider.overrideWithValue(() => _start),
        ],
      );
      addTearDown(c.dispose);
      final gmail = c.read(gmailSyncProvider) as _FakeGmail..hold = gmailHold;
      import.startHold = Completer<void>();

      var ended = false;
      final pull = c.read(catchUpProvider).pull().then((_) => ended = true);
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      expect(gmail.calls, ['poll'], reason: 'Gmail started alongside');
      expect(ended, isFalse, reason: 'SMS still reading');

      import.startHold!.complete();
      await tester.runAsync(() => pull);
      expect(ended, isTrue);
      expect(gmailHold.isCompleted, isFalse, reason: 'Gmail still held');
      gmailHold.complete();
    });

    testWidgets('a read that does not end stops the spinner at the cap', (
      tester,
    ) async {
      final engine = (await tester.runAsync(openMemoryEngine))!;
      addTearDown(() => tester.runAsync(engine.close));
      final import = _FakeImport()..startHold = Completer<void>();
      final c = ProviderContainer(
        overrides: [
          hostApiProvider.overrideWithValue(FakeHostApi()),
          initialAuthStateProvider.overrideWithValue(const Ready()),
          engineProvider.overrideWithValue(engine),
          importControllerProvider.overrideWith(() => import),
          notificationAccessProvider.overrideWith(_FakeAccess.new),
          gmailSyncProvider.overrideWith(_FakeGmail.new),
          keyStoreProvider.overrideWithValue(MemoryKeyStore()),
          clockSourceProvider.overrideWithValue(() => _start),
        ],
      );
      addTearDown(c.dispose);
      var ended = false;
      unawaited(c.read(catchUpProvider).pull().then((_) => ended = true));
      await tester.pump(const Duration(seconds: 9));
      expect(ended, isFalse);
      await tester.pump(const Duration(seconds: 2));
      expect(ended, isTrue);
      import.startHold!.complete();
    });

    shellTest('a pull while signed out does nothing', (tester) async {
      final rig = await _open(tester, auth: const SignedOut());
      await tester.runAsync(_container(tester).read(catchUpProvider).pull);
      expect(rig.host.pageCalls, 0);
    });

    for (final path in [
      '/home',
      '/insights',
      '/budgets',
      '/transactions',
      '/calendar',
      '/profile',
    ]) {
      shellTest('$path can be pulled at 320 dp and text 2.0', (tester) async {
        final engine = await openEngine(tester, messages: sampleMessages);
        await pumpApp(
          tester,
          engine,
          initialLocation: path,
          size: const Size(320, 568),
          textScale: 2,
          reducedMotion: true,
          settle: false,
        );
        await _real(tester);
        await _real(tester);
        expect(find.byType(FincyRefresh), findsWidgets);
        expect(tester.takeException(), isNull);
        await _pull(tester, dy: 150);
        await _real(tester);
        await tester.pump(pullRefreshCap);
        expect(find.byType(RefreshProgressIndicator), findsNothing);
        expect(tester.takeException(), isNull);
      });

      shellTest('$path deep pull shows the note at 320 dp and text 2.0', (
        tester,
      ) async {
        final engine = await openEngine(tester, messages: sampleMessages);
        await pumpApp(
          tester,
          engine,
          initialLocation: path,
          size: const Size(320, 568),
          textScale: 2,
          reducedMotion: true,
          settle: false,
        );
        await _real(tester);
        await _real(tester);
        await _pull(tester, dy: 600);
        await _real(tester);
        expect(find.byType(RefreshPill), findsOneWidget);
        expect(find.byType(SnackBar), findsNothing);
        expect(tester.takeException(), isNull);
        await tester.pump(pullRefreshCap);
      });
    }
  });

  shellTest('/splits can be pulled at 320 dp and text 2.0', (tester) async {
    await openSplits(
      tester,
      splitsApi(),
      size: const Size(320, 568),
      textScale: 2,
    );
    expect(find.byType(FincyRefresh), findsWidgets);
    expect(tester.takeException(), isNull);
    await _pull(tester);
    await _real(tester);
    await tester.pump(pullRefreshCap);
    expect(find.byType(RefreshProgressIndicator), findsNothing);
  });

  group('progress glow', () {
    Future<ProviderContainer> app(
      WidgetTester tester, {
      StreamController<bool>? settled,
      Size size = const Size(390, 844),
      double textScale = 1,
    }) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        settle: false,
        size: size,
        textScale: textScale,
        overrides: [
          if (settled != null)
            settledProvider.overrideWith((ref) => settled.stream),
        ],
      );
      return _container(tester);
    }

    double opacity(WidgetTester tester) => tester
        .widget<AnimatedOpacity>(
          find.descendant(
            of: find.byType(ReadGlow),
            matching: find.byType(AnimatedOpacity),
          ),
        )
        .opacity;

    Future<void> wait(WidgetTester tester) async {
      await tester.pump();
      await tester.pump(ReadGlowTokens.showDelay);
      await tester.pump(ReadGlowTokens.fade);
    }

    shellTest('shows while the ledger is not settled, hides after', (
      tester,
    ) async {
      final settled = StreamController<bool>();
      addTearDown(settled.close);
      await app(tester, settled: settled);
      settled.add(false);
      await wait(tester);
      expect(opacity(tester), 1);
      final glow = tester.getTopLeft(find.byType(ReadGlow));
      expect(glow.dy, 59, reason: 'just under the status bar');

      settled.add(true);
      await wait(tester);
      expect(opacity(tester), 0);
    });

    shellTest('shows during a Gmail sync', (tester) async {
      final c = await app(tester);
      c.read(gmailStateProvider.notifier).set(const Syncing('a@b.in', null, 3));
      await wait(tester);
      expect(opacity(tester), 1);
      c.read(gmailStateProvider.notifier).set(const NotLinked());
      await wait(tester);
      expect(opacity(tester), 0);
    });

    shellTest('shows during the notification drain', (tester) async {
      final c = await app(tester);
      c.read(notificationDrainProvider.notifier).set(true);
      await wait(tester);
      expect(opacity(tester), 1);
      c.read(notificationDrainProvider.notifier).set(false);
      await wait(tester);
      expect(opacity(tester), 0);
    });

    shellTest('shows during an SMS import', (tester) async {
      final engine = await openEngine(tester);
      final hold = Completer<void>();
      final host = FakeHostApi(inbox: sampleInbox())..hold = hold.future;
      await pumpApp(tester, engine, host: host, settle: false);
      unawaited(
        _container(tester).read(importControllerProvider.notifier).start(),
      );
      await _real(tester);
      await wait(tester);
      expect(opacity(tester), 1);

      hold.complete();
      await _real(tester);
      await _real(tester);
      await wait(tester);
      expect(
        _container(tester).read(importControllerProvider),
        isA<ImportDone>(),
      );
      expect(opacity(tester), 0);
    });

    shellTest('fits 320 dp at text 2.0', (tester) async {
      final settled = StreamController<bool>();
      addTearDown(settled.close);
      await app(
        tester,
        settled: settled,
        size: const Size(320, 568),
        textScale: 2,
      );
      settled.add(false);
      await wait(tester);
      expect(opacity(tester), 1);
      expect(tester.takeException(), isNull);
    });
  });
}
