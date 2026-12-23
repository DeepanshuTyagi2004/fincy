import 'package:fincy/app/user_name.dart';
import 'package:fincy/features/profile/profile_frame.dart';
import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy/app/fincy_config.dart';
import 'package:fincy/app/import_controller.dart';
import 'package:fincy/app/key_store.dart';
import 'package:fincy/app/onboarding_flag.dart';
import 'package:fincy/features/auth/sign_in_service.dart';
import 'package:fincy/features/splits/url_opener.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy/features/profile/profile_providers.dart';
import 'package:fincy/features/splits/pending_people.dart';
import 'package:fincy/features/splits/split_snapshot.dart';
import 'package:fincy/features/premium/paywall_page.dart';
import 'package:fincy/widgets/list_row.dart';
import 'package:flutter/foundation.dart';
import 'package:fincy/widgets/fincy_toggle.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
import '../../support/flow_harness.dart' show FakeSignIn;
import '../../support/memory_key_store.dart';
import '../../support/profile_harness.dart';
import '../../support/shell_harness.dart';

Future<void> _seedPending(KeyStore keys) async {
  await PendingStore(keys, 'u1').write(
    const PendingState(
      members: [PendingMember(id: 'p-1', name: 'Kabir', phone: '1')],
    ),
  );
  await SplitSnapshotStore(keys, 'u1').write(
    const SplitSnapshot(meId: 'u1', groups: [], people: [], groupMembers: {}),
  );
}

final _lockSwitch = find.descendant(
  of: find.widgetWithText(SwitchRow, 'App lock'),
  matching: find.byType(FincyToggle),
);

const _failed = 'That did not work. Try again.';

void main() {
  group('settings', () {
    shellTest('theme choice is kept and the lock row shows', (tester) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      final keys = MemoryKeyStore();
      await rig.pump(tester, engine, location: '/settings', keys: keys);
      await see(tester, find.text('App lock'));
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 2000));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      expect(containerOf(tester).read(themeChoiceProvider), ThemeChoice.dark);
      expect(String.fromCharCodes(keys.values['theme_choice']!), 'dark');
    });

    shellTest('app lock toggles through the interface', (tester) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      final lock = FakeAppLock();
      await rig.pump(
        tester,
        engine,
        location: '/settings',
        overrides: [appLockSettingsProvider.overrideWithValue(lock)],
      );
      await see(tester, _lockSwitch);
      final toggle = _lockSwitch;
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(lock.on, isTrue);
      expect(tester.widget<FincyToggle>(toggle).value, isTrue);
    });

    shellTest('app lock failure says so and keeps the switch', (tester) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await rig.pump(
        tester,
        engine,
        location: '/settings',
        overrides: [
          appLockSettingsProvider.overrideWithValue(FakeAppLock(fail: true)),
        ],
      );
      await see(tester, _lockSwitch);
      await tester.tap(_lockSwitch);
      await tester.pumpAndSettle();
      expect(find.text(_failed), findsOneWidget);
      expect(tester.widget<FincyToggle>(_lockSwitch).value, isFalse);
    });

    shellTest('theme save failure is shown', (tester) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await rig.pump(
        tester,
        engine,
        location: '/settings',
        keys: _ThrowingKeys(),
      );
      await tester.tap(find.text('Light'));
      await tester.pumpAndSettle();
      expect(find.text(_failed), findsOneWidget);
    });

    shellTest('rows open their sections', (tester) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await rig.pump(tester, engine, location: '/settings');
      for (final (row, title) in [
        ('Notifications', 'Choose what Fincy puts'),
        ('Data and privacy', 'stay on this phone'),
        ('Categories', 'Groceries'),
        ('Re-read messages', 'Fincy re-reads all your messages'),
        ('Import statement', 'not kept or sent'),
        ('Export data', 'Export is on Premium'),
        ('Plan', 'You are on the Free plan.'),
        ('Sign out', 'Sign out?'),
        ('Delete account', 'Delete your account?'),
      ]) {
        final tile = find.widgetWithText(ListRow, row);
        await see(tester, tile);
        await tester.tap(tile);
        await settleReal(tester);
        expect(find.textContaining(title), findsWidgets, reason: row);
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
      }
    });

    shellTest('iPhone has Import statement but no Re-read messages', (
      tester,
    ) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await rig.pump(
        tester,
        engine,
        location: '/settings',
        overrides: [platformProvider.overrideWithValue(TargetPlatform.iOS)],
      );
      expect(find.widgetWithText(ListRow, 'Re-read messages'), findsNothing);
      final row = find.widgetWithText(ListRow, 'Import statement');
      await see(tester, row);
      await tester.tap(row);
      await settleReal(tester);
      expect(find.text('Choose PDF'), findsOneWidget);
    });

    for (final (platform, says) in [
      (
        TargetPlatform.android,
        'brings back only the payments Fincy finds in your messages. Payments '
            'you added by hand or imported from a bank statement do not come '
            'back.',
      ),
      (
        TargetPlatform.iOS,
        'does not bring back your payments, including ones you added by hand '
            'or imported from a bank statement.',
      ),
    ]) {
      shellTest('sign-out says what does not come back (${platform.name})', (
        tester,
      ) async {
        final rig = ProfileRig(FakeApi());
        final engine = await openEngine(tester);
        await rig.pump(
          tester,
          engine,
          location: '/settings/signout',
          overrides: [platformProvider.overrideWithValue(platform)],
        );
        expect(find.textContaining(says), findsOneWidget);
      });
    }

    shellTest('fits 320 dp at 200% text in both themes', (tester) async {
      for (final dark in [true, false]) {
        // A fresh tree: the last run's scroll offset is not kept.
        await tester.pumpWidget(const SizedBox());
        final rig = ProfileRig(FakeApi());
        final engine = await openEngine(tester);
        await rig.pump(
          tester,
          engine,
          location: '/settings',
          size: const Size(320, 568),
          textScale: 2,
          dark: dark,
          overrides: [
            appLockSettingsProvider.overrideWithValue(FakeAppLock(on: true)),
            appVersionProvider.overrideWithValue('1.0.0'),
          ],
        );
        await see(tester, find.text('Hide amounts on Home'));
        await see(tester, find.text('Terms'));
        await see(tester, find.text('Delete account'));
        expect(tester.takeException(), isNull);
      }
    });
  });

  group('sections', () {
    shellTest('privacy: no category-vote switch until votes are built', (
      tester,
    ) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await rig.pump(tester, engine, location: '/settings/privacy');
      expect(find.textContaining('stay on this phone'), findsOneWidget);
      expect(find.byType(FincyToggle), findsNothing);
      expect(find.text('Share category votes'), findsNothing);
    });

    shellTest('categories link to the rules', (tester) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await rig.pump(tester, engine, location: '/settings/categories');
      await tapText(tester, 'Categories and rules');
      expect(find.text('0 rules'), findsOneWidget);
    });

    shellTest('plan: free upgrades through the paywall route', (tester) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await rig.pump(tester, engine, location: '/settings/plan');
      await tester.tap(find.text('Upgrade to Premium'));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(PaywallPage), findsOneWidget);
    });

    shellTest('plan: premium has no upgrade button', (tester) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await rig.pump(
        tester,
        engine,
        location: '/settings/plan',
        overrides: [
          entitlementProvider.overrideWithValue(
            const Entitlement(premium: true),
          ),
        ],
      );
      expect(find.text('You have Premium.'), findsOneWidget);
      expect(find.text('Upgrade to Premium'), findsNothing);
    });

    shellTest('Settings shows the Premium plan pill', (tester) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await rig.pump(
        tester,
        engine,
        location: '/settings',
        overrides: [
          entitlementProvider.overrideWithValue(
            const Entitlement(premium: true),
          ),
        ],
      );
      await see(tester, find.text('Premium'));
      expect(find.text('Premium'), findsOneWidget);
      expect(find.text('Free'), findsNothing);
    });

    shellTest('an unknown section is not found', (tester) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await rig.pump(tester, engine, location: '/settings/nothing');
      expect(find.text('Page not found'), findsOneWidget);
    });
  });

  group('sign out', () {
    Future<ProfileRig> open(WidgetTester tester, {KeyStore? keys}) async {
      final rig = ProfileRig(FakeApi());
      rig.api.on('POST', '/v1/auth/logout', (_) => const FakeReply(204));
      rig.api.on('POST', '/v1/auth/logout-all', (_) => const FakeReply(204));
      final engine = await openEngine(tester);
      await rig.pump(tester, engine, location: '/settings', keys: keys);
      await tapText(tester, 'Sign out');
      return rig;
    }

    shellTest('signs this device out', (tester) async {
      final rig = await open(tester);
      await tester.tap(find.widgetWithText(InkWell, 'Sign out'));
      await tester.pumpAndSettle();
      expect(rig.api.count('POST', '/v1/auth/logout'), 1);
      expect(rig.api.count('POST', '/v1/auth/logout-all'), 0);
      expect(containerOf(tester).read(authStateProvider), isA<SignedOut>());
    });

    shellTest('warns that the data leaves this phone, then wipes it all', (
      tester,
    ) async {
      final keys = MemoryKeyStore();
      await markOnboarded(keys);
      await _seedPending(keys);
      final signIn = FakeSignIn();
      final rig = ProfileRig(FakeApi());
      rig.api.on('POST', '/v1/auth/logout', (_) => const FakeReply(204));
      final engine = await openEngine(tester, messages: sampleMessages);
      await rig.pump(
        tester,
        engine,
        location: '/settings',
        keys: keys,
        overrides: [signInServiceProvider.overrideWithValue(signIn)],
      );
      await tapText(tester, 'Sign out');
      expect(
        find.textContaining('removes your Fincy data from this phone'),
        findsOneWidget,
      );
      expect(
        (await tester.runAsync(() => engine.watchLedger().first) as List),
        isNotEmpty,
      );
      await tester.tap(find.widgetWithText(InkWell, 'Sign out'));
      await tester.pumpAndSettle();
      await settleReal(tester);
      expect(
        (await tester.runAsync(() => engine.watchLedger().first) as List),
        isEmpty,
      );
      expect(await readOnboarded(keys), isFalse);
      expect((await PendingStore(keys, 'u1').read()).members, isEmpty);
      expect(await SplitSnapshotStore(keys, 'u1').read(), isNull);
      expect(signIn.signOuts, greaterThan(0));
      expect(containerOf(tester).read(authStateProvider), isA<SignedOut>());
    });

    shellTest('a wipe that fails leaves the user signed in', (tester) async {
      final rig = ProfileRig(FakeApi());
      rig.api.on('POST', '/v1/auth/logout', (_) => const FakeReply(204));
      final engine = await openEngine(tester, messages: sampleMessages);
      await rig.pump(tester, engine, location: '/settings');
      await tapText(tester, 'Sign out');
      await tester.runAsync(() => engine.close());
      await tester.tap(find.widgetWithText(InkWell, 'Sign out'));
      await settleReal(tester);
      expect(find.text(_failed), findsOneWidget);
      expect(rig.api.count('POST', '/v1/auth/logout'), 0);
      expect(containerOf(tester).read(authStateProvider), isA<Ready>());
    });

    shellTest('an explicit sign-out wipes pending people', (tester) async {
      final keys = MemoryKeyStore();
      await _seedPending(keys);
      keys.values['pending_settle'] = [1, 2];
      keys.values[savedUserNameKey] = 'Asha Rao'.codeUnits;
      await open(tester, keys: keys);
      await tester.tap(find.widgetWithText(InkWell, 'Sign out'));
      await tester.pumpAndSettle();
      await settleReal(tester);
      expect((await PendingStore(keys, 'u1').read()).members, isEmpty);
      expect(await SplitSnapshotStore(keys, 'u1').read(), isNull);
      expect(keys.values['pending_settle'], isEmpty);
      expect(keys.values[savedUserNameKey], isEmpty);
    });

    shellTest('signs out of all devices, then this one', (tester) async {
      final rig = await open(tester);
      await tapText(tester, 'Sign out of all devices');
      await tester.pumpAndSettle();
      expect(rig.api.count('POST', '/v1/auth/logout-all'), 1);
      expect(rig.api.count('POST', '/v1/auth/logout'), 1);
      expect(rig.api.requests.first.authorization, 'Bearer old');
      expect(containerOf(tester).read(authStateProvider), isA<SignedOut>());
    });

    shellTest('all devices failing leaves the user signed in', (tester) async {
      final rig = await open(tester);
      rig.api.on('POST', '/v1/auth/logout-all', (_) => const FakeReply(500));
      await tapText(tester, 'Sign out of all devices');
      await tester.pumpAndSettle();
      expect(find.text(_failed), findsOneWidget);
      expect(rig.api.count('POST', '/v1/auth/logout'), 0);
      expect(containerOf(tester).read(authStateProvider), isA<Ready>());
      // The buttons work again (once the message, which covers them, is gone).
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      rig.api.on('POST', '/v1/auth/logout-all', (_) => const FakeReply(204));
      await tapText(tester, 'Sign out of all devices');
      await tester.pumpAndSettle();
      expect(containerOf(tester).read(authStateProvider), isA<SignedOut>());
    });

    shellTest('actions sit at the foot of the screen', (tester) async {
      await open(tester);
      final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
      expect(
        tester.getBottomLeft(find.text('Cancel')).dy,
        greaterThan(screen.height * .8),
      );
    });

    shellTest('cancel goes back', (tester) async {
      await open(tester);
      await tapText(tester, 'Cancel');
      await tester.pumpAndSettle();
      expect(find.text('Settings'), findsOneWidget);
    });
  });

  group('delete account', () {
    Future<(ProfileRig, FakeReauth, FincyEngine)> open(
      WidgetTester tester, {
      bool reauthFails = false,
      bool closeEngine = false,
      KeyStore? keys,
    }) async {
      final rig = ProfileRig(FakeApi());
      rig.api.on('DELETE', '/v1/me', (_) => const FakeReply(204));
      rig.api.on('POST', '/v1/auth/logout', (_) => const FakeReply(204));
      final engine = await openEngine(tester, messages: sampleMessages);
      final reauth = FakeReauth(fail: reauthFails);
      await rig.pump(
        tester,
        engine,
        location: '/settings/delete',
        reauth: reauth,
        keys: keys,
      );
      return (rig, reauth, engine);
    }

    Future<int> ledgerSize(WidgetTester tester, FincyEngine engine) async =>
        (await tester.runAsync(() => engine.watchLedger().first) as List)
            .length;

    shellTest('deletes on the server, then wipes the phone', (tester) async {
      final (rig, reauth, engine) = await open(tester);
      expect(await ledgerSize(tester, engine), greaterThan(0));
      await tester.tap(find.text('Verify and delete'));
      await tester.pumpAndSettle();
      expect(reauth.calls, 1);
      final delete = rig.api.requests.firstWhere((r) => r.method == 'DELETE');
      expect(delete.body, {'recentIdToken': 'fresh-token'});
      expect(await ledgerSize(tester, engine), 0);
      expect(containerOf(tester).read(authStateProvider), isA<SignedOut>());
    });

    shellTest('deleting the account wipes pending people too', (tester) async {
      final keys = MemoryKeyStore();
      await _seedPending(keys);
      await open(tester, keys: keys);
      await tester.tap(find.text('Verify and delete'));
      await tester.pumpAndSettle();
      await settleReal(tester);
      expect((await PendingStore(keys, 'u1').read()).members, isEmpty);
      expect(await SplitSnapshotStore(keys, 'u1').read(), isNull);
    });

    for (final ios in [false, true]) {
      shellTest('a store subscription is warned about (iOS: $ios)', (
        tester,
      ) async {
        final opened = <Uri>[];
        final rig = ProfileRig(FakeApi());
        final engine = await openEngine(tester);
        await rig.pump(
          tester,
          engine,
          location: '/settings/delete',
          overrides: [
            platformProvider.overrideWithValue(
              ios ? TargetPlatform.iOS : TargetPlatform.android,
            ),
            entitlementProvider.overrideWithValue(
              const Entitlement(premium: true, source: 'store'),
            ),
            urlOpenerProvider.overrideWithValue((uri) async {
              opened.add(uri);
              return true;
            }),
          ],
        );
        expect(
          find.textContaining(
            ios ? 'does not cancel it' : 'cancels its renewal on Google Play',
          ),
          findsOneWidget,
        );
        final manage = find.text('Manage subscription');
        expect(manage, ios ? findsOneWidget : findsNothing);
        if (ios) {
          await tester.ensureVisible(manage);
          await tester.tap(manage);
          await tester.pumpAndSettle();
          expect(opened.single.host, 'apps.apple.com');
        }
      });
    }

    shellTest('no warning for Free, a referral or a comp Premium', (
      tester,
    ) async {
      for (final e in [
        Entitlement.free,
        const Entitlement(premium: true, source: 'referral'),
        const Entitlement(premium: true, source: 'comp'),
      ]) {
        final rig = ProfileRig(FakeApi());
        final engine = await openEngine(tester);
        await rig.pump(
          tester,
          engine,
          location: '/settings/delete',
          overrides: [entitlementProvider.overrideWithValue(e)],
        );
        expect(find.textContaining('Premium subscription'), findsNothing);
      }
    });

    shellTest('no fresh sign-in: nothing is deleted', (tester) async {
      final (rig, _, engine) = await open(tester, reauthFails: true);
      final before = await ledgerSize(tester, engine);
      await tester.tap(find.text('Verify and delete'));
      await tester.pumpAndSettle();
      expect(find.text(_failed), findsOneWidget);
      expect(rig.api.count('DELETE', '/v1/me'), 0);
      expect(await ledgerSize(tester, engine), before);
      expect(containerOf(tester).read(authStateProvider), isA<Ready>());
    });

    shellTest('server refuses: the ledger stays', (tester) async {
      final (rig, _, engine) = await open(tester);
      rig.api.on('DELETE', '/v1/me', (_) => const FakeReply(403));
      final before = await ledgerSize(tester, engine);
      await tester.tap(find.text('Verify and delete'));
      await tester.pumpAndSettle();
      expect(find.text(_failed), findsOneWidget);
      expect(await ledgerSize(tester, engine), before);
      expect(containerOf(tester).read(authStateProvider), isA<Ready>());
    });

    shellTest('a wipe failure tells the user, then signs out', (tester) async {
      final (_, _, engine) = await open(tester);
      await tester.runAsync(() => engine.close());
      await tester.tap(find.text('Verify and delete'));
      await tester.pumpAndSettle();
      expect(find.text('Account deleted'), findsWidgets);
      expect(find.textContaining('Clear storage'), findsOneWidget);
      expect(find.text(_failed), findsNothing);
      expect(containerOf(tester).read(authStateProvider), isA<Ready>());
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(containerOf(tester).read(authStateProvider), isA<SignedOut>());
    });

    shellTest('iPhone: a wipe failure names no Android screen', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final (_, _, engine) = await open(tester);
      await tester.runAsync(() => engine.close());
      await tester.tap(find.text('Verify and delete'));
      await tester.pumpAndSettle();
      expect(find.textContaining('from your iPhone'), findsOneWidget);
      expect(find.textContaining('Clear storage'), findsNothing);
      debugDefaultTargetPlatformOverride = null;
    });
  });
}

class _ThrowingKeys implements KeyStore {
  @override
  Future<List<int>?> read(String name) async => null;

  @override
  Future<void> write(String name, List<int> value) async =>
      throw StateError('keychain');
}
