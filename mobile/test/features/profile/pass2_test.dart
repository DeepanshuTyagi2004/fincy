import 'package:fincy/widgets/fincy_button.dart';
import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy/features/premium/paywall_page.dart';
import 'package:fincy/features/profile/ledger_insights.dart';
import 'package:fincy/features/profile/profile_strips.dart';
import 'package:fincy/features/profile/list_pages.dart';
import 'package:fincy/features/splits/share_text.dart';
import 'package:fincy/l10n/gen/app_localizations_en.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/entries.dart';
import '../../support/fake_api.dart';
import '../../support/profile_harness.dart';
import '../../support/shell_harness.dart';

final _l10n = AppLocalizationsEn();
final _december = DateTime.utc(2026, 12, 8);

final _premium = entitlementProvider.overrideWithValue(
  const Entitlement(premium: true),
);

/// Picks [category] in the open rule sheet and saves.
Future<void> _moveRule(WidgetTester tester, String category) async {
  Future<void> tap(Finder f) async {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  await tap(find.byKey(ValueKey('rule-tile-$category')));
  await tap(find.widgetWithText(FincyButton, 'Save rule').last);
}

void main() {
  group('mood line', () {
    final spent = [entry(id: 1, paise: 100000, at: DateTime.utc(2026, 12, 2))];
    String line(int budget, MoneyPersonality p, List<LedgerEntry> e) =>
        moodLine(
          _l10n,
          entries: e,
          budget: budget,
          now: _december,
          personality: p,
        );

    test('budget set: under and over this month', () {
      expect(
        line(500000, MoneyPersonality.balanced, spent),
        "Calm month. You're ₹4,000 under budget.",
      );
      expect(
        line(60000, MoneyPersonality.balanced, spent),
        "You're ₹400 over budget this month.",
      );
      expect(
        line(100000, MoneyPersonality.balanced, spent),
        "You've used your whole budget this month.",
      );
    });

    test('with no budget the line speaks of last month, which it rates', () {
      for (final p in MoneyPersonality.values) {
        if (p == MoneyPersonality.gettingStarted) continue;
        final said = line(0, p, spent).toLowerCase();
        expect(said, contains('last month'), reason: p.name);
        expect(said, isNot(contains('this month')), reason: p.name);
      }
    });

    test('only this IST month counts', () {
      final old = [entry(id: 1, paise: 100000, at: DateTime.utc(2026, 11, 2))];
      expect(monthSpend(old, _december), 0);
      final credit = [
        entry(
          id: 1,
          paise: 100000,
          direction: Direction.credit,
          at: DateTime.utc(2026, 12, 2),
        ),
      ];
      expect(monthSpend(credit, _december), 0);
    });

    test('no budget: one sentence per personality', () {
      final lines = {
        for (final p in MoneyPersonality.values) line(0, p, spent),
      };
      expect(lines, hasLength(MoneyPersonality.values.length));
    });
  });

  group('profile card and doors', () {
    shellTest('the card says the mood; the doors say what is behind them', (
      tester,
    ) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await tester.runAsync(() => engine.setBudget(monthlyPaise: 5000000));
      await rig.pump(
        tester,
        engine,
        overrides: [
          _premium,
          ledgerOf([entry(id: 1, paise: 10000, at: DateTime.utc(2026, 12, 2))]),
        ],
      );
      expect(find.byKey(const ValueKey('profile-mood')), findsOneWidget);
      expect(find.textContaining('1 payment'), findsOneWidget);
      await see(tester, find.text('Invite friends'));
      expect(find.text('1 account'), findsOneWidget);
      expect(find.textContaining('done'), findsOneWidget);
      expect(find.text('Money that cancels'), findsOneWidget);
    });

    shellTest('Your year opens from its row, Milestones from its tile', (
      tester,
    ) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await tester.runAsync(() => engine.setBudget(monthlyPaise: 5000000));
      await rig.pump(tester, engine);
      await tapText(tester, 'Milestones');
      expect(find.textContaining('done'), findsWidgets);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tapText(tester, 'Your year');
      expect(find.text('Your year is on Premium'), findsOneWidget);
      await tester.tap(find.text('Unlock with Premium'));
      await settleReal(tester);
      expect(find.byType(PaywallPage), findsOneWidget);
    });
  });

  group('rules cards', () {
    shellTest('learned from you or shared, edit and counts', (tester) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await tester.runAsync(() => engine.upsertRule('swiggy', 'food'));
      await rig.pump(tester, engine, location: '/rules');
      expect(
        find.bySemanticsLabel('Change category for Swiggy. Learned from you'),
        findsOneWidget,
      );
      expect(find.text('1 from you'), findsOneWidget);
      expect(find.textContaining('shared'), findsNothing);
      expect(find.text('What Fincy learned'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('rule-swiggy')));
      await tester.pumpAndSettle();
      expect(find.text('Move Swiggy to'), findsOneWidget);
      expect(find.text('Learned from you'), findsOneWidget);
      await _moveRule(tester, 'groceries');
      await settleReal(tester);
      final rules = (await tester.runAsync(engine.rules))!;
      expect(rules.single.category, 'groceries');
    });

    shellTest('closing the edit sheet changes nothing', (tester) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await tester.runAsync(() => engine.upsertRule('swiggy', 'food'));
      await rig.pump(tester, engine, location: '/rules');
      await tester.tap(find.byKey(const ValueKey('rule-swiggy')));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      final rules = (await tester.runAsync(engine.rules))!;
      expect(rules.single.category, 'food');
    });

    shellTest('a failed edit says so', (tester) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await tester.runAsync(() => engine.upsertRule('swiggy', 'food'));
      await rig.pump(tester, engine, location: '/rules');
      await tester.tap(find.byKey(const ValueKey('rule-swiggy')));
      await tester.pumpAndSettle();
      await tester.runAsync(engine.close);
      await _moveRule(tester, 'groceries');
      await tester.pumpAndSettle();
      expect(find.text('That did not work. Try again.'), findsOneWidget);
    });
  });

  group('invite, UPI, language', () {
    shellTest('Share invite hands the code to the share sheet', (tester) async {
      final rig = ProfileRig(FakeApi());
      rig.api.on(
        'GET',
        '/v1/referrals/me',
        (_) => const FakeReply(200, {
          'code': 'AARAV7',
          'joined': 0,
          'freeMonthsEarned': 0,
        }),
      );
      final engine = await openEngine(tester);
      final shared = <String>[];
      await rig.pump(
        tester,
        engine,
        location: '/invite',
        overrides: [
          inviteSharerProvider.overrideWithValue((t) async => shared.add(t)),
        ],
      );
      expect(find.text('30 days, for both of you'), findsOneWidget);
      await tester.tap(find.text('Share invite'));
      await tester.pumpAndSettle();
      expect(shared.single, contains('AARAV7'));
    });

    shellTest('UPI keeps the honest empty state with the prototype layout', (
      tester,
    ) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await rig.pump(tester, engine, location: '/upi');
      expect(find.text('No UPI IDs yet'), findsOneWidget);
      expect(find.textContaining('self-transfers'), findsOneWidget);
    });

    shellTest('language preview follows the saved language', (tester) async {
      final rig = ProfileRig(FakeApi());
      rig.user = userJson(language: 'hi');
      final engine = await openEngine(tester);
      await rig.pump(tester, engine, location: '/language');
      await tester.scrollUntilVisible(
        find.text('Preview'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('जानिए आपका पैसा कहाँ जाता है।'), findsOneWidget);
      expect(find.textContaining('खाना'), findsOneWidget);
    });

    shellTest('an unknown saved language previews English', (tester) async {
      final rig = ProfileRig(FakeApi());
      rig.user = userJson(language: 'xx');
      final engine = await openEngine(tester);
      await rig.pump(tester, engine, location: '/language');
      await see(tester, find.text('Preview'));
      expect(find.text('Know where your money goes.'), findsOneWidget);
    });

    test('every language has a preview', () {
      for (final l in appLanguages) {
        expect(l.tagline, isNotEmpty);
      }
    });
  });
}
