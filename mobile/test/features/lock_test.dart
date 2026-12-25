import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/home/home_page.dart';
import 'package:fincy/features/lock/app_lock.dart';
import 'package:fincy/features/lock/lock_page.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/flow_harness.dart';
import '../support/memory_key_store.dart';
import '../support/shell_harness.dart';

Finder _button(String label) => find.widgetWithText(FincyButton, label);

void _background(WidgetTester tester) {
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
}

void _foreground(WidgetTester tester) {
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
}

void main() {
  group('lock screen', () {
    for (final dark in [true, false]) {
      shellTest('actions stay on screen; no overflow small and large '
          '(dark: $dark)', (tester) async {
        await pumpFlow(
          tester,
          initial: const Locked(),
          authenticator: FakeAuthenticator(UnlockResult.failed),
          size: const Size(320, 568),
          textScale: 2,
          dark: dark,
        );
        expect(tester.takeException(), isNull);
        expect(
          find.text("Use your phone's screen lock to continue."),
          findsOneWidget,
        );
        // The actions stay on screen, pinned at the foot.
        expect(tester.getBottomLeft(_button('Unlock')).dy, lessThan(568));
      });
    }

    shellTest('asks on open; a pass opens Home', (tester) async {
      final f = await pumpFlow(tester, initial: const Locked());
      expect(f.lock.reasons, ['Unlock Fincy']);
      expect(f.auth, isA<Ready>());
      expect(find.byType(HomePage), findsOneWidget);
    });

    shellTest('a phone that lost its screen lock stays locked, with a note', (
      tester,
    ) async {
      final f = await pumpFlow(
        tester,
        initial: const Locked(),
        authenticator: FakeAuthenticator(UnlockResult.unavailable),
      );
      expect(f.auth, isA<Locked>());
      expect(find.byType(LockPage), findsOneWidget);
      expect(
        find.textContaining('no screen lock or biometric'),
        findsOneWidget,
      );
      f.lock.result = UnlockResult.success;
      await tester.tap(_button('Unlock'));
      await tester.pumpAndSettle();
      expect(f.auth, isA<Ready>());
    });

    shellTest('a failure keeps the lock and shows a message; retry works', (
      tester,
    ) async {
      final denied = FakeAuthenticator(UnlockResult.failed);
      final f = await pumpFlow(
        tester,
        initial: const Locked(),
        authenticator: denied,
      );
      expect(find.byType(LockPage), findsOneWidget);
      expect(find.text('Could not unlock. Try again.'), findsOneWidget);
      expect(find.text('Welcome back'), findsOneWidget);
      // The message covers none of the card.
      expect(
        tester.getRect(find.text('Touch to unlock')).bottom,
        lessThan(tester.getRect(find.text('Could not unlock. Try again.')).top),
      );
      expect(f.auth, isA<Locked>());
      denied.result = UnlockResult.success;
      // One button: the phone's own prompt offers the PIN.
      expect(find.textContaining('PIN'), findsNothing);
      await tester.tap(_button('Unlock'));
      await tester.pumpAndSettle();
      expect(denied.reasons, hasLength(2));
      expect(f.auth, isA<Ready>());
    });

    shellTest('the Unlock button asks again', (tester) async {
      final denied = FakeAuthenticator(UnlockResult.failed);
      final f = await pumpFlow(
        tester,
        initial: const Locked(),
        authenticator: denied,
      );
      await tester.tap(_button('Unlock'));
      await tester.pumpAndSettle();
      expect(denied.reasons, hasLength(2));
      expect(f.auth, isA<Locked>());
    });

    for (final dark in [true, false]) {
      shellTest('320 dp, text 2.0 (dark: $dark)', (tester) async {
        await pumpFlow(
          tester,
          initial: const Locked(),
          size: const Size(320, 568),
          textScale: 2,
          dark: dark,
          authenticator: FakeAuthenticator(UnlockResult.failed),
        );
        expect(find.byType(LockPage), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });

  // #84: the app switcher keeps a picture of the screen, amounts included.
  group('app switcher', () {
    final cover = find.byKey(const Key('privacy-cover'));

    Future<FlowApp> open(WidgetTester tester, {required bool lockOn}) async {
      final keys = MemoryKeyStore();
      if (lockOn) keys.values['app_lock'] = [1];
      return pumpFlow(
        tester,
        initial: const Ready(),
        keys: keys,
        overrides: [initialAppLockProvider.overrideWithValue(lockOn)],
      );
    }

    shellTest('lock on: covered while not in front, then back', (tester) async {
      final f = await open(tester, lockOn: true);
      expect(cover, findsNothing);
      expect(f.host.hideInRecents, [true]);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(cover, findsOneWidget);
      expect(find.text('Amounts hidden'), findsOneWidget);
      // The screen under it is kept, not rebuilt from scratch.
      expect(find.byType(HomePage), findsOneWidget);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(cover, findsNothing);
    });

    shellTest('lock off: never covered; turning it on tells the phone', (
      tester,
    ) async {
      final f = await open(tester, lockOn: false);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(cover, findsNothing);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await f.container.read(appLockProvider.notifier).set(true, reason: 'why');
      await tester.pumpAndSettle();
      expect(f.host.hideInRecents, [false, true]);
    });
  });

  group('app lock setting', () {
    test('off by default; the setting stores and reads back', () async {
      final keys = MemoryKeyStore();
      expect(await readAppLock(keys), isFalse);
      final lock = FakeAuthenticator();
      final c = ProviderContainer(
        overrides: [
          authenticatorProvider.overrideWithValue(lock),
          keyStoreProvider.overrideWithValue(keys),
        ],
      );
      addTearDown(c.dispose);
      expect(c.read(appLockProvider), isFalse);
      expect(
        await c.read(appLockProvider.notifier).set(true, reason: 'why'),
        isTrue,
      );
      expect(lock.reasons, ['why']);
      expect(await readAppLock(keys), isTrue);
      expect(
        await c.read(appLockProvider.notifier).set(false, reason: 'why'),
        isFalse,
      );
      expect(lock.reasons, hasLength(1), reason: 'turning off asks nothing');
      expect(await readAppLock(keys), isFalse);
    });

    test('turning on needs a pass, so nobody locks themselves out', () async {
      final keys = MemoryKeyStore();
      final c = ProviderContainer(
        overrides: [
          authenticatorProvider.overrideWithValue(
            FakeAuthenticator(UnlockResult.failed),
          ),
          keyStoreProvider.overrideWithValue(keys),
        ],
      );
      addTearDown(c.dispose);
      expect(
        await c.read(appLockProvider.notifier).set(true, reason: 'x'),
        isFalse,
      );
      expect(await readAppLock(keys), isFalse);
    });

    test(
      'a store that fails reads as off and does not block the setting',
      () async {
        final broken = _Broken();
        expect(await readAppLock(broken), isFalse);
        final c = ProviderContainer(
          overrides: [
            authenticatorProvider.overrideWithValue(FakeAuthenticator()),
            keyStoreProvider.overrideWithValue(broken),
          ],
        );
        addTearDown(c.dispose);
        expect(
          await c.read(appLockProvider.notifier).set(true, reason: 'x'),
          isTrue,
        );
      },
    );

    test('the default providers are the stand-ins', () async {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(
        await c.read(authenticatorProvider).authenticate('x'),
        UnlockResult.unavailable,
      );
    });

    test('the stand-in authenticator has nothing to unlock with', () async {
      expect(
        await const UnavailableAuthenticator().authenticate('x'),
        UnlockResult.unavailable,
      );
    });
  });

  group('lock after the background', () {
    late DateTime now;

    // The harness has no LockLifecycle; wrap it in a tiny host.
    Future<FlowApp> pumpWithLifecycle(
      WidgetTester tester, {
      bool lockOn = true,
    }) async {
      now = DateTime.utc(2026, 12, 6, 10);
      final f = await pumpFlow(
        tester,
        initial: const Ready(),
        overrides: [
          initialAppLockProvider.overrideWithValue(lockOn),
          lockClockProvider.overrideWithValue(() => now),
        ],
        wrap: (child) => LockLifecycle(child: child),
      );
      return f;
    }

    shellTest('60 seconds away locks; shorter does not', (tester) async {
      final f = await pumpWithLifecycle(tester);
      _background(tester);
      now = now.add(const Duration(seconds: 59));
      _foreground(tester);
      await tester.pumpAndSettle();
      expect(f.auth, isA<Ready>());

      f.lock.result = UnlockResult.failed;
      _background(tester);
      now = now.add(const Duration(seconds: 60));
      _foreground(tester);
      await tester.pump();
      expect(f.auth, isA<Locked>());
    });

    shellTest('a clock set back while away locks', (tester) async {
      final f = await pumpWithLifecycle(tester);
      f.lock.result = UnlockResult.failed;
      _background(tester);
      now = now.subtract(const Duration(hours: 3));
      _foreground(tester);
      await tester.pump();
      expect(f.auth, isA<Locked>());
    });

    shellTest('no lock when the setting is off', (tester) async {
      final f = await pumpWithLifecycle(tester, lockOn: false);
      _background(tester);
      now = now.add(const Duration(minutes: 10));
      _foreground(tester);
      await tester.pumpAndSettle();
      expect(f.auth, isA<Ready>());
    });

    shellTest('a resume without a pause, and detached, change nothing', (
      tester,
    ) async {
      final f = await pumpWithLifecycle(tester);
      _foreground(tester);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.detached);
      await tester.pumpAndSettle();
      expect(f.auth, isA<Ready>());
    });

    shellTest('only a ready app locks', (tester) async {
      final f = await pumpWithLifecycle(tester);
      f.container.read(authStateProvider.notifier).signOut();
      await tester.pumpAndSettle();
      _background(tester);
      now = now.add(const Duration(minutes: 10));
      _foreground(tester);
      await tester.pumpAndSettle();
      expect(f.auth, isA<SignedOut>());
    });

    shellTest('the default clock is the real time', (tester) async {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(c.read(lockClockProvider)().isUtc, isFalse);
    });
  });
}

class _Broken extends MemoryKeyStore {
  @override
  Future<List<int>?> read(String name) => throw StateError('down');

  @override
  Future<void> write(String name, List<int> value) => throw StateError('down');
}
