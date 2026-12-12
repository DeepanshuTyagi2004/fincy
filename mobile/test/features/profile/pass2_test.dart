import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy/features/premium/paywall_page.dart';
import 'package:fincy/features/profile/ledger_insights.dart';
import 'package:fincy/features/profile/list_pages.dart';
import 'package:fincy/features/profile/profile_strips.dart';
import 'package:fincy/features/splits/share_text.dart';
import 'package:fincy/l10n/gen/app_localizations_en.dart';
import 'package:fincy/widgets/dot_matrix.dart';
import 'package:fincy/widgets/locked_card.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/entries.dart';
import '../../support/fake_api.dart';
import '../../support/profile_harness.dart';
import '../../support/pump_fincy.dart';
import '../../support/shell_harness.dart';

final _l10n = AppLocalizationsEn();
final _december = DateTime.utc(2026, 12, 8);

Finder _sheetChip(String label) => find.descendant(
  of: find.byType(BottomSheet),
  matching: find.widgetWithText(ChoiceChip, label),
);

final _premium = entitlementProvider.overrideWithValue(
  const Entitlement(premium: true),
);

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

  group('profile strips', () {
    shellTest('mood, year dots and milestones show on the profile', (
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
      await see(tester, find.byType(MilestoneStrip));
      expect(
        find.text('Your year in dots', skipOffstage: false),
        findsOneWidget,
      );
      expect(find.text('Milestones'), findsWidgets);
      expect(find.byType(YearStrip), findsOneWidget);
      expect(find.byIcon(Icons.lock_outline), findsWidgets);
      expect(
        find.byWidgetPredicate((w) => w is DotMatrix && w.step == 22),
        findsOneWidget,
      );
    });

    shellTest('the year strip opens the year page', (tester) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await tester.runAsync(() => engine.setBudget(monthlyPaise: 5000000));
      await rig.pump(tester, engine, overrides: [_premium]);
      await see(tester, find.byType(YearStrip));
      await tester.tap(find.byType(YearStrip));
      await settleReal(tester);
      expect(find.text('Your year'), findsWidgets);
      expect(find.byType(YearStrip), findsNothing);
    });

    shellTest('Free sees a lock card instead of the year strip', (
      tester,
    ) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await tester.runAsync(() => engine.setBudget(monthlyPaise: 5000000));
      await rig.pump(tester, engine);
      await see(tester, find.text('Your year is on Premium'));
      expect(find.byType(YearStrip), findsNothing);
      expect(find.byType(LockedCard), findsOneWidget);
      await tester.tap(find.text('Unlock with Premium'));
      await settleReal(tester);
      expect(find.byType(PaywallPage), findsOneWidget);
    });

    shellTest('year strip is hidden without a budget; tiles open pages', (
      tester,
    ) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await rig.pump(tester, engine);
      expect(find.byType(YearStrip), findsNothing);
      await see(tester, find.byType(MilestoneStrip));
      await tester.tap(find.byIcon(Icons.lock_outline).first);
      await tester.pumpAndSettle();
      expect(find.text('Milestones'), findsWidgets);
      expect(find.textContaining('done'), findsWidgets);
    });

    testWidgets('milestone strip lists done tiles first', (tester) async {
      await pumpFincy(
        tester,
        Scaffold(
          body: MilestoneStrip(
            onTap: () {},
            states: const [
              (milestone: Milestone.invite, value: 0, target: 1),
              (milestone: Milestone.firstRule, value: 1, target: 1),
            ],
          ),
        ),
        disableAnimations: true,
      );
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      expect(find.byIcon(Icons.lock_outline), findsOneWidget);
    });
  });

  group('rules cards', () {
    shellTest('learned from you or shared, edit and counts', (tester) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await tester.runAsync(() => engine.upsertRule('swiggy', 'food'));
      await rig.pump(tester, engine, location: '/rules');
      expect(find.text('Learned from you'), findsOneWidget);
      expect(find.text('1 from you'), findsOneWidget);
      expect(find.text('0 shared'), findsOneWidget);
      expect(find.text('What Fincy learned'), findsOneWidget);

      await tester.tap(find.byTooltip('Change category for swiggy'));
      await tester.pumpAndSettle();
      expect(find.text('Move swiggy to'), findsOneWidget);
      await tester.tap(_sheetChip('Groceries'));
      await settleReal(tester);
      final rules = (await tester.runAsync(engine.rules))!;
      expect(rules.single.category, 'groceries');
    });

    shellTest('closing the edit sheet changes nothing', (tester) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await tester.runAsync(() => engine.upsertRule('swiggy', 'food'));
      await rig.pump(tester, engine, location: '/rules');
      await tester.tap(find.byTooltip('Change category for swiggy'));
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
      await tester.tap(find.byTooltip('Change category for swiggy'));
      await tester.pumpAndSettle();
      await tester.runAsync(engine.close);
      await tester.tap(_sheetChip('Groceries'));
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
      expect(find.text('1 month'), findsOneWidget);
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
        find.text('PREVIEW'),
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
      await see(tester, find.text('PREVIEW'));
      expect(find.text('Know where your money goes.'), findsOneWidget);
    });

    test('every language has a preview', () {
      for (final l in appLanguages) {
        expect(l.tagline, isNotEmpty);
      }
    });
  });
}
