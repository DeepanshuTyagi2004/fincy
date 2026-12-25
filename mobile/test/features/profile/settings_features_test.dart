import 'dart:async';

import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy/app/fincy_config.dart';
import 'package:fincy/app/gmail/gmail_sync.dart';
import 'package:fincy/app/import_controller.dart';
import 'package:fincy/app/notification_ingest.dart';
import 'package:fincy/app/mask_amounts.dart';
import 'package:fincy/app/premium/purchase_controller.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/inbox/inbox_store.dart';
import 'package:fincy/features/premium/paywall_page.dart';
import 'package:fincy/features/premium/terms_page.dart';
import 'package:fincy/features/inbox/notice_prefs.dart';
import 'package:fincy/features/profile/ledger_csv.dart';
import 'package:fincy/features/profile/profile_frame.dart';
import 'package:fincy/features/profile/settings_pages.dart';
import 'package:fincy/features/splits/url_opener.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy/widgets/fincy_toggle.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../../support/entries.dart';
import '../../support/fake_api.dart';
import '../../support/memory_key_store.dart';
import '../../support/premium_support.dart';
import '../../support/profile_harness.dart';
import '../../support/shell_harness.dart';

/// A purchase controller whose restore ends in a chosen state.
class _Restore extends PurchaseController {
  _Restore(this.result, [this.hold, this.awaiting = const {}]);

  final PurchaseProgress result;
  final Completer<void>? hold;
  final Set<PremiumPlan> awaiting;

  @override
  Future<void> restore() async {
    state = state.copyWith(progress: PurchaseProgress.pending);
    await hold?.future;
    state = state.copyWith(progress: result, awaiting: awaiting);
  }
}

class _Import extends ImportController {
  _Import(this.initial);

  final ImportStatus initial;
  int starts = 0;

  @override
  ImportStatus build() => initial;

  /// Moves to this status when started, like a run that begins.
  ImportStatus? onStart;

  @override
  Future<void> start() async {
    starts++;
    if (onStart != null) state = onStart!;
  }

  int rereads = 0;

  @override
  Future<void> rereadAll() async {
    rereads++;
    if (onStart != null) state = onStart!;
  }
}

class _Access extends NotificationAccess {
  int syncs = 0;

  @override
  Future<void> sync() async => syncs++;
}

class _Gmail extends GmailSync {
  _Gmail(super.ref);

  int rescans = 0;

  @override
  Future<void> rescan() async => rescans++;
}

final _premium = entitlementProvider.overrideWithValue(
  const Entitlement(premium: true),
);

Future<void> _open(
  WidgetTester tester,
  String location, {
  List<Override> overrides = const [],
  MemoryKeyStore? keys,
  Size size = const Size(390, 844),
  double textScale = 1,
  bool dark = true,
}) async {
  final rig = ProfileRig(FakeApi());
  final engine = await openEngine(tester);
  await rig.pump(
    tester,
    engine,
    location: location,
    overrides: overrides,
    keys: keys,
    size: size,
    textScale: textScale,
    dark: dark,
  );
}

void main() {
  group('hide amounts', () {
    shellTest('the switch is saved and read back', (tester) async {
      final keys = MemoryKeyStore();
      await _open(tester, '/settings/appearance', keys: keys);
      final row = find.widgetWithText(SwitchRow, 'Hide amounts on Home');
      final toggle = find.descendant(
        of: row,
        matching: find.byType(FincyToggle),
      );
      expect(tester.widget<FincyToggle>(toggle).value, isFalse);
      await tester.tap(toggle);
      await settleReal(tester);
      expect(tester.widget<FincyToggle>(toggle).value, isTrue);
      expect(String.fromCharCodes(keys.values['mask_amounts']!), 'on');
      expect(containerOf(tester).read(maskAmountsProvider), isTrue);
    });

    test('a stored value, and an unreadable store, load', () async {
      final keys = MemoryKeyStore()..values['mask_amounts'] = 'on'.codeUnits;
      final c = ProviderContainer(
        overrides: [keyStoreProvider.overrideWithValue(keys)],
      );
      addTearDown(c.dispose);
      c.read(maskAmountsProvider);
      await Future<void>.delayed(Duration.zero);
      expect(c.read(maskAmountsProvider), isTrue);

      final bad = ProviderContainer();
      addTearDown(bad.dispose);
      bad.read(maskAmountsProvider);
      await Future<void>.delayed(Duration.zero);
      expect(bad.read(maskAmountsProvider), isFalse);
    });
  });

  group('plan', () {
    Future<List<Uri>> openPlan(
      WidgetTester tester, {
      TargetPlatform platform = TargetPlatform.android,
      bool opens = true,
      bool throws = false,
      PurchaseProgress? restore,
      Completer<void>? hold,
      Set<PremiumPlan> awaiting = const {},
      bool premium = false,
    }) async {
      final opened = <Uri>[];
      await _open(
        tester,
        '/settings/plan',
        overrides: [
          platformProvider.overrideWithValue(platform),
          urlOpenerProvider.overrideWithValue((uri) async {
            opened.add(uri);
            if (throws) throw StateError('no app');
            return opens;
          }),
          if (restore != null)
            purchaseControllerProvider.overrideWith(
              () => _Restore(restore, hold, awaiting),
            ),
          if (premium)
            entitlementProvider.overrideWithValue(
              const Entitlement(premium: true, source: 'store'),
            ),
        ],
      );
      // The actions sit under the comparison table.
      // A Premium page is read from the top; the rest taps what is below.
      if (!premium) await see(tester, find.text('Restore purchases'));
      return opened;
    }

    shellTest('manage opens the Play page with the product', (tester) async {
      final opened = await openPlan(tester);
      await tester.tap(find.text('Manage subscription'));
      await settleReal(tester);
      expect(opened.single.toString(), playSubscriptionsUrl('premium_yearly'));
      expect(
        opened.single.toString(),
        'https://play.google.com/store/account/subscriptions'
        '?sku=premium_yearly&package=com.fincy.fincy',
      );
      expect(find.text('Could not open the store page.'), findsNothing);
    });

    shellTest('manage opens the App Store page on iPhone', (tester) async {
      final opened = await openPlan(tester, platform: TargetPlatform.iOS);
      await tester.tap(find.text('Manage subscription'));
      await settleReal(tester);
      expect(
        opened.single.toString(),
        'https://apps.apple.com/account/subscriptions',
      );
    });

    shellTest('manage that cannot open says so', (tester) async {
      await openPlan(tester, opens: false);
      await tester.tap(find.text('Manage subscription'));
      await settleReal(tester);
      expect(find.text('Could not open the store page.'), findsOneWidget);
    });

    shellTest('manage that throws says so', (tester) async {
      await openPlan(tester, throws: true);
      await tester.tap(find.text('Manage subscription'));
      await settleReal(tester);
      expect(find.text('Could not open the store page.'), findsOneWidget);
    });

    shellTest('restore that finds an unpaid purchase says so', (tester) async {
      await openPlan(
        tester,
        restore: PurchaseProgress.idle,
        awaiting: {PremiumPlan.yearly},
      );
      await tester.tap(find.text('Restore purchases'));
      await settleReal(tester);
      expect(
        find.text('Your payment is waiting for confirmation.'),
        findsOneWidget,
      );
    });

    shellTest('restore shows busy, then the result', (tester) async {
      final hold = Completer<void>();
      await openPlan(tester, restore: PurchaseProgress.success, hold: hold);
      await tester.tap(find.text('Restore purchases'));
      await tester.pump();
      expect(find.text('Restoring…'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      // A second tap while busy does nothing.
      await tester.tap(find.text('Restoring…'));
      hold.complete();
      await settleReal(tester);
      expect(find.text('Premium restored.'), findsOneWidget);
      expect(find.text('Restore purchases'), findsOneWidget);
    });

    for (final (progress, message) in [
      (PurchaseProgress.error, 'Could not restore. Try again.'),
      (PurchaseProgress.accountLinkMissing, 'Could not restore. Try again.'),
      (
        PurchaseProgress.owned,
        'That purchase belongs to another Fincy account.',
      ),
      (PurchaseProgress.idle, 'No purchases found for this store account.'),
      (
        PurchaseProgress.offline,
        'No internet. Connect to the internet and try again.',
      ),
    ]) {
      shellTest('restore ends as ${progress.name}', (tester) async {
        await openPlan(tester, restore: progress);
        await tester.tap(find.text('Restore purchases'));
        await settleReal(tester);
        expect(find.text(message), findsOneWidget);
      });
    }

    shellTest('restore through the real controller finds nothing', (
      tester,
    ) async {
      final store = FakeStore();
      await _open(
        tester,
        '/settings/plan',
        overrides: [storeServiceProvider.overrideWithValue(store)],
      );
      await tapText(tester, 'Restore purchases');
      await settleReal(tester);
      expect(store.restores, 1);
      expect(
        find.text('No purchases found for this store account.'),
        findsOneWidget,
      );
    });

    shellTest('Premium has no Upgrade button', (tester) async {
      await openPlan(tester, premium: true);
      expect(find.text('Upgrade to Premium'), findsNothing);
      expect(find.text('You have Premium.'), findsOneWidget);
    });

    shellTest('Upgrade is pinned under the rows at 320 dp, 2x text', (
      tester,
    ) async {
      for (final dark in [true, false]) {
        await _open(
          tester,
          '/settings/plan',
          size: const Size(320, 568),
          textScale: 2,
          dark: dark,
        );
        final upgrade = tester.getRect(
          find.widgetWithText(FincyButton, 'Upgrade to Premium'),
        );
        expect(upgrade.bottom, lessThanOrEqualTo(568));
        await see(tester, find.text('Restore purchases'));
        expect(
          tester.getRect(find.text('Restore purchases')).bottom,
          lessThanOrEqualTo(upgrade.top),
        );
      }
    });
  });

  group('about', () {
    shellTest('licences, links and the failed link', (tester) async {
      final opened = <Uri>[];
      var ok = true;
      await _open(
        tester,
        '/settings/about',
        overrides: [
          urlOpenerProvider.overrideWithValue((uri) async {
            opened.add(uri);
            return ok;
          }),
        ],
      );
      await see(tester, find.text('Privacy policy'));
      await tester.tap(find.text('Privacy policy'));
      await settleReal(tester);
      expect(opened.map((u) => u.toString()), [FincyConfig.privacyUrl]);
      expect(find.text('Could not open the link.'), findsNothing);
      ok = false;
      await tester.tap(find.text('Privacy policy'));
      await tester.pump();
      expect(find.text('Could not open the link.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open-source licences'));
      await tester.pumpAndSettle();
      expect(find.byType(LicensePage), findsOneWidget);
    });

    shellTest('Terms opens the in-app Terms page', (tester) async {
      await _open(tester, '/settings/about');
      await see(tester, find.text('Terms'));
      await tester.tap(find.text('Terms'));
      await settleReal(tester);
      expect(find.byType(TermsPage), findsOneWidget);
    });

    shellTest('a throwing opener shows the failed link', (tester) async {
      await _open(
        tester,
        '/settings/about',
        overrides: [
          urlOpenerProvider.overrideWithValue(
            (_) async => throw StateError('x'),
          ),
        ],
      );
      await see(tester, find.text('Privacy policy'));
      await tester.tap(find.text('Privacy policy'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Could not open the link.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
    });

    test('the build carries no version unless it is defined', () {
      expect(FincyConfig.appVersion, isEmpty);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(c.read(appVersionProvider), isEmpty);
    });

    shellTest('no version row without a version', (tester) async {
      await _open(tester, '/settings/about');
      await see(tester, find.text('Privacy policy'));
      expect(find.textContaining('Version'), findsNothing);
    });

    shellTest('a version shows its row and on the licence page', (
      tester,
    ) async {
      await _open(
        tester,
        '/settings/about',
        overrides: [appVersionProvider.overrideWithValue('1.2.3')],
      );
      await see(tester, find.textContaining('Version 1.2.3'));
      await see(tester, find.text('Open-source licences'));
      await tester.tap(find.text('Open-source licences'));
      await tester.pumpAndSettle();
      expect(find.byType(LicensePage), findsOneWidget);
      expect(find.text('1.2.3'), findsWidgets);
    });
  });

  group('notifications', () {
    shellTest('switches are saved and filter the inbox', (tester) async {
      final keys = MemoryKeyStore();
      await _open(tester, '/settings/notifications', keys: keys);
      expect(find.byType(FincyToggle), findsNWidgets(3));
      await tester.tap(
        find.descendant(
          of: find.widgetWithText(SwitchRow, 'Payments'),
          matching: find.byType(FincyToggle),
        ),
      );
      await settleReal(tester);
      expect(String.fromCharCodes(keys.values['notice_kinds_off']!), 'payment');
      final c = containerOf(tester);
      final inbox = c.read(inboxProvider.notifier);
      final at = DateTime.utc(2026, 12, 9);
      inbox.add(kind: InboxKind.payment, at: at, title: 'b', body: 'b');
      inbox.add(kind: InboxKind.split, at: at, title: 's', body: 's');
      expect(c.read(inboxProvider).map((i) => i.kind), [InboxKind.split]);
      // Turning it back on lets it in again.
      await tester.tap(
        find.descendant(
          of: find.widgetWithText(SwitchRow, 'Payments'),
          matching: find.byType(FincyToggle),
        ),
      );
      await settleReal(tester);
      expect(String.fromCharCodes(keys.values['notice_kinds_off']!), '');
      inbox.add(kind: InboxKind.payment, at: at, title: 'b', body: 'b');
      expect(c.read(inboxProvider), hasLength(2));
    });

    test('stored choices load; an unreadable store keeps all on', () async {
      final keys = MemoryKeyStore()
        ..values['notice_kinds_off'] = 'payment,security'.codeUnits;
      final c = ProviderContainer(
        overrides: [keyStoreProvider.overrideWithValue(keys)],
      );
      addTearDown(c.dispose);
      c.read(noticePrefsProvider);
      await Future<void>.delayed(Duration.zero);
      expect(c.read(noticePrefsProvider), {
        InboxKind.budget,
        InboxKind.split,
        InboxKind.pattern,
      });

      final bad = ProviderContainer();
      addTearDown(bad.dispose);
      bad.read(noticePrefsProvider);
      await Future<void>.delayed(Duration.zero);
      expect(bad.read(noticePrefsProvider), InboxKind.values.toSet());
    });

    shellTest('fits 320 dp at 2x text in both themes', (tester) async {
      for (final dark in [true, false]) {
        await _open(
          tester,
          '/settings/notifications',
          size: const Size(320, 568),
          textScale: 2,
          dark: dark,
        );
        await see(tester, find.text('Your patterns'));
      }
    });
  });

  group('import', () {
    const progress = ImportProgress(
      scanned: 120,
      admitted: 10,
      parsed: 9,
      duplicates: 0,
      rejected: 0,
      unknown: 0,
      nonFinancial: 0,
      done: false,
    );
    late _Access access;
    _Gmail? gmail;
    Future<_Import> openImport(
      WidgetTester tester,
      ImportStatus status, {
      Size size = const Size(390, 844),
      double textScale = 1,
      bool dark = true,
    }) async {
      final fake = _Import(status);
      access = _Access();
      gmail = null;
      await _open(
        tester,
        '/settings/import',
        overrides: [
          importControllerProvider.overrideWith(() => fake),
          notificationAccessProvider.overrideWith(() => access),
          gmailSyncProvider.overrideWith((ref) => gmail = _Gmail(ref)),
        ],
        size: size,
        textScale: textScale,
        dark: dark,
      );
      return fake;
    }

    for (final (status, title, detail) in <(ImportStatus, String, String?)>[
      (const ImportIdle(), 'Tap Read again to check all your messages.', null),
      (const ImportDone(progress), 'Reading finished', 'Checked 120 messages'),
      (const ImportFailed('x'), 'Reading stopped', 'Something went wrong'),
      (
        const ImportPermissionMissing(),
        'SMS access is off',
        'Fincy cannot read',
      ),
    ]) {
      shellTest('shows ${status.runtimeType}', (tester) async {
        final fake = await openImport(tester, status);
        expect(find.text(title), findsOneWidget);
        if (detail != null) expect(find.textContaining(detail), findsOneWidget);
        await tester.tap(find.text('Read again'));
        await tester.pump();
        expect(fake.rereads, 1);
        expect(fake.starts, 0);
      });
    }

    shellTest('starting shows busy feedback and disables the button', (
      tester,
    ) async {
      final fake = await openImport(tester, const ImportIdle());
      fake.onStart = const ImportRunning(progress);
      await tester.tap(find.text('Read again'));
      await tester.pump();
      expect(find.text('Reading your messages'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Importing…'), findsOneWidget);
      await tester.tap(find.text('Importing…'));
      await tester.pump();
      expect(fake.rereads, 1);
    });

    shellTest('the button re-reads everything and says so', (tester) async {
      final fake = await openImport(tester, const ImportIdle());
      await tester.tap(find.text('Read again'));
      await tester.pump();
      await tester.pump();
      expect(fake.rereads, 1);
      expect(access.syncs, 1);
      expect(gmail!.rescans, 1);
      expect(find.textContaining('Re-reading all messages'), findsOne);
    });

    shellTest('a rescan shows its title and a busy, disabled button', (
      tester,
    ) async {
      final fake = await openImport(tester, const ImportIdle());
      fake.onStart = const ImportRescanning(progress);
      await tester.tap(find.text('Read again'));
      await tester.pump();
      expect(find.text('Reading your past SMS again'), findsOneWidget);
      expect(find.textContaining('Checked 120 messages'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.text('Importing…'));
      await tester.pump();
      expect(fake.rereads, 1);
    });

    shellTest('iPhone has no button and says why', (tester) async {
      await openImport(tester, const ImportUnsupported());
      expect(find.textContaining('no SMS inbox'), findsOneWidget);
      expect(find.text('Read again'), findsNothing);
    });

    shellTest('fits 320 dp at 2x text in both themes', (tester) async {
      for (final dark in [true, false]) {
        await openImport(
          tester,
          const ImportDone(progress),
          size: const Size(320, 568),
          textScale: 2,
          dark: dark,
        );
        final button = tester.getRect(find.byType(FincyButton));
        expect(button.bottom, lessThanOrEqualTo(568));
        expect(tester.takeException(), isNull);
      }
    });
  });

  group('export', () {
    for (final plan in [Entitlement.free, Entitlement.unconfirmedFree]) {
      shellTest('is locked on ${plan.unconfirmed ? 'unconfirmed' : 'Free'}', (
        tester,
      ) async {
        await _open(
          tester,
          '/settings/export',
          overrides: [
            entitlementProvider.overrideWithValue(plan),
            ledgerOf([entry()]),
          ],
        );
        expect(find.text('Export is on Premium'), findsOneWidget);
        expect(find.text('Export as CSV'), findsNothing);
        await tester.tap(find.text('Unlock with Premium'));
        await tester.pumpAndSettle();
        expect(find.byType(PaywallPage), findsOneWidget);
      });
    }

    shellTest('shares the CSV and shows busy feedback', (tester) async {
      final shared = <String>[];
      final hold = Completer<void>();
      await _open(
        tester,
        '/settings/export',
        overrides: [
          _premium,
          ledgerOf([entry(), entry(id: 2, paise: 100)]),
          csvSharerProvider.overrideWithValue((csv) async {
            shared.add(csv);
            await hold.future;
          }),
        ],
      );
      expect(find.text('2 transactions'), findsOneWidget);
      await tester.tap(find.text('Export as CSV'));
      await tester.pump();
      expect(find.text('Preparing…'), findsOneWidget);
      hold.complete();
      await settleReal(tester);
      expect(shared.single, startsWith('\uFEFF${ledgerCsvHeader.join(',')}'));
      expect(shared.single, contains('486.00'));
      expect(find.text('Export as CSV'), findsOneWidget);
      expect(find.text('Could not export. Try again.'), findsNothing);
    });

    shellTest('a custom category exports by its name', (tester) async {
      final shared = <String>[];
      final engine = await openEngine(tester);
      final made = (await tester.runAsync(
        () => engine.createCategory(
          name: 'Puppy things',
          icon: 'pets',
          colorIndex: 0,
        ),
      ))!;
      await pumpApp(
        tester,
        engine,
        initialLocation: '/settings/export',
        overrides: [
          _premium,
          ledgerOf([entry(category: made.id)]),
          csvSharerProvider.overrideWithValue((csv) async => shared.add(csv)),
        ],
      );
      await tester.tap(find.text('Export as CSV'));
      await settleReal(tester);
      expect(shared.single, contains(',Puppy things,'));
      expect(shared.single, isNot(contains(made.id)));
    });

    shellTest('a failed share is shown inline and can be retried', (
      tester,
    ) async {
      var fail = true;
      await _open(
        tester,
        '/settings/export',
        overrides: [
          _premium,
          ledgerOf([entry()]),
          csvSharerProvider.overrideWithValue((csv) async {
            if (fail) throw StateError('no share sheet');
          }),
        ],
      );
      expect(find.text('1 transaction'), findsOneWidget);
      await tester.tap(find.text('Export as CSV'));
      await settleReal(tester);
      expect(find.text('Could not export. Try again.'), findsOneWidget);
      fail = false;
      await tester.tap(find.text('Export as CSV'));
      await settleReal(tester);
      expect(find.text('Could not export. Try again.'), findsNothing);
    });

    shellTest('an empty ledger cannot be exported', (tester) async {
      await _open(
        tester,
        '/settings/export',
        overrides: [_premium, ledgerOf([])],
      );
      expect(find.text('No transactions to export'), findsOneWidget);
      expect(
        tester.widget<FincyButton>(find.byType(FincyButton)).onPressed,
        isNull,
      );
    });

    shellTest('fits 320 dp at 2x text in both themes', (tester) async {
      for (final dark in [true, false]) {
        await _open(
          tester,
          '/settings/export',
          overrides: [
            _premium,
            ledgerOf([entry()]),
          ],
          size: const Size(320, 568),
          textScale: 2,
          dark: dark,
        );
        expect(
          tester.getRect(find.byType(FincyButton)).bottom,
          lessThanOrEqualTo(568),
        );
      }
    });
  });
}
