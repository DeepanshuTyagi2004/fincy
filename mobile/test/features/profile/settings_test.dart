import 'dart:io';

import 'package:fincy/app/user_name.dart';
import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy/app/fincy_config.dart';
import 'package:fincy/app/import_controller.dart';
import 'package:fincy/app/key_store.dart';
import 'package:fincy/app/onboarding_flag.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/features/auth/sign_in_page.dart';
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
import 'package:fincy/widgets/confirm_dialog.dart';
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

final _lockButton = find.byKey(const ValueKey('app-lock-toggle'));

/// A button of the dialog that is open.
Finder _inDialog(String label) =>
    find.descendant(of: find.byType(SilkDialog), matching: find.text(label));

Future<void> _tapDialog(WidgetTester tester, String label) async {
  await tester.ensureVisible(_inDialog(label));
  await tester.pumpAndSettle();
  await tester.tap(_inDialog(label));
  await tester.pumpAndSettle();
}

/// The delete page's button, then the last confirmation in the dialog.
Future<void> _confirmDelete(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('delete-account')));
  await tester.pumpAndSettle();
  await tester.ensureVisible(_inDialog('Verify and delete'));
  await tester.pumpAndSettle();
  await tester.tap(_inDialog('Verify and delete'));
  await tester.pumpAndSettle();
}

class _NoLock extends FakeAppLock {
  @override
  bool get available => false;
}

const _failed = 'That did not work. Try again.';

void main() {
  group('settings', () {
    shellTest('theme choice is kept and the lock row shows', (tester) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      final keys = MemoryKeyStore();
      await rig.pump(tester, engine, location: '/settings', keys: keys);
      await see(tester, find.text('App lock'));
      expect(find.text('App lock'), findsOneWidget);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 2000));
      await tester.pumpAndSettle();
      await tapText(tester, 'Appearance');
      await tester.tap(find.byKey(const ValueKey('theme-ink')));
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
        location: '/settings/security',
        overrides: [appLockSettingsProvider.overrideWithValue(lock)],
      );
      await tester.tap(_lockButton);
      await tester.pumpAndSettle();
      expect(lock.on, isTrue);
      expect(find.text('Turn lock off'), findsOneWidget);
      await tester.tap(_lockButton);
      await tester.pumpAndSettle();
      expect(lock.on, isFalse);
    });

    shellTest('app lock failure says so and keeps the switch', (tester) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await rig.pump(
        tester,
        engine,
        location: '/settings/security',
        overrides: [
          appLockSettingsProvider.overrideWithValue(FakeAppLock(fail: true)),
        ],
      );
      await tester.tap(_lockButton);
      await tester.pumpAndSettle();
      expect(find.text(_failed), findsOneWidget);
      expect(find.text('Turn lock on'), findsOneWidget);
    });

    for (final (key, on) in [
      ('theme-auto', ThemeChoice.auto),
      ('theme-system', ThemeChoice.system),
    ]) {
      shellTest('$key switched off keeps the look on screen', (tester) async {
        final rig = ProfileRig(FakeApi());
        final engine = await openEngine(tester);
        await rig.pump(tester, engine, location: '/settings/appearance');
        Future<ThemeChoice> tapRow() async {
          await tester.tap(find.byKey(ValueKey(key)));
          await settleReal(tester);
          return containerOf(tester).read(themeChoiceProvider);
        }

        // One of the two papers, held by name.
        final held = isIn([ThemeChoice.dark, ThemeChoice.light]);
        // Matching the phone starts on; following the time starts off.
        if (on == ThemeChoice.system) expect(await tapRow(), held);
        expect(await tapRow(), on);
        expect(await tapRow(), held);
      });
    }

    for (final (choice, label) in [
      (ThemeChoice.dark, 'Dark'),
      (ThemeChoice.light, 'Light'),
      (ThemeChoice.auto, 'Auto'),
    ]) {
      shellTest('Settings names the $label theme', (tester) async {
        final rig = ProfileRig(FakeApi());
        final engine = await openEngine(tester);
        await rig.pump(tester, engine, location: '/settings');
        await tester.runAsync(
          () => containerOf(
            tester,
          ).read(themeChoiceProvider.notifier).set(choice),
        );
        await settleReal(tester);
        await see(tester, find.text(label));
        expect(find.text(label), findsOneWidget);
      });
    }

    shellTest('a phone that cannot lock says so', (tester) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await rig.pump(
        tester,
        engine,
        location: '/settings/security',
        overrides: [appLockSettingsProvider.overrideWithValue(_NoLock())],
      );
      expect(find.text('This phone cannot lock Fincy'), findsOneWidget);
    });

    shellTest('plan: past the three free splits, the limit is five', (
      tester,
    ) async {
      final rig = ProfileRig(FakeApi());
      rig.api.on(
        'GET',
        '/v1/splits/allowance',
        (_) => const FakeReply(200, {'step': 'wait', 'splitsToday': 4}),
      );
      final engine = await openEngine(tester);
      await rig.pump(tester, engine, location: '/settings/plan');
      expect(find.text('4 of 5'), findsOneWidget);
    });

    shellTest('theme save failure is shown', (tester) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await rig.pump(
        tester,
        engine,
        location: '/settings/appearance',
        keys: _ThrowingKeys(),
      );
      await tester.tap(find.byKey(const ValueKey('theme-paper')));
      await tester.pumpAndSettle();
      expect(find.text(_failed), findsOneWidget);
    });

    shellTest('rows open their sections', (tester) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await rig.pump(tester, engine, location: '/settings');
      for (final (row, title) in [
        ('Appearance', 'Match the phone'),
        ('Payment alerts', 'Know the moment you pay'),
        ('Notifications', 'Choose what Fincy puts'),
        ('Data and privacy', 'stay on this phone'),
        ('Categories', 'Groceries'),
        ('Messages, statements, export', 'Fincy re-reads all your messages'),
        ('Plan', 'You are on the Free plan.'),
        ('About', 'Open-source licences'),
        ('Delete account', 'This cannot be undone'),
      ]) {
        final tile = find.widgetWithText(ListRow, row);
        await see(tester, tile);
        await tester.tap(tile);
        await settleReal(tester);
        expect(find.textContaining(title), findsWidgets, reason: row);
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
      }
      // The data page leads on to the statement import and the export.
      for (final (row, title) in [
        ('Import statement', 'not kept or sent'),
        ('Export data', 'Export is on Premium'),
      ]) {
        await tapText(tester, 'Messages, statements, export');
        await see(tester, find.widgetWithText(ListRow, row));
        await tester.tap(find.widgetWithText(ListRow, row));
        await settleReal(tester);
        expect(find.textContaining(title), findsWidgets, reason: row);
        await tester.tap(find.byType(BackButton).last);
        await tester.pumpAndSettle();
        await tester.tap(find.byType(BackButton).last);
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
      expect(find.text('Messages, statements, export'), findsNothing);
      await tapText(tester, 'Statements and export');
      expect(find.text('Read again'), findsNothing);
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
          location: '/settings',
          overrides: [platformProvider.overrideWithValue(platform)],
        );
        await tapText(tester, 'Sign out');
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
        await see(tester, find.text('Appearance'));
        await see(tester, find.text('About'));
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
      await _tapDialog(tester, 'Sign out');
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
        find.textContaining('our Fincy data on this phone'),
        findsOneWidget,
      );
      expect(
        (await tester.runAsync(() => engine.watchLedger().first) as List),
        isNotEmpty,
      );
      await _tapDialog(tester, 'Sign out');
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
      await _tapDialog(tester, 'Sign out');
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
      await _tapDialog(tester, 'Sign out');
      await settleReal(tester);
      expect((await PendingStore(keys, 'u1').read()).members, isEmpty);
      expect(await SplitSnapshotStore(keys, 'u1').read(), isNull);
      expect(keys.values['pending_settle'], isEmpty);
      expect(keys.values[savedUserNameKey], isEmpty);
    });

    Future<void> everywhere(WidgetTester tester) async {
      await tester.ensureVisible(find.byKey(const ValueKey('sign-out-all')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('sign-out-all')));
      await tester.pumpAndSettle();
      // Asked once more, with what it removes from this phone.
      expect(
        find.textContaining('our Fincy data on this phone'),
        findsOneWidget,
      );
      await _tapDialog(tester, 'Sign out of all devices');
    }

    shellTest('signs out of all devices, then this one', (tester) async {
      final rig = await open(tester);
      await everywhere(tester);
      expect(rig.api.count('POST', '/v1/auth/logout-all'), 1);
      expect(rig.api.count('POST', '/v1/auth/logout'), 1);
      expect(rig.api.requests.first.authorization, 'Bearer old');
      expect(containerOf(tester).read(authStateProvider), isA<SignedOut>());
    });

    shellTest('all devices failing leaves the user signed in', (tester) async {
      final rig = await open(tester);
      rig.api.on('POST', '/v1/auth/logout-all', (_) => const FakeReply(500));
      await everywhere(tester);
      expect(find.text(_failed), findsOneWidget);
      expect(rig.api.count('POST', '/v1/auth/logout'), 0);
      expect(containerOf(tester).read(authStateProvider), isA<Ready>());
      // It can be tried again (once the message is gone).
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      rig.api.on('POST', '/v1/auth/logout-all', (_) => const FakeReply(204));
      await tapText(tester, 'Sign out');
      await everywhere(tester);
      expect(containerOf(tester).read(authStateProvider), isA<SignedOut>());
    });

    shellTest('backing out at the second question signs nothing out', (
      tester,
    ) async {
      final rig = await open(tester);
      await tester.ensureVisible(find.byKey(const ValueKey('sign-out-all')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('sign-out-all')));
      await tester.pumpAndSettle();
      await _tapDialog(tester, 'Stay signed in');
      expect(find.byType(SilkDialog), findsNothing);
      expect(rig.api.count('POST', '/v1/auth/logout-all'), 0);
      expect(containerOf(tester).read(authStateProvider), isA<Ready>());
    });

    shellTest('staying signed in calls nothing', (tester) async {
      final rig = await open(tester);
      await _tapDialog(tester, 'Stay signed in');
      expect(find.byType(SilkDialog), findsNothing);
      expect(rig.api.count('POST', '/v1/auth/logout'), 0);
      expect(containerOf(tester).read(authStateProvider), isA<Ready>());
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

    shellTest('actions sit at the foot of the screen', (tester) async {
      await open(tester);
      final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
      expect(
        tester.getBottomLeft(find.text('Cancel')).dy,
        greaterThan(screen.height * .8),
      );
    });

    shellTest('deletes on the server, then wipes the phone', (tester) async {
      final (rig, reauth, engine) = await open(tester);
      expect(await ledgerSize(tester, engine), greaterThan(0));
      // Keeping the account deletes nothing and asks for no sign-in.
      await tester.tap(find.byKey(const ValueKey('delete-account')));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Nothing. This cannot be undone'),
        findsOneWidget,
      );
      await _tapDialog(tester, 'Keep it');
      expect(reauth.calls, 0);
      expect(rig.api.count('DELETE', '/v1/me'), 0);
      await _confirmDelete(tester);
      expect(reauth.calls, 1);
      final delete = rig.api.requests.firstWhere((r) => r.method == 'DELETE');
      expect(delete.body, {'recentIdToken': 'fresh-token'});
      expect(await ledgerSize(tester, engine), 0);
      expect(containerOf(tester).read(authStateProvider), isA<SignedOut>());
      // The farewell, and the way back to the start.
      expect(find.text('Go well.'), findsOneWidget);
      expect(
        find.text('Friends still see the splits you shared with them.'),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.text('Create a new account'),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create a new account'));
      await tester.pumpAndSettle();
      expect(find.byType(SignInPage), findsOneWidget);
    });

    shellTest('deleting the account wipes pending people too', (tester) async {
      final keys = MemoryKeyStore();
      await _seedPending(keys);
      await open(tester, keys: keys);
      await _confirmDelete(tester);
      await settleReal(tester);
      expect((await PendingStore(keys, 'u1').read()).members, isEmpty);
      expect(await SplitSnapshotStore(keys, 'u1').read(), isNull);
      final start = find.text('Back to the start');
      await tester.scrollUntilVisible(
        start,
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(start);
      await tester.pumpAndSettle();
      expect(find.byType(SignInPage), findsOneWidget);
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
          await tester.pumpAndSettle();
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

    for (final kept in [false, true]) {
      shellTest('a refused session wipes the phone and claims no deletion '
          '(wipe fails: $kept)', (tester) async {
        final (rig, _, engine) = await open(tester);
        rig.api.on(
          'DELETE',
          '/v1/me',
          (_) => const FakeReply(401, {'error': 'unauthorized'}),
        );
        rig.api.on(
          'POST',
          '/v1/auth/refresh',
          (_) => const FakeReply(401, {'error': 'invalid_refresh'}),
        );
        if (kept) await tester.runAsync(engine.close);
        await _confirmDelete(tester);
        await settleReal(tester);
        expect(containerOf(tester).read(authStateProvider), isA<SignedOut>());
        expect(find.text('Go well.'), findsNothing);
        expect(find.text('Signed out.'), findsOneWidget);
        expect(
          find.textContaining(
            kept
                ? 'could not clear this phone'
                : 'The data on this phone is removed.',
          ),
          findsOneWidget,
        );
        if (!kept) expect(await ledgerSize(tester, engine), 0);
        expect(find.text('Create a new account'), findsNothing);
      });
    }

    shellTest('iPhone: the unconfirmed farewell names no Android screen', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await ProfileRig(FakeApi()).pump(
        tester,
        engine,
        location: Routes.accountDeletedAs('unconfirmedDataKept'),
        overrides: [platformProvider.overrideWithValue(TargetPlatform.iOS)],
      );
      expect(find.textContaining('from your iPhone'), findsOneWidget);
      expect(find.textContaining('Clear storage'), findsNothing);
    });

    shellTest('no answer from the server wipes nothing', (tester) async {
      final (rig, _, engine) = await open(tester);
      final before = await ledgerSize(tester, engine);
      rig.api.on('DELETE', '/v1/me', (_) => throw const SocketException('off'));
      await _confirmDelete(tester);
      expect(await ledgerSize(tester, engine), before);
      expect(containerOf(tester).read(authStateProvider), isA<Ready>());
    });

    shellTest('no fresh sign-in: nothing is deleted', (tester) async {
      final (rig, _, engine) = await open(tester, reauthFails: true);
      final before = await ledgerSize(tester, engine);
      await _confirmDelete(tester);
      expect(find.text(_failed), findsOneWidget);
      expect(rig.api.count('DELETE', '/v1/me'), 0);
      expect(await ledgerSize(tester, engine), before);
      expect(containerOf(tester).read(authStateProvider), isA<Ready>());
    });

    shellTest('server refuses: the ledger stays', (tester) async {
      final (rig, _, engine) = await open(tester);
      rig.api.on('DELETE', '/v1/me', (_) => const FakeReply(403));
      final before = await ledgerSize(tester, engine);
      await _confirmDelete(tester);
      expect(find.text(_failed), findsOneWidget);
      expect(await ledgerSize(tester, engine), before);
      expect(containerOf(tester).read(authStateProvider), isA<Ready>());
    });

    shellTest('a wipe failure tells the user, then signs out', (tester) async {
      final (_, _, engine) = await open(tester);
      await tester.runAsync(() => engine.close());
      await _confirmDelete(tester);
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
      await _confirmDelete(tester);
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
