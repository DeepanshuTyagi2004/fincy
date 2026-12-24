import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:fincy/app/api/session_store.dart';
import 'package:fincy/app/app.dart';
import 'package:fincy/app/dealt.dart';
import 'package:fincy/app/import_controller.dart';
import 'package:fincy/app/key_store.dart';
import 'package:fincy/app/onboarding_flag.dart';
import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/app/push.dart';
import 'package:fincy/app/scan_to_pay.dart';
import 'package:fincy/features/alerts/payment_popup.dart';
import 'package:fincy/features/transaction/transaction_page.dart';
import 'package:fincy/features/scan/scan_camera.dart';
import 'package:fincy/features/scan/scan_page.dart';
import 'package:fincy/features/auth/sign_in_page.dart';
import 'package:fincy/features/home/home_page.dart';
import 'package:fincy/features/lock/app_lock.dart';
import 'package:fincy/features/lock/lock_page.dart';
import 'package:fincy/features/onboarding/name_page.dart';
import 'package:fincy/features/splits/group_page.dart';
import 'package:fincy/features/splits/pending_people.dart';
import 'package:fincy/features/splits/split_detail_sheet.dart';
import 'package:fincy/features/splits/splits_page.dart';
import 'package:fincy/features/splits/split_snapshot.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:fincy/widgets/fincy_wave.dart';
import 'package:fincy/platform/contract.g.dart' show SmsPermissionStateMsg;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_host_api.dart';
import '../support/fake_scan_camera.dart';
import '../support/memory_key_store.dart';

Future<void> _signIn(KeyStore keys) =>
    SessionStore(keys).write(oldSessionForTests);

FakeHostApi _denied() => FakeHostApi(permission: SmsPermissionStateMsg.denied);

/// Waits for the import a ready app starts at open to end, so the engine does
/// not close under it.
Future<void> _importSettles(WidgetTester tester) async {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(FincyApp)),
  );
  for (var i = 0; i < 100; i++) {
    final status = container.read(importControllerProvider);
    if (status is! ImportIdle && status is! ImportRunning) break;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
  }
  await tester.pumpAndSettle();
}

/// A push plugin whose streams the test drives; it has no token, so nothing
/// reaches the server.
class _FakePush implements PushMessaging {
  final messages = StreamController<PushMessage>.broadcast();
  final opened = StreamController<PushMessage>.broadcast();
  PushMessage? initial;
  int deleted = 0;

  @override
  Future<bool> requestPermission() async => false;
  @override
  Future<String?> token() async => null;
  @override
  Stream<String> get onTokenRefresh => const Stream.empty();
  @override
  Stream<PushMessage> get onMessage => messages.stream;
  @override
  Stream<PushMessage> get onOpened => opened.stream;
  // Like the plugin: the message that started the app is handed out once.
  @override
  Future<PushMessage?> initialMessage() async {
    final first = initial;
    initial = null;
    return first;
  }

  @override
  Future<void> deleteToken() async => deleted++;
}

const oldSessionForTests = Session(accessToken: 'a', refreshToken: 'r');

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final bundleJson = File('assets/parser/bundle.json').readAsStringSync();
  final merchantsJson = File('assets/parser/merchants.json').readAsStringSync();
  final shopWordsJson = File(
    'assets/parser/shop_words.json',
  ).readAsStringSync();
  late Directory dir;
  late MemoryKeyStore keys;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('app');
    keys = MemoryKeyStore();
  });
  // Start fresh removes and recreates the data folder; a slow run can reach
  // the tear-down between the two, or while it removes the folder.
  tearDown(() {
    try {
      dir.deleteSync(recursive: true);
    } on FileSystemException {
      // Already gone (or being recreated): a temp folder, nothing to keep.
    }
  });

  Future<void> run(
    WidgetTester tester, {
    Authenticator? lock,
    FakeHostApi? host,
    List<Override> more = const [],
    PushMessaging push = const UnavailablePushMessaging(),
  }) async {
    final app = (await tester.runAsync(
      () => startApp(
        overrides: [
          settledProvider.overrideWith((ref) => Stream.value(true)),
          ...more,
        ],
        keys: keys,
        dataDir: () async => dir,
        bundleJson: () async => bundleJson,
        merchantsJson: () async => merchantsJson,
        shopWordsJson: () async => shopWordsJson,
        push: push,
        host: host ?? FakeHostApi(permission: SmsPermissionStateMsg.denied),
        authenticator: lock ?? const UnavailableAuthenticator(),
      ),
    ))!;
    // The hero sculpture drifts for ever; reduced motion holds it still.
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
  }

  /// Unmounts the app and closes its engine.
  Future<void> finish(WidgetTester tester) async {
    final container = ProviderScope.containerOf(
      tester.element(find.byType(FincyApp)),
    );
    final engine = container.read(engineProvider);
    await tester.pumpWidget(const SizedBox());
    // The app owns this container and never disposes it; dispose it here so
    // Home's midnight timer does not outlive the test.
    container.dispose();
    await tester.pump(const Duration(seconds: 1));
    // Drift's close waits for any query the disposed screens left on the
    // test's fake clock, which can no longer advance here; cap the wait so a
    // leftover query cannot hang the run (COMMON_FOOTSHOTS.md).
    await tester.runAsync(
      () =>
          engine.close().timeout(const Duration(seconds: 2), onTimeout: () {}),
    );
  }

  testWidgets('no session starts on sign-in, even with a finished first run', (
    tester,
  ) async {
    await markOnboarded(keys);
    await run(tester);
    expect(find.byType(SignInPage), findsOneWidget);
    expect(find.byType(HomePage), findsNothing);
    await finish(tester);
  });

  testWidgets('a session without a finished first run resumes at the name', (
    tester,
  ) async {
    await _signIn(keys);
    await run(tester);
    expect(find.byType(NamePage), findsOneWidget);
    await finish(tester);
  });

  Future<void> seedPending() => PendingStore(keys, 'u1').write(
    const PendingState(
      members: [PendingMember(id: 'p-1', name: 'Kabir', phone: '1')],
    ),
  );

  testWidgets('a fresh install wipes leftover pending people', (tester) async {
    await seedPending();
    await SplitSnapshotStore(keys, 'u1').write(
      const SplitSnapshot(meId: 'u1', groups: [], people: [], groupMembers: {}),
    );
    await run(tester);
    expect((await PendingStore(keys, 'u1').read()).members, isEmpty);
    expect(await SplitSnapshotStore(keys, 'u1').read(), isNull);
    await finish(tester);
  });

  testWidgets('a returning user keeps their pending people', (tester) async {
    await markOnboarded(keys);
    await seedPending();
    await run(tester);
    expect((await PendingStore(keys, 'u1').read()).members, hasLength(1));
    await finish(tester);
  });

  testWidgets('an unreadable first-run flag resumes at the name, no crash', (
    tester,
  ) async {
    keys = _FlagReadFails();
    await _signIn(keys);
    await run(tester);
    expect(find.byType(NamePage), findsOneWidget);
    await finish(tester);
  });

  testWidgets('an unreadable session starts on sign-in, no crash', (
    tester,
  ) async {
    keys = _SessionReadFails();
    await run(tester);
    expect(find.byType(SignInPage), findsOneWidget);
    await finish(tester);
  });

  testWidgets('a cold start from a scan entry lands on Home while Scan to pay '
      'is off, and ignores a failing host', (tester) async {
    await _signIn(keys);
    await markOnboarded(keys);
    await run(tester, host: _denied()..launchRoute = '/scan');
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.text('Scan to pay is off'), findsNothing);
    await _importSettles(tester);
    await finish(tester);

    await run(tester, host: _denied()..launchFails = true);
    expect(find.byType(HomePage), findsOneWidget);
    await _importSettles(tester);
    await finish(tester);
  });

  testWidgets('a cold start from a scan entry lands on the lock behind the '
      'app lock while Scan to pay is off', (tester) async {
    await _signIn(keys);
    await markOnboarded(keys);
    keys.values['app_lock'] = [1];
    await run(tester, lock: _Denies(), host: _denied()..launchRoute = '/scan');
    expect(find.byType(LockPage), findsOneWidget);
    expect(find.byType(HomePage), findsNothing);
    await _importSettles(tester);
    await finish(tester);
  });

  testWidgets('a cold start from a scan entry opens the scanner while Scan to '
      'pay is on', (tester) async {
    await _signIn(keys);
    await markOnboarded(keys);
    await run(
      tester,
      host: _denied()..launchRoute = '/scan',
      more: [
        scanToPayAvailableProvider.overrideWithValue(true),
        scanCameraFactoryProvider.overrideWithValue(FakeScanCamera.new),
      ],
    );
    expect(find.byType(ScanPage), findsOneWidget);
    await _importSettles(tester);
    await finish(tester);
  });

  testWidgets('coming back to the app from a scan entry opens the scanner', (
    tester,
  ) async {
    await _signIn(keys);
    await markOnboarded(keys);
    final host = _denied();
    await run(
      tester,
      host: host,
      more: [
        scanToPayAvailableProvider.overrideWithValue(true),
        scanCameraFactoryProvider.overrideWithValue(FakeScanCamera.new),
      ],
    );
    expect(find.byType(ScanPage), findsNothing);
    host.launchRoute = '/scan';
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.byType(ScanPage), findsOneWidget);
    await _importSettles(tester);
    await finish(tester);
  });

  testWidgets('a colour dealt by the popup is the one the app shows', (
    tester,
  ) async {
    await markOnboarded(keys);
    await run(tester, host: _denied());
    final container = ProviderScope.containerOf(
      tester.element(find.byType(FincyApp)),
    );
    await container.read(dealDeckProvider.future);
    // The popup's own engine, writing to the same store.
    final popup = await DealDeck.load(keys);
    final dealt = popup.of('payment:1');
    await popup.saved;
    for (final state in const [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    final deck = await container.read(dealDeckProvider.future);
    expect(deck.peek('payment:1'), dealt);
    await _importSettles(tester);
    await finish(tester);
  });

  testWidgets('a cold start from a payment alert button opens its popup over '
      'the first screen; Open Fincy closes it', (tester) async {
    await run(tester, host: _denied()..launchRoute = 'fincy://popup/change/5');
    expect(find.text('Sign in to change the category'), findsOneWidget);
    await tester.tap(find.text('Open Fincy'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in to change the category'), findsNothing);
    expect(find.byType(SignInPage), findsOneWidget);
    await finish(tester);
  });

  testWidgets('the app lock covers a finished first run at a cold start', (
    tester,
  ) async {
    await _signIn(keys);
    await markOnboarded(keys);
    keys.values['app_lock'] = [1];
    await run(tester, lock: _Denies());
    expect(find.byType(LockPage), findsOneWidget);
    expect(find.byType(HomePage), findsNothing);
    await finish(tester);
  });

  testWidgets('startApp opens the ledger and shows Home', (tester) async {
    await _signIn(keys);
    await markOnboarded(keys);
    await run(tester);
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.textContaining('started fresh'), findsNothing);
    await finish(tester);
  });

  group('split pushes', () {
    Future<_FakePush> start(WidgetTester tester, {PushMessage? initial}) async {
      await _signIn(keys);
      await markOnboarded(keys);
      final push = _FakePush()..initial = initial;
      await run(tester, push: push);
      return push;
    }

    testWidgets('a message while the app is open shows its text', (
      tester,
    ) async {
      final push = await start(tester);
      push.messages.add(const PushMessage(body: 'Asha invited you'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Asha invited you'), findsOneWidget);
      await _importSettles(tester);
      await finish(tester);
    });

    testWidgets('a tap on an invite opens the Splits tab', (tester) async {
      final push = await start(tester);
      expect(find.byType(SplitsPage), findsNothing);
      push.opened.add(const PushMessage(data: {'kind': 'invite'}));
      await tester.pumpAndSettle();
      expect(find.byType(SplitsPage), findsOneWidget);
      await _importSettles(tester);
      await finish(tester);
    });

    testWidgets('the tap that started the app opens the group and the split', (
      tester,
    ) async {
      await start(
        tester,
        initial: const PushMessage(
          data: {'kind': 'split_added', 'groupId': 'g1', 'splitId': 's1'},
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(GroupPage), findsOneWidget);
      expect(find.byType(SplitDetailSheet), findsOneWidget);
      await _importSettles(tester);
      await finish(tester);
    });

    testWidgets('signing out drops this device\'s push token', (tester) async {
      final push = await start(tester);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(FincyApp)),
      );
      container.read(authStateProvider.notifier).signOut();
      await tester.pumpAndSettle();
      expect(push.deleted, 1);
      await finish(tester);
    });
  });

  group('a tapped notification waits for the unlock (#14)', () {
    const splitTap = PushMessage(
      data: {'kind': 'split_added', 'groupId': 'g1', 'splitId': 's1'},
    );
    late _Switch lock;
    late FakeHostApi host;
    late _FakePush push;
    late DateTime now;

    setUp(() {
      lock = _Switch();
      host = _denied();
      push = _FakePush();
      now = DateTime.utc(2026, 12, 22, 10);
    });

    Future<ProviderContainer> start(
      WidgetTester tester, {
      bool signedIn = true,
    }) async {
      if (signedIn) await _signIn(keys);
      await markOnboarded(keys);
      keys.values['app_lock'] = [1];
      await run(
        tester,
        lock: lock,
        host: host,
        push: push,
        more: [lockClockProvider.overrideWithValue(() => now)],
      );
      return ProviderScope.containerOf(tester.element(find.byType(FincyApp)));
    }

    void away(WidgetTester tester) {
      for (final s in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      now = now.add(const Duration(minutes: 2));
    }

    Future<void> back(WidgetTester tester) async {
      for (final s in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      await tester.pumpAndSettle();
    }

    Future<void> unlock(WidgetTester tester) async {
      lock.pass = true;
      await tester.tap(find.widgetWithText(FincyButton, 'Unlock'));
      await tester.pumpAndSettle();
    }

    /// Ready first, then in the background long enough to lock.
    Future<ProviderContainer> startThenLock(WidgetTester tester) async {
      lock.pass = true;
      final container = await start(tester);
      lock.pass = false;
      away(tester);
      await back(tester);
      expect(find.byType(LockPage), findsOneWidget);
      return container;
    }

    Future<void> end(WidgetTester tester) async {
      await _importSettles(tester);
      await finish(tester);
    }

    testWidgets('a split tap behind the lock shows nothing until unlocked; '
        'the latest one then opens once', (tester) async {
      await startThenLock(tester);
      push.opened.add(const PushMessage(data: {'kind': 'invite'}));
      push.opened.add(splitTap);
      await tester.pumpAndSettle();
      expect(find.byType(SplitDetailSheet), findsNothing);
      expect(find.byType(GroupPage), findsNothing);
      expect(find.byType(LockPage), findsOneWidget);

      await unlock(tester);
      expect(find.byType(GroupPage), findsOneWidget);
      expect(find.byType(SplitDetailSheet), findsOneWidget);
      expect(find.byType(SplitsPage), findsNothing);

      // Opened once: locking and unlocking again brings nothing back.
      lock.pass = false;
      away(tester);
      await back(tester);
      await unlock(tester);
      expect(find.byType(SplitDetailSheet), findsNothing);
      await end(tester);
    });

    testWidgets('a payment tap behind the lock opens after the unlock', (
      tester,
    ) async {
      lock.pass = true;
      await start(tester);
      lock.pass = false;
      away(tester);
      host.launchRoute = '/txn/5';
      await back(tester);
      expect(find.byType(LockPage), findsOneWidget);
      expect(find.byType(TransactionPage), findsNothing);

      await unlock(tester);
      expect(find.byType(TransactionPage), findsOneWidget);
      await end(tester);
    });

    testWidgets('a cold start from a payment tap opens after the unlock', (
      tester,
    ) async {
      host.launchRoute = '/txn/5';
      await start(tester);
      expect(find.byType(LockPage), findsOneWidget);
      expect(find.byType(TransactionPage), findsNothing);

      await unlock(tester);
      expect(find.byType(TransactionPage), findsOneWidget);
      await end(tester);
    });

    testWidgets('a cold start from a popup button opens the popup only after '
        'the unlock', (tester) async {
      host.launchRoute = 'fincy://popup/change/5';
      await start(tester);
      expect(find.byType(PaymentPopup), findsNothing);
      expect(lock.asked, 1, reason: 'only the lock page asks');

      await unlock(tester);
      // The popup asked for the owner itself, as it does when unlocked.
      expect(lock.asked, 3);
      await end(tester);
    });

    testWidgets('a tap that lands before the resume has locked waits too', (
      tester,
    ) async {
      lock.pass = true;
      await start(tester);
      lock.pass = false;
      away(tester);
      // Coming back: frames run, the lock is not decided yet.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      push.opened.add(splitTap);
      await tester.pumpAndSettle();
      expect(find.byType(SplitDetailSheet), findsNothing);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.byType(SplitDetailSheet), findsNothing);

      await unlock(tester);
      expect(find.byType(SplitDetailSheet), findsOneWidget);
      await end(tester);
    });

    testWidgets('a message behind the lock shows no text', (tester) async {
      await startThenLock(tester);
      push.messages.add(const PushMessage(body: 'Asha added Dinner'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Asha added Dinner'), findsNothing);
      await end(tester);
    });

    testWidgets('signing out drops the held target', (tester) async {
      host.launchRoute = '/txn/5';
      final container = await start(tester);
      container.read(authStateProvider.notifier).signOut();
      await tester.pumpAndSettle();
      container.read(authStateProvider.notifier).ready();
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
      expect(find.byType(TransactionPage), findsNothing);
      await end(tester);
    });

    testWidgets('a tap that found no session is dropped, not kept for whoever '
        'signs in', (tester) async {
      host.launchRoute = '/txn/5';
      push.initial = splitTap;
      final container = await start(tester, signedIn: false);
      expect(find.byType(SignInPage), findsOneWidget);
      container.read(authStateProvider.notifier).ready();
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
      expect(find.byType(TransactionPage), findsNothing);
      expect(find.byType(SplitDetailSheet), findsNothing);
      await end(tester);
    });
  });

  testWidgets('a lost key shows the fresh-start notice once', (tester) async {
    await _signIn(keys);
    await markOnboarded(keys);
    await run(tester);
    await finish(tester);
    keys.values.remove('ledger_db_key');
    await run(tester);
    expect(
      find.text(
        'Fincy could not open your saved data on this device, so it started '
        'fresh.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.textContaining('started fresh'), findsNothing);
    await finish(tester);
  });

  group('startup failure', () {
    Future<Widget> startWith(KeyStore store) => startApp(
      overrides: [settledProvider.overrideWith((ref) => Stream.value(true))],
      keys: store,
      dataDir: () async => dir,
      bundleJson: () async => bundleJson,
      merchantsJson: () async => merchantsJson,
      shopWordsJson: () async => shopWordsJson,
      host: FakeHostApi(permission: SmsPermissionStateMsg.denied),
    );

    void setUpView(WidgetTester tester, {bool dark = true, double scale = 1}) {
      tester.view
        ..physicalSize = const Size(390, 844)
        ..devicePixelRatio = 1;
      tester.platformDispatcher
        ..textScaleFactorTestValue = scale
        ..platformBrightnessTestValue = dark
            ? Brightness.dark
            : Brightness.light
        ..accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
          disableAnimations: true,
        );
      addTearDown(() {
        tester.view.reset();
        tester.platformDispatcher.clearAllTestValues();
      });
    }

    for (final dark in [true, false]) {
      testWidgets('a key store that cannot write shows the error screen '
          '(dark: $dark, 320 dp, text 2.0)', (tester) async {
        final store = _FlakyKeys()..failWrites = true;
        final app = (await tester.runAsync(() => startWith(store)))!;
        setUpView(tester, dark: dark, scale: 2);
        tester.view.physicalSize = const Size(320, 568);
        await tester.pumpWidget(app);
        await tester.pumpAndSettle();
        expect(find.text('Fincy could not start'), findsOneWidget);
        expect(find.text('Try again'), findsOneWidget);
        expect(find.textContaining('secret-detail'), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }

    for (final dark in [true, false]) {
      testWidgets('a key read failure offers Start fresh '
          '(dark: $dark, 320 dp, text 2.0)', (tester) async {
        final store = _ReadDown()..down = true;
        final app = (await tester.runAsync(() => startWith(store)))!;
        setUpView(tester, dark: dark, scale: 2);
        tester.view.physicalSize = const Size(320, 568);
        await tester.pumpWidget(app);
        await tester.pumpAndSettle();
        expect(find.text("Fincy can't unlock your data"), findsOneWidget);
        expect(find.textContaining('secure storage'), findsOneWidget);
        expect(find.text('Try again'), findsOneWidget);
        expect(find.text('Start fresh'), findsOneWidget);
        expect(find.textContaining('secret-detail'), findsNothing);
        await tester.ensureVisible(find.text('Start fresh'));
        await tester.tap(find.text('Start fresh'));
        await tester.pumpAndSettle();
        expect(find.text('Start fresh?'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('Start fresh then Cancel does not open anything', (
      tester,
    ) async {
      final store = _ReadDown()..down = true;
      final app = (await tester.runAsync(() => startWith(store)))!;
      setUpView(tester);
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();
      store.readNames.clear();
      await tester.tap(find.text('Start fresh'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Start fresh?'), findsNothing);
      expect(find.text("Fincy can't unlock your data"), findsOneWidget);
      expect(store.writes, 0);
      expect(store.readNames, isEmpty);
    });

    testWidgets('Start fresh then confirm opens the app with new keys', (
      tester,
    ) async {
      final store = _ReadDown()..down = true;
      final app = (await tester.runAsync(() => startWith(store)))!;
      setUpView(tester);
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();
      store.readNames.clear();
      await tester.tap(find.text('Start fresh'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FincyButton, 'Start fresh').last);
      await _untilSignIn(tester);
      expect(find.byType(SignInPage), findsOneWidget);
      // Start over writes both keys and reads none of them.
      expect(store.values['ledger_db_key'], hasLength(32));
      expect(store.values['fingerprint_key'], hasLength(32));
      // The first-run flag and the pending-people and saved-copy indexes are
      // read for the fresh-install wipe.
      expect(store.readNames, [
        // A wipe the app was killed in is ended first (#69).
        'wipe_mark',
        'onboarding_done',
        'pending_people_index',
        'split_snapshot_index',
        'session',
        'app_lock',
        'scan_to_pay',
        // The tab order picks the first tab (#181).
        'tab_order',
        // The saved name for the own-name transfer rule (#86).
        'user_name',
        'theme_choice',
        // The progress glow watches the Gmail state, which reads the
        // linked address (#115).
        'gmail_email',
      ]);
      await finish(tester);
    });

    testWidgets('while Try again runs the buttons are off and progress shows', (
      tester,
    ) async {
      final store = _ReadDown()..down = true;
      final app = (await tester.runAsync(() => startWith(store)))!;
      setUpView(tester);
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures();
      await tester.pumpWidget(app);
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(FincyWave), findsNothing);
      bool enabled(String label) =>
          tester
              .widget<FincyButton>(find.widgetWithText(FincyButton, label))
              .onPressed !=
          null;
      expect(enabled('Try again'), isTrue);
      expect(enabled('Start fresh'), isTrue);

      final hold = store.hold = Completer<void>();
      await tester.tap(find.text('Try again'));
      await tester.pump();
      expect(find.byType(FincyWave), findsOneWidget);
      expect(enabled('Try again'), isFalse);
      expect(enabled('Start fresh'), isFalse);
      // A tap on a disabled Start fresh opens nothing.
      await tester.tap(find.text('Start fresh'));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Start fresh?'), findsNothing);

      hold.complete();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 600)),
      );
      await tester.pump(const Duration(seconds: 1));
      // Still down: a new error screen, idle again.
      expect(find.byType(FincyWave), findsNothing);
      expect(enabled('Try again'), isTrue);
    });

    testWidgets('a fast double tap on Start fresh opens one dialog', (
      tester,
    ) async {
      final store = _ReadDown()..down = true;
      final app = (await tester.runAsync(() => startWith(store)))!;
      setUpView(tester);
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start fresh'));
      await tester.tap(find.text('Start fresh'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text('Start fresh?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      // Cancel frees the guard: the dialog opens again.
      await tester.tap(find.text('Start fresh'));
      await tester.pumpAndSettle();
      expect(find.text('Start fresh?'), findsOneWidget);
    });

    testWidgets('a generic failure has no Start fresh', (tester) async {
      final store = _FlakyKeys()..failWrites = true;
      final app = (await tester.runAsync(() => startWith(store)))!;
      setUpView(tester);
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();
      expect(find.text('Fincy could not start'), findsOneWidget);
      expect(find.text('Start fresh'), findsNothing);
    });

    testWidgets('Try again switches the screen when the failure changes', (
      tester,
    ) async {
      final store = _ReadDown()..down = true;
      final app = (await tester.runAsync(() => startWith(store)))!;
      setUpView(tester);
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();
      store
        ..down = false
        ..failWrites = true;
      await tester.tap(find.text('Try again'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Fincy could not start'), findsOneWidget);
      expect(find.text('Start fresh'), findsNothing);
    });

    testWidgets('Try again starts the app after a key read failure', (
      tester,
    ) async {
      final store = _ReadDown()..down = true;
      final app = (await tester.runAsync(() => startWith(store)))!;
      setUpView(tester);
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();
      store.down = false;
      await tester.tap(find.text('Try again'));
      await _untilSignIn(tester);
      expect(find.byType(SignInPage), findsOneWidget);
      await finish(tester);
    });

    testWidgets('Try again starts the app when the second attempt works', (
      tester,
    ) async {
      final store = _FlakyKeys()..failWrites = true;
      final app = (await tester.runAsync(() => startWith(store)))!;
      setUpView(tester);
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();
      expect(find.text('Fincy could not start'), findsOneWidget);

      store.failWrites = false;
      await tester.tap(find.text('Try again'));
      await _untilSignIn(tester);
      expect(find.byType(SignInPage), findsOneWidget);
      expect(find.text('Fincy could not start'), findsNothing);
      await finish(tester);
    });

    testWidgets('a failing retry stays on the error screen, one at a time', (
      tester,
    ) async {
      final store = _FlakyKeys()..failWrites = true;
      final app = (await tester.runAsync(() => startWith(store)))!;
      setUpView(tester);
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();
      expect(store.writes, 1);

      final hold = store.hold = Completer<void>();
      await tester.tap(find.text('Try again'));
      await tester.tap(find.text('Try again'));
      hold.complete();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pumpAndSettle();
      expect(store.writes, 2);
      expect(find.text('Fincy could not start'), findsOneWidget);
    });
  });
}

class _FlagReadFails extends MemoryKeyStore {
  @override
  Future<List<int>?> read(String name) =>
      name == 'onboarding_done' ? throw StateError('down') : super.read(name);
}

class _SessionReadFails extends MemoryKeyStore {
  @override
  Future<List<int>?> read(String name) =>
      name == 'session' ? throw StateError('down') : super.read(name);
}

class _FlakyKeys extends MemoryKeyStore {
  bool failWrites = false;
  int writes = 0;
  Completer<void>? hold;

  @override
  Future<void> write(String name, List<int> value) async {
    writes++;
    await hold?.future;
    if (failWrites) throw StateError('secret-detail');
    await super.write(name, value);
  }
}

Future<void> _untilSignIn(WidgetTester tester) async {
  // The start takes 6 to 9 s of real time here, and more on a busy machine.
  for (var i = 0; i < 300 && find.byType(SignInPage).evaluate().isEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

/// Reads throw while [down]; writes can fail too.
class _ReadDown extends MemoryKeyStore {
  bool down = false;
  bool failWrites = false;
  final readNames = <String>[];
  int writes = 0;
  Completer<void>? hold;

  @override
  Future<List<int>?> read(String name) async {
    await hold?.future;
    readNames.add(name);
    if (down) throw StateError('secret-detail');
    return super.read(name);
  }

  @override
  Future<void> write(String name, List<int> value) async {
    writes++;
    if (failWrites) throw StateError('secret-detail');
    await super.write(name, value);
  }
}

class _Denies implements Authenticator {
  @override
  Future<UnlockResult> authenticate(String reason) async => UnlockResult.failed;
}

class _Switch implements Authenticator {
  bool pass = false;
  int asked = 0;

  @override
  Future<UnlockResult> authenticate(String reason) async {
    asked++;
    return pass ? UnlockResult.success : UnlockResult.failed;
  }
}
