import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy/features/premium/paywall_page.dart';
import 'package:fincy/features/profile/profile_providers.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:fincy/widgets/locked_card.dart';
import 'package:fincy/widgets/states.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/entries.dart';
import '../../support/fake_api.dart';
import '../../support/profile_harness.dart';
import '../../support/shell_harness.dart';

final _premium = entitlementProvider.overrideWithValue(
  const Entitlement(premium: true),
);

/// Opens the add form's category picker and picks [chip] of [category].
Future<void> _pickForNewRule(
  WidgetTester tester,
  String category, {
  String? chip,
}) async {
  Future<void> tap(String key) async {
    await tester.ensureVisible(find.byKey(ValueKey(key)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey(key)));
    await tester.pumpAndSettle();
  }

  await tap('rule-category');
  await tap('cat-$category');
  await tap(chip ?? 'sub-just-$category');
}

/// Saves the open rule sheet (the add form has its own Save rule under it).
Future<void> _saveSheet(WidgetTester tester) async {
  final save = find.widgetWithText(FincyButton, 'Save rule').last;
  await tester.ensureVisible(save);
  await tester.pumpAndSettle();
  await tester.tap(save);
}

/// Opens the chip's sheet and asks it to remove the rule.
Future<void> _removeFromChip(WidgetTester tester, String pattern) async {
  await tester.ensureVisible(find.byKey(ValueKey('rule-$pattern')));
  await tester.tap(find.byKey(ValueKey('rule-$pattern')));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('Remove rule'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Remove rule'));
  await tester.pumpAndSettle();
}

void main() {
  group('rules', () {
    shellTest('empty, add a rule, remove it', (tester) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await rig.pump(tester, engine, location: '/rules');
      expect(find.text('0 rules'), findsOneWidget);
      expect(find.textContaining('No rules yet'), findsOneWidget);

      // An empty payee is not saved, and the field says why.
      await tapText(tester, 'Save rule');
      expect(find.text('Type a payee name or UPI ID.'), findsOneWidget);
      await tester.enterText(find.byType(TextField), ' ');
      await tester.pump();
      expect(find.text('Type a payee name or UPI ID.'), findsNothing);
      await tapText(tester, 'Save rule');
      await tester.drag(find.byType(ListView), const Offset(0, 2000));
      await tester.pumpAndSettle();
      expect(find.text('0 rules'), findsOneWidget);

      await tester.enterText(find.byType(TextField), ' Swiggy ');
      await _pickForNewRule(tester, 'groceries');
      await tapText(tester, 'Save rule');
      await tester.drag(find.byType(ListView), const Offset(0, 2000));
      await tester.pumpAndSettle();
      expect(find.text('1 rule'), findsOneWidget);
      expect(find.text('Swiggy'), findsOneWidget);
      final rules = (await tester.runAsync(engine.rules))!;
      expect(rules.single.category, 'groceries');

      await _removeFromChip(tester, 'swiggy');
      // Asked first; keeping it removes nothing.
      expect(find.text('Forget this rule?'), findsOneWidget);
      await tester.tap(find.text('Keep'));
      await tester.pumpAndSettle();
      expect((await tester.runAsync(engine.rules))!, hasLength(1));
      await _removeFromChip(tester, 'swiggy');
      await tester.tap(find.text('Forget'));
      await settleReal(tester);
      expect(find.text('0 rules'), findsOneWidget);
    });

    shellTest('a failed save says so and keeps the text', (tester) async {
      final rig = ProfileRig(FakeApi());
      final engine = (await tester.runAsync(openMemoryEngine))!;
      await rig.pump(tester, engine, location: '/rules');
      await tester.enterText(find.byType(TextField), 'Shop');
      await tester.runAsync(engine.close);
      await tapText(tester, 'Save rule');
      expect(find.text('That did not work. Try again.'), findsOneWidget);
      // The field scrolled away above the category chips.
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 2000));
      await tester.pumpAndSettle();
      expect(find.text('Shop'), findsOneWidget);
    });

    for (final (name, chip, pick) in [
      ('another subcategory', 'sub-transport-cab', 'transport/cab'),
      ('none', 'sub-just-transport', 'transport'),
    ]) {
      shellTest('a rule\'s subcategory can be changed to $name', (
        tester,
      ) async {
        final rig = ProfileRig(FakeApi());
        final engine = await openEngine(tester);
        await tester.runAsync(() => engine.upsertRule('vet', 'transport/auto'));
        await rig.pump(tester, engine, location: '/rules');
        await tester.tap(find.byKey(const ValueKey('rule-vet')));
        await settleReal(tester);
        await tester.ensureVisible(find.byKey(ValueKey(chip)));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ValueKey(chip)));
        await tester.pumpAndSettle();
        await _saveSheet(tester);
        await settleReal(tester);
        final rules = (await tester.runAsync(engine.rules))!;
        expect(rules.single.pick, pick);
      });
    }

    shellTest('a rule can be added with a subcategory', (tester) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await rig.pump(tester, engine, location: '/rules');
      await tester.enterText(find.byType(TextField), 'vet');
      await tester.pumpAndSettle();
      await _pickForNewRule(tester, 'transport', chip: 'sub-transport-cab');
      expect(find.text('Transport · Cab'), findsOneWidget);
      await tapText(tester, 'Save rule');
      final rules = (await tester.runAsync(engine.rules))!;
      expect(rules.single.pick, 'transport/cab');
    });

    shellTest('an unknown category key is shown capitalised', (tester) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await tester.runAsync(() => engine.upsertRule('x', 'weird'));
      await rig.pump(tester, engine, location: '/rules');
      expect(find.text('Weird'), findsOneWidget);
    });

    shellTest('rules Fincy ships are counted apart from yours', (tester) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await rig.pump(
        tester,
        engine,
        location: '/rules',
        overrides: [
          rulesProvider.overrideWith(
            (ref) async => const [
              CategoryRule(pattern: 'x', category: 'food', source: 'you'),
              CategoryRule(pattern: 'y', category: 'food', source: 'pack'),
            ],
          ),
        ],
      );
      expect(find.text('1 from you'), findsOneWidget);
      expect(find.text('1 shared'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('rule-y')));
      await tester.pumpAndSettle();
      expect(find.text('Shared by other Fincy users'), findsOneWidget);
    });

    shellTest('names are cased, a UPI ID and a screen reader action stay', (
      tester,
    ) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await rig.pump(
        tester,
        engine,
        location: '/rules',
        overrides: [
          rulesProvider.overrideWith(
            (ref) async => const [
              CategoryRule(
                pattern: 'ramesh  kumar',
                category: 'food',
                source: 'pack',
              ),
              CategoryRule(
                pattern: 'r@okaxis',
                category: 'food',
                source: 'you',
              ),
            ],
          ),
        ],
      );
      expect(find.text('Ramesh  Kumar'), findsOneWidget);
      expect(find.text('r@okaxis'), findsOneWidget);

      final semantics = tester.ensureSemantics();
      final chip = tester.getSemantics(
        find.byKey(const ValueKey('rule-r@okaxis')),
      );
      tester.binding.performSemanticsAction(
        ui.SemanticsActionEvent(
          type: ui.SemanticsAction.customAction,
          viewId: tester.view.viewId,
          nodeId: chip.id,
          arguments: CustomSemanticsAction.getIdentifier(
            const CustomSemanticsAction(label: 'Remove rule for r@okaxis'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Forget this rule?'), findsOneWidget);
      semantics.dispose();
    });

    shellTest('a failed remove says so', (tester) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await tester.runAsync(() => engine.upsertRule('x', 'food'));
      await rig.pump(tester, engine, location: '/rules');
      await tester.runAsync(engine.close);
      await _removeFromChip(tester, 'x');
      await tester.tap(find.text('Forget'));
      await tester.pumpAndSettle();
      expect(find.text('That did not work. Try again.'), findsOneWidget);
    });
  });

  group('year', () {
    for (final plan in [Entitlement.free, Entitlement.unconfirmedFree]) {
      shellTest('is locked on ${plan.unconfirmed ? 'unconfirmed' : 'Free'}', (
        tester,
      ) async {
        final rig = ProfileRig(FakeApi());
        final engine = await openEngine(tester);
        await tester.runAsync(() => engine.setBudget(monthlyPaise: 31000));
        await rig.pump(
          tester,
          engine,
          location: '/year',
          overrides: [entitlementProvider.overrideWithValue(plan)],
        );
        expect(find.byType(LockedCard), findsOneWidget);
        expect(find.text('Your year is on Premium'), findsOneWidget);
        expect(find.text('Best month'), findsNothing);
        await tester.tap(find.text('Unlock with Premium'));
        await tester.pumpAndSettle();
        expect(find.byType(PaywallPage), findsOneWidget);
      });
    }

    shellTest('without an overall budget it asks for one', (tester) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await rig.pump(tester, engine, location: '/year', overrides: [_premium]);
      expect(find.text('Set a budget first'), findsOneWidget);
      await tester.tap(find.text('Open Budgets'));
      await tester.pumpAndSettle();
      expect(find.text('Set a budget first'), findsNothing);
    });

    shellTest('with a budget it counts the days under it', (tester) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await tester.runAsync(() => engine.setBudget(monthlyPaise: 31000));
      await tester.runAsync(
        () => engine.setBudget(category: 'food', monthlyPaise: 5000),
      );
      await rig.pump(
        tester,
        engine,
        location: '/year',
        overrides: [
          _premium,
          ledgerOf([
            entry(id: 1, paise: 500, at: DateTime.utc(2026, 12, 2, 6)),
            entry(id: 2, paise: 5000, at: DateTime.utc(2026, 12, 3, 6)),
          ]),
        ],
      );
      Future<void> see(String text) => tester.scrollUntilVisible(
        find.text(text),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      // The month with the most spent is pressed first.
      expect(find.text('December 2026'), findsOneWidget);
      await see('7 of 8 days under budget');
      await see('December: 7 of 31 days were calm.');
      await see('Longest streak');
      expect(find.text('Best month'), findsOneWidget);
      expect(find.text('December · 7 days'), findsOneWidget);
      expect(find.text('6 days'), findsOneWidget);
    });

    shellTest('pressing a month tells that month\'s story', (tester) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await tester.runAsync(() => engine.setBudget(monthlyPaise: 31000));
      await rig.pump(
        tester,
        engine,
        location: '/year',
        size: const Size(390, 1600),
        overrides: [
          _premium,
          ledgerOf([
            entry(id: 1, paise: 500, at: DateTime.utc(2026, 11, 1, 6)),
            entry(id: 2, paise: 900, at: DateTime.utc(2026, 12, 3, 6)),
          ]),
        ],
      );
      expect(find.text('₹4 above a usual month of ₹5.'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('calm-0')));
      await tester.pumpAndSettle();
      expect(find.text('November 2026'), findsOneWidget);
    });

    shellTest('with no day under budget no month is the best', (tester) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await tester.runAsync(() => engine.setBudget(monthlyPaise: 31000));
      await rig.pump(
        tester,
        engine,
        location: '/year',
        overrides: [
          _premium,
          ledgerOf([
            for (var d = 1; d <= 31; d++)
              entry(id: d, paise: 5000, at: DateTime.utc(2026, 12, d, 6)),
          ]),
        ],
      );
      await tester.scrollUntilVisible(
        find.text('–'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('· 0 days'), findsNothing);
    });

    shellTest('fits 320 dp at 200% text', (tester) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await tester.runAsync(() => engine.setBudget(monthlyPaise: 31000));
      await rig.pump(
        tester,
        engine,
        location: '/year',
        size: const Size(320, 568),
        textScale: 2,
        dark: false,
        overrides: [
          _premium,
          ledgerOf([entry(id: 1, at: DateTime.utc(2026, 12, 2))]),
        ],
      );
      expect(find.byType(ErrorState), findsNothing);
    });
  });

  group('milestones', () {
    shellTest('groups done, in progress and not yet', (tester) async {
      final rig = ProfileRig(FakeApi());
      rig.api.on(
        'GET',
        '/v1/referrals/me',
        (_) => const FakeReply(200, {
          'code': 'X',
          'joined': 1,
          'freeMonthsEarned': 1,
        }),
      );
      final engine = await openEngine(tester);
      await rig.pump(
        tester,
        engine,
        location: '/milestones',
        overrides: [
          ledgerOf([
            for (var i = 0; i < 3; i++)
              entry(id: i, at: DateTime.utc(2026, 10, 1)),
          ]),
        ],
      );
      expect(find.text('2 of 6 done'), findsOneWidget);
      // The last done one has the card; the nearest open one is next.
      expect(find.text('Reached'), findsOneWidget);
      expect(find.text('Invite a friend'), findsOneWidget);
      expect(find.text('Next'), findsOneWidget);
      expect(find.text('21 to go'), findsOneWidget);
      expect(find.text('of 90'), findsOneWidget);
      for (final title in ['Done', 'In progress', 'Not yet']) {
        await tester.scrollUntilVisible(
          find.text(title),
          200,
          scrollable: find.byType(Scrollable).first,
        );
      }
    });

    shellTest('nothing done: no done group', (tester) async {
      final rig = ProfileRig(FakeApi());
      final engine = await openEngine(tester);
      await rig.pump(
        tester,
        engine,
        location: '/milestones',
        overrides: [ledgerOf(const <LedgerEntry>[])],
      );
      expect(find.text('Done'), findsNothing);
      expect(find.text('0 of 5 done'), findsOneWidget);
    });
  });
}
