import 'package:fincy/features/banks/supported_banks_page.dart';
import 'dart:async';

import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy/features/profile/profile_providers.dart';
import 'package:fincy/features/profile/ledger_insights.dart';
import 'package:fincy/features/profile/profile_page.dart';
import 'package:fincy/l10n/gen/app_localizations.dart';
import 'package:fincy/widgets/states.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/entries.dart';
import '../../support/fake_api.dart';
import '../../support/profile_harness.dart';
import '../../support/pump_fincy.dart';
import '../../support/shell_harness.dart';
import '../../support/list_search_checks.dart';

Future<ProfileRig> _rig() async => ProfileRig(FakeApi());

const _shops = [
  'Alpha',
  'Bravo',
  'Charlie',
  'Delta',
  'Echo',
  'Foxtrot',
  'Golf',
  'Hotel',
];

void main() {
  group('profile', () {
    shellTest('shows the user, banks, personality and numbers', (tester) async {
      final rig = await _rig();
      final engine = await openEngine(tester);
      await rig.pump(
        tester,
        engine,
        overrides: [
          ledgerOf([
            entry(
              id: 1,
              paise: 100000,
              direction: Direction.credit,
              at: DateTime.utc(2026, 11, 1),
            ),
            for (var i = 0; i < 5; i++)
              entry(id: 2 + i, paise: 10000, at: DateTime.utc(2026, 11, 2 + i)),
          ]),
          entitlementProvider.overrideWithValue(
            const Entitlement(premium: true),
          ),
        ],
      );
      expect(find.text('Aarav Sharma'), findsOneWidget);
      expect(find.text('+91 ••••• •3210'), findsOneWidget);
      expect(find.text('Steady saver'), findsOneWidget);
      expect(find.text('Premium'), findsOneWidget);
      expect(find.textContaining('Saved 50%'), findsOneWidget);
      expect(find.textContaining('6 payments'), findsOneWidget);
      expect(find.text('1 account'), findsOneWidget);
    });

    shellTest('new user: no income, free plan, two banks', (tester) async {
      final rig = await _rig();
      rig.user = userJson();
      final engine = await openEngine(tester);
      await rig.pump(
        tester,
        engine,
        overrides: [
          ledgerOf([
            entry(id: 1, bank: 'HDFC', last4: '1'),
            entry(id: 2, bank: 'SBI', last4: null),
          ]),
        ],
      );
      expect(find.text('Getting started'), findsOneWidget);
      expect(find.text('Free'), findsOneWidget);
      expect(find.textContaining('Saved'), findsNothing);
      expect(find.text('2 accounts'), findsOneWidget);
    });

    shellTest('the account block waits, then says Can\'t reach Fincy', (
      tester,
    ) async {
      final rig = await _rig();
      final gate = Completer<void>();
      rig.api.gate = gate.future;
      rig.api.on('GET', '/v1/me', (_) => const FakeReply(500));
      final engine = await openEngine(tester);
      await rig.pump(tester, engine);
      expect(find.byType(ErrorState), findsNothing);
      expect(find.text('Aarav Sharma'), findsNothing);
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text("Can't reach Fincy"), findsOneWidget);
      rig.api.on('GET', '/v1/me', (_) => FakeReply(200, rig.user));
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Aarav Sharma'), findsOneWidget);
    });

    shellTest('rows open their pages and edit opens the form', (tester) async {
      final rig = await _rig();
      final engine = await openEngine(tester);
      await rig.pump(
        tester,
        engine,
        overrides: [
          ledgerOf(const []),
          entitlementProvider.overrideWithValue(
            const Entitlement(premium: true),
          ),
        ],
      );
      await tester.tap(find.byTooltip('Edit profile'));
      await tester.pumpAndSettle();
      expect(find.text('Email (optional)'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tapText(tester, 'Your year');
      expect(find.text('Set a budget first'), findsOneWidget);
    });

    shellTest('fits 320 dp at 200% text, light theme', (tester) async {
      final rig = await _rig();
      final engine = await openEngine(tester);
      await rig.pump(
        tester,
        engine,
        size: const Size(320, 568),
        textScale: 2,
        dark: false,
        overrides: [
          ledgerOf([entry(id: 1), entry(id: 2, bank: 'SBI')]),
        ],
      );
      expect(find.text('Aarav Sharma'), findsOneWidget);
      await see(tester, find.text('Help and what is new'));
    });
  });

  group('edit profile', () {
    Future<ProfileRig> open(WidgetTester tester, {String? email}) async {
      final rig = await _rig();
      rig.user = userJson(email: email);
      final engine = await openEngine(tester);
      await rig.pump(tester, engine);
      await tester.tap(find.byTooltip('Edit profile'));
      await tester.pumpAndSettle();
      return rig;
    }

    shellTest('saves name and email, then goes back', (tester) async {
      final rig = await open(tester);
      rig.api.on('PATCH', '/v1/me', (r) {
        rig.user = userJson(name: 'Aarav S');
        return FakeReply(200, rig.user);
      });
      await tester.enterText(find.byType(TextField).first, '  Aarav S ');
      await tester.enterText(find.byType(TextField).last, 'a@b.in');
      await tapText(tester, 'Save');
      final patch = rig.api.requests.firstWhere((r) => r.method == 'PATCH');
      expect(patch.body, {'name': 'Aarav S', 'email': 'a@b.in'});
      expect(find.text('Save'), findsNothing);
    });

    shellTest('no email: saving sends no email at all, never an empty one', (
      tester,
    ) async {
      final rig = await open(tester);
      rig.api.on('PATCH', '/v1/me', (_) => FakeReply(200, rig.user));
      await tester.enterText(find.byType(TextField).first, 'Aarav S');
      await tapText(tester, 'Save');
      final patch = rig.api.requests.firstWhere((r) => r.method == 'PATCH');
      expect(patch.body, {'name': 'Aarav S'});
    });

    shellTest('emptying the email sends null to clear it', (tester) async {
      final rig = await open(tester, email: 'a@b.in');
      rig.api.on('PATCH', '/v1/me', (_) => FakeReply(200, rig.user));
      await tester.enterText(find.byType(TextField).last, '');
      await tapText(tester, 'Save');
      final patch = rig.api.requests.firstWhere((r) => r.method == 'PATCH');
      expect(patch.body, {'name': 'Aarav Sharma', 'email': null});
    });

    shellTest('empty name and a bad email are refused before sending', (
      tester,
    ) async {
      final rig = await open(tester);
      await tester.enterText(find.byType(TextField).first, '  ');
      await tester.enterText(find.byType(TextField).last, 'nope');
      await tapText(tester, 'Save');
      expect(find.text('Enter your name'), findsOneWidget);
      const emailError = 'Enter an email like name@example.com, without spaces';
      expect(find.text(emailError), findsOneWidget);
      // What the server refuses is refused here, with a way to fix it.
      await tester.enterText(find.byType(TextField).first, 'Aarav');
      for (final bad in ['asha@gmail', 'asha rao@gmail.com']) {
        await tester.enterText(find.byType(TextField).last, bad);
        await tapText(tester, 'Save');
        expect(find.text(emailError), findsOneWidget, reason: bad);
      }
      expect(rig.api.count('PATCH', '/v1/me'), 0);
    });

    shellTest('a failed save keeps the form and says so', (tester) async {
      final rig = await open(tester);
      rig.api.on('PATCH', '/v1/me', (_) => const FakeReply(500));
      await tapText(tester, 'Save');
      expect(find.text('That did not work. Try again.'), findsOneWidget);
      expect(find.byType(TextField), findsWidgets);
      // Shown right above the pinned Save, never as a snackbar over it.
      expect(find.byType(SnackBar), findsNothing);
      final error = tester.getRect(find.text('That did not work. Try again.'));
      expect(
        error.bottom,
        lessThanOrEqualTo(tester.getRect(find.text('Save')).top),
      );
    });
  });

  group('lists', () {
    shellTest('banks from the ledger, and empty', (tester) async {
      final rig = await _rig();
      final engine = await openEngine(tester);
      await rig.pump(
        tester,
        engine,
        location: '/banks',
        overrides: [
          ledgerOf([
            entry(id: 1),
            entry(id: 2),
            entry(id: 3, bank: 'SBI', last4: null),
          ]),
        ],
      );
      expect(find.text('HDFC ••4521'), findsOneWidget);
      expect(find.text('2 payments'), findsOneWidget);
      expect(find.text('SBI'), findsOneWidget);
      expect(find.text('1 payment'), findsOneWidget);
    });

    shellTest('banks empty', (tester) async {
      final rig = await _rig();
      final engine = await openEngine(tester);
      await rig.pump(
        tester,
        engine,
        location: '/banks',
        overrides: [ledgerOf(const [])],
      );
      expect(find.text('No accounts yet'), findsOneWidget);
      expect(find.text('Add a bank statement'), findsOneWidget);
      await tester.tap(find.text('Supported banks'));
      await tester.pumpAndSettle();
      expect(find.byType(SupportedBanksPage), findsOneWidget);
    });

    shellTest('Profile does not offer UPI IDs yet', (tester) async {
      final rig = await _rig();
      final engine = await openEngine(tester);
      await rig.pump(tester, engine, location: '/profile');
      expect(find.text('Supported banks', skipOffstage: false), findsOneWidget);
      expect(find.text('My UPI IDs', skipOffstage: false), findsNothing);
    });

    shellTest('UPI IDs says it cannot list them yet', (tester) async {
      final rig = await _rig();
      final engine = await openEngine(tester);
      await rig.pump(tester, engine, location: '/upi');
      expect(find.text('No UPI IDs yet'), findsOneWidget);
    });

    shellTest('language marks the saved one and saves a new one', (
      tester,
    ) async {
      final rig = await _rig();
      final engine = await openEngine(tester);
      await rig.pump(tester, engine, location: '/language');
      expect(find.bySemanticsLabel('English, selected'), findsOneWidget);
      rig.api.on('PATCH', '/v1/me', (r) {
        rig.user = userJson(language: 'hi');
        return FakeReply(200, rig.user);
      });
      await tester.tap(find.text('हिन्दी'));
      await tester.pumpAndSettle();
      expect(rig.api.requests.last.body, {'language': 'hi'});
      expect(
        find.bySemanticsLabel('Hindi, selected'),
        findsOneWidget,
        skip: false,
      );
      rig.api.on('PATCH', '/v1/me', (_) => const FakeReply(500));
      await tester.tap(find.text('தமிழ்'));
      await tester.pumpAndSettle();
      expect(find.text('That did not work. Try again.'), findsOneWidget);
    });

    shellTest('invite shows the code, copies it, counts joins', (tester) async {
      final rig = await _rig();
      rig.api.on(
        'GET',
        '/v1/referrals/me',
        (_) => const FakeReply(200, {
          'code': 'AARAV7',
          'joined': 2,
          'freeMonthsEarned': 1,
        }),
      );
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final engine = await openEngine(tester);
      await rig.pump(tester, engine, location: '/invite');
      expect(find.text('AARAV7'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('2 friends joined'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('2 friends joined'), findsOneWidget);
      expect(find.text('30 days earned'), findsOneWidget);
      await tester.ensureVisible(find.text('Copy code'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Copy code'));
      await tester.pumpAndSettle();
      expect(copied, 'AARAV7');
      expect(find.text('Code copied'), findsOneWidget);
    });

    shellTest('invite error retries', (tester) async {
      final rig = await _rig();
      rig.api.on('GET', '/v1/referrals/me', (_) => const FakeReply(500));
      final engine = await openEngine(tester);
      await rig.pump(tester, engine, location: '/invite');
      expect(find.byType(ErrorState), findsOneWidget);
      rig.api.on(
        'GET',
        '/v1/referrals/me',
        (_) => const FakeReply(200, {
          'code': 'X1',
          'joined': 0,
          'freeMonthsEarned': 0,
        }),
      );
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('No one has joined yet'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('No one has joined yet'), findsOneWidget);
    });

    shellTest('help opens a page for a question', (tester) async {
      final rig = await _rig();
      final engine = await openEngine(tester);
      await rig.pump(tester, engine, location: '/help');
      expect(find.text('New look'), findsOneWidget);
      await tapText(tester, 'Adding cash');
      expect(find.textContaining('enter the amount'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      // No answer is open on the list itself.
      expect(find.textContaining('kept on our server'), findsNothing);
      await tapText(tester, 'Privacy');
      expect(find.textContaining('stay on this phone'), findsOneWidget);
      expect(find.textContaining('kept on our server'), findsOneWidget);
      // The other questions lead on from there.
      await tapText(tester, 'How are splits counted?');
      expect(find.textContaining('stay on this phone'), findsNothing);
      expect(find.textContaining('counts once'), findsOneWidget);
      await tapText(tester, 'Why does Fincy need SMS access?');
      expect(find.textContaining('most payments'), findsOneWidget);
      await tapText(tester, 'See your banks');
      expect(find.byType(SupportedBanksPage), findsOneWidget);
    });

    shellTest('iPhone help promises no SMS reading', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final rig = await _rig();
      final engine = await openEngine(tester);
      await rig.pump(tester, engine, location: '/help');
      expect(find.textContaining('SMS'), findsNothing);
      expect(
        find.bySemanticsLabel('How does Fincy see my payments?'),
        findsOneWidget,
      );
      await tapText(tester, 'Messages');
      expect(find.textContaining('link Gmail'), findsOneWidget);
      debugDefaultTargetPlatformOverride = null;
    });
  });

  shellTest('back from a page opened first goes home', (tester) async {
    final rig = await _rig();
    final engine = await openEngine(tester);
    await rig.pump(tester, engine);
    await tester.tap(find.byType(BackButton));
    await settleReal(tester);
    expect(find.byType(BackButton), findsNothing);
  });

  testWidgets('every personality has a label', (tester) async {
    late AppLocalizations l10n;
    await pumpFincy(
      tester,
      Builder(
        builder: (context) {
          l10n = AppLocalizations.of(context);
          return const SizedBox();
        },
      ),
    );
    final labels = {
      for (final p in MoneyPersonality.values) personalityLabel(l10n, p),
    };
    expect(labels.length, MoneyPersonality.values.length);
  });

  shellTest('the next user on the device never sees the last one', (
    tester,
  ) async {
    final rig = await _rig();
    rig.user = userJson(name: 'Aarav Sharma', email: 'aarav@x.in');
    rig.api.on(
      'GET',
      '/v1/referrals/me',
      (_) => FakeReply(200, {
        'code': rig.user['name'] == 'Aarav Sharma' ? 'AARAV7' : 'MEERA3',
        'joined': 0,
        'freeMonthsEarned': 0,
      }),
    );
    rig.api.on('POST', '/v1/auth/logout', (_) => const FakeReply(204));
    final engine = await openEngine(tester);
    await rig.pump(tester, engine, overrides: [ledgerOf(const [])]);
    final c = containerOf(tester);
    expect(find.text('Aarav Sharma'), findsOneWidget);
    expect(
      (await tester.runAsync(() => c.read(referralProvider.future)))!.code,
      'AARAV7',
    );

    await tester.runAsync(c.read(accountActionsProvider).signOut);
    await tester.pumpAndSettle();
    expect(find.text('Aarav Sharma'), findsNothing);
    expect(c.read(profileProvider), isA<AsyncError<UserProfile>>());

    rig.user = userJson(name: 'Meera Rao', orbHue: 'rose');
    c.read(authStateProvider.notifier).ready();
    await settleReal(tester);
    expect(find.text('Meera Rao'), findsOneWidget);
    expect(find.text('Aarav Sharma'), findsNothing);
    expect(find.text('aarav@x.in'), findsNothing);
    expect(
      (await tester.runAsync(() => c.read(referralProvider.future)))!.code,
      'MEERA3',
    );
  });

  group('layout', () {
    for (final dark in [true, false]) {
      for (final loc in [
        '/profile',
        '/profile/edit',
        '/banks',
        '/year',
        '/milestones',
        '/rules',
        '/invite',
        '/upi',
        '/language',
        '/help',
      ]) {
        shellTest('$loc fits 320x568 at 200% text, dark $dark', (tester) async {
          final rig = await _rig();
          rig.api.on(
            'GET',
            '/v1/referrals/me',
            (_) => const FakeReply(200, {
              'code': 'AARAV7',
              'joined': 2,
              'freeMonthsEarned': 2,
            }),
          );
          final engine = await openEngine(tester);
          await tester.runAsync(() => engine.setBudget(monthlyPaise: 5000000));
          await rig.pump(
            tester,
            engine,
            location: loc,
            size: const Size(320, 568),
            textScale: 2,
            dark: dark,
            overrides: [
              ledgerOf([
                entry(id: 1, at: DateTime.utc(2026, 11, 3)),
                entry(id: 2, bank: 'SBI', at: DateTime.utc(2026, 12, 3)),
              ]),
            ],
          );
          expect(tester.takeException(), isNull);
        });
      }
    }

    shellTest('edit: Save stays pinned below the fields', (tester) async {
      final rig = await _rig();
      final engine = await openEngine(tester);
      await rig.pump(tester, engine, location: '/profile/edit');
      final save = tester.getRect(find.text('Save'));
      final email = tester.getRect(find.byType(TextField).last);
      expect(save.top, greaterThan(email.bottom));
      expect(save.bottom, lessThan(844));
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -500));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.text('Save')), save);
    });
  });

  group('search', () {
    for (final count in [8, 2]) {
      shellTest('$count accounts: searched from 8 on', (tester) async {
        final rig = await _rig();
        final engine = await openEngine(tester);
        await rig.pump(
          tester,
          engine,
          location: '/banks',
          overrides: [
            ledgerOf([
              for (var i = 0; i < count; i++)
                entry(id: i + 1, bank: _shops[i], last4: null),
            ]),
          ],
        );
        if (count < 8) {
          expect(find.byKey(const ValueKey('list-search')), findsNothing);
          return;
        }
        await expectSearches(
          tester,
          'bravo',
          kept: find.text('Bravo'),
          gone: find.text('Alpha'),
        );
      });

      shellTest('$count rules: searched from 8 on', (tester) async {
        final rig = await _rig();
        final engine = await openEngine(tester);
        await tester.runAsync(() async {
          for (var i = 0; i < count; i++) {
            await engine.upsertRule(_shops[i], i == 1 ? 'food' : 'groceries');
          }
        });
        await rig.pump(
          tester,
          engine,
          location: '/rules',
          size: const Size(390, 2400),
        );
        if (count < 8) {
          expect(find.byKey(const ValueKey('list-search')), findsNothing);
          return;
        }
        // The group with no match goes with its rules.
        await searchList(tester, 'food');
        expect(find.text('Bravo'), findsOneWidget);
        expect(find.text('Alpha'), findsNothing);
        await searchList(tester, '');
        await expectSearches(
          tester,
          'bravo',
          kept: find.text('Bravo'),
          gone: find.text('Alpha'),
        );
      });
    }
  });
}
