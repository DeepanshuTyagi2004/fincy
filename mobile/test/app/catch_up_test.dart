import 'dart:async';
import 'dart:convert';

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

/// Catch-up on open and resume after a 30 second guard, pull to refresh at
/// once, and the progress glow while any read runs (#115, #125).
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
  await tester.fling(
    find.byType(FincyRefresh).first,
    Offset(0, dy),
    1000,
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(FincyApp)));

/// A store that says the last catch-up began at [at].
MemoryKeyStore _lastRunAt(DateTime at) => MemoryKeyStore()
  ..values['catch_up_last_run'] = utf8.encode('${at.millisecondsSinceEpoch}');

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
    overrides: [initialAuthStateProvider.overrideWithValue(auth)],
  );
  await _real(tester);
  return rig;
}

class _FakeImport extends ImportController {
  final calls = <String>[];
  Completer<void>? hold;

  @override
  Future<void> start() async => calls.add('start');

  @override
  Future<void> recheckPermission() async => calls.add('recheck');

  @override
  Future<void> rereadAll() async {
    calls.add('reread');
    await hold?.future;
  }
}

class _FakeAccess extends NotificationAccess {
  int syncs = 0;

  @override
  Future<void> sync() async => syncs++;
}

class _FakeGmail extends GmailSync {
  _FakeGmail(super.ref);

  final calls = <String>[];

  @override
  Future<void> rescan() async => calls.add('rescan');

  @override
  Future<void> catchUpInBackground() async => calls.add('catchUp');
}

class _FailingKeys implements KeyStore {
  @override
  Future<List<int>?> read(String name) async => null;

  @override
  Future<void> write(String name, List<int> value) =>
      Future.error(StateError('no storage'));
}

void main() {
  group('hardRefresh', () {
    late _FakeImport import;
    late _FakeAccess access;
    late _FakeGmail gmail;
    late MemoryKeyStore keys;
    late DateTime now;
    late StreamController<bool> settled;

    ProviderContainer open({AuthState auth = const Ready(), KeyStore? store}) {
      import = _FakeImport();
      access = _FakeAccess();
      keys = MemoryKeyStore();
      now = _start;
      settled = StreamController<bool>();
      addTearDown(() => unawaited(settled.close()));
      final c = ProviderContainer(
        overrides: [
          initialAuthStateProvider.overrideWithValue(auth),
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
      expect(keys.values, contains('catch_up_last_run'));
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
      expect(gmail.calls, ['rescan', 'catchUp']);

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
    late DateTime now;

    ProviderContainer open() {
      import = _FakeImport();
      now = _start;
      final c = ProviderContainer(
        overrides: [
          initialAuthStateProvider.overrideWithValue(const Ready()),
          importControllerProvider.overrideWith(() => import),
          notificationAccessProvider.overrideWith(_FakeAccess.new),
          gmailSyncProvider.overrideWith(_FakeGmail.new),
          keyStoreProvider.overrideWithValue(MemoryKeyStore()),
          clockSourceProvider.overrideWithValue(() => now),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    test('now() then auto() at cold start starts the reads once', () async {
      final catchUp = open().read(catchUpProvider)..now();
      await catchUp.auto();
      // The second call starts nothing; it only re-checks the permission.
      expect(import.calls, ['start', 'recheck']);
    });

    test('auto() reads again after the guard, not before', () async {
      final catchUp = open().read(catchUpProvider);
      await catchUp.auto();
      now = _start.add(const Duration(seconds: 10));
      await catchUp.auto();
      expect(import.calls, ['start', 'recheck']);
      now = _start.add(catchUpMinGap);
      await catchUp.auto();
      expect(import.calls, ['start', 'recheck', 'start']);
    });

    test('now() ignores the guard', () async {
      final catchUp = open().read(catchUpProvider)..now();
      catchUp.now();
      expect(import.calls, ['start', 'start']);
    });
  });

  group('debounce', () {
    shellTest('a resume at 10 s reads nothing, at 1 minute reads', (
      tester,
    ) async {
      final rig = await _open(tester);
      final opened = rig.host.pageCalls;
      expect(opened, greaterThan(0), reason: 'the first open reads');

      rig.now = _start.add(const Duration(seconds: 10));
      _resume(tester);
      await _real(tester);
      expect(rig.host.pageCalls, opened);

      rig.now = _start.add(const Duration(minutes: 1));
      _resume(tester);
      await _real(tester);
      expect(rig.host.pageCalls, greaterThan(opened));
    });

    shellTest('a resume inside the gap still re-checks the permission', (
      tester,
    ) async {
      final rig = await _open(tester);
      rig.host.permission = SmsPermissionStateMsg.denied;
      rig.now = _start.add(const Duration(seconds: 10));
      _resume(tester);
      await _real(tester);
      expect(
        _container(tester).read(importControllerProvider),
        isA<ImportPermissionMissing>(),
      );

      // Granted in Android's settings: the import starts at once.
      final before = rig.host.pageCalls;
      rig.host.permission = SmsPermissionStateMsg.granted;
      rig.now = _start.add(const Duration(seconds: 20));
      _resume(tester);
      await _real(tester);
      expect(rig.host.pageCalls, greaterThan(before));
    });

    shellTest('a cold start inside the gap reads nothing', (tester) async {
      final engine = await openEngine(tester);
      final first = await _open(tester, engine: engine);
      expect(first.host.pageCalls, greaterThan(0));
      await tester.pumpWidget(const SizedBox());

      final again = await _open(
        tester,
        engine: engine,
        keys: _lastRunAt(_start.subtract(const Duration(seconds: 10))),
      );
      expect(again.host.pageCalls, 0);
      expect(
        _container(tester).read(importControllerProvider),
        isA<ImportDone>(),
        reason: 'Home does not wait on a read that is not coming',
      );
    });

    shellTest('a cold start inside the gap finishes an unfinished backfill', (
      tester,
    ) async {
      final rig = await _open(
        tester,
        keys: _lastRunAt(_start.subtract(const Duration(seconds: 10))),
      );
      expect(rig.host.pageCalls, greaterThan(0));
    });

    shellTest('a cold start after the guard reads', (tester) async {
      final rig = await _open(
        tester,
        keys: _lastRunAt(_start.subtract(const Duration(minutes: 1))),
      );
      expect(rig.host.pageCalls, greaterThan(0));
    });

    shellTest('becoming ready reads at once; an unlock waits for the gap', (
      tester,
    ) async {
      final rig = await _open(
        tester,
        auth: const SignedOut(),
        keys: _lastRunAt(_start.subtract(const Duration(seconds: 10))),
      );
      expect(rig.host.pageCalls, 0);
      final auth = _container(tester).read(authStateProvider.notifier);

      auth.ready();
      await _real(tester);
      final signedIn = rig.host.pageCalls;
      expect(signedIn, greaterThan(0));

      auth
        ..lock()
        ..ready();
      await _real(tester);
      expect(rig.host.pageCalls, signedIn);
    });
  });

  group('pull to refresh', () {
    shellTest('starts a read inside the gap and ends when it settles', (
      tester,
    ) async {
      final rig = await _open(tester);
      final before = rig.host.pageCalls;
      rig.now = _start.add(const Duration(seconds: 10));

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

    shellTest('a read that does not settle ends the spinner at the cap', (
      tester,
    ) async {
      final settled = StreamController<bool>();
      addTearDown(settled.close);
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        settle: false,
        overrides: [settledProvider.overrideWith((ref) => settled.stream)],
      );
      settled.add(false);
      final done = _container(tester).read(catchUpProvider).pull();
      var ended = false;
      unawaited(done.then((_) => ended = true));
      await _real(tester);
      expect(ended, isFalse);
      await tester.pump(pullRefreshCap);
      expect(ended, isTrue);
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
