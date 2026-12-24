import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy/features/transaction/transaction_row.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fincy/features/splits/splits_overview.dart';
import '../../support/fake_api.dart';
import '../../support/profile_harness.dart';
import '../../support/shell_harness.dart';

FakeReply _summary(int owed, int owe) => FakeReply(200, {
  'owedToYouPaise': owed,
  'youOwePaise': owe,
  'lentThisMonthPaise': 0,
  'borrowedThisMonthPaise': 0,
});

void main() {
  shellTest('Free plan: what is used, and the table', (tester) async {
    final rig = ProfileRig(FakeApi());
    rig.api.on(
      'GET',
      '/v1/splits/allowance',
      (_) => const FakeReply(200, {'step': 'open', 'splitsToday': 2}),
    );
    final engine = await openEngine(tester);
    await rig.pump(tester, engine, location: '/settings/plan');
    expect(find.text('2 of 3'), findsOneWidget);
    expect(find.text('Last 3 months'), findsOneWidget);
    expect(find.text('One overall'), findsOneWidget);
    await see(tester, find.text('CSV export'));
    expect(find.text('3 + 2'), findsOneWidget);
  });

  shellTest('Free plan: an unknown split count shows no line', (tester) async {
    final rig = ProfileRig(FakeApi());
    rig.api.on('GET', '/v1/splits/allowance', (_) => const FakeReply(500));
    final engine = await openEngine(tester);
    await tester.runAsync(
      () => engine.setBudget(category: 'food', monthlyPaise: 100000),
    );
    await rig.pump(tester, engine, location: '/settings/plan');
    expect(find.text('Splits today'), findsNothing);
    // A category budget kept from Premium: not "one overall".
    expect(find.text('One overall'), findsNothing);
    expect(find.text('Last 3 months'), findsOneWidget);
  });

  shellTest('delete says what is open with friends', (tester) async {
    final rig = ProfileRig(FakeApi());
    rig.api.on('GET', '/v1/balances/summary', (_) => _summary(215000, 48000));
    final engine = await openEngine(tester);
    await rig.pump(tester, engine, location: '/settings/delete');
    await see(tester, find.text('Settle up first'));
    expect(find.text('₹2,150 is still owed to you.'), findsOneWidget);
    expect(find.text('You owe ₹480.'), findsOneWidget);
  });

  shellTest('delete leads to the splits that are open', (tester) async {
    final rig = ProfileRig(FakeApi());
    rig.api
      ..on('GET', '/v1/balances/summary', (_) => _summary(215000, 0))
      ..on('GET', '/v1/groups', (_) => const FakeReply(200, []))
      ..on('GET', '/v1/balances', (_) => const FakeReply(200, []));
    final engine = await openEngine(tester);
    await rig.pump(tester, engine, location: '/settings/delete');
    final open = find.byKey(const ValueKey('delete-settle-first'));
    await see(tester, open);
    await tester.tap(open);
    await settleReal(tester);
    expect(find.byType(SplitsOverviewPage), findsOneWidget);
  });

  for (final (name, reply) in [
    ('offline', const FakeReply(500)),
    ('settled up', _summary(0, 0)),
  ]) {
    shellTest('delete shows no balances when $name', (tester) async {
      final rig = ProfileRig(FakeApi());
      rig.api.on('GET', '/v1/balances/summary', (_) => reply);
      final engine = await openEngine(tester);
      await rig.pump(tester, engine, location: '/settings/delete');
      expect(find.textContaining('owe'), findsNothing);
      expect(find.text('Settle up first'), findsNothing);
      // Deleting is still offered.
      expect(find.byKey(const ValueKey('delete-account')), findsOneWidget);
    });
  }

  shellTest('a category count matches the list it opens', (tester) async {
    final rig = ProfileRig(FakeApi());
    final engine = await openEngine(tester, messages: sampleMessages);
    await rig.pump(
      tester,
      engine,
      location: '/settings/categories',
      // Tall, so every row of the opened list is built.
      size: const Size(390, 2000),
      overrides: [
        entitlementProvider.overrideWithValue(const Entitlement(premium: true)),
      ],
    );
    final count = find.byKey(const ValueKey('count-food'));
    await see(tester, count);
    final label = find.descendant(of: count, matching: find.byType(Text));
    final shown = int.parse(tester.widget<Text>(label).data!.split(' ').first);
    expect(shown, greaterThan(0));
    await tester.tap(count);
    await settleReal(tester);
    expect(find.byType(TransactionRow), findsNWidgets(shown));
  });

  shellTest('budgets with a custom one: the month alone is summed', (
    tester,
  ) async {
    final rig = ProfileRig(FakeApi());
    final engine = await openEngine(tester);
    await tester.runAsync(() async {
      await engine.setBudget(monthlyPaise: 500000);
      await engine.setBudget(category: 'food', monthlyPaise: 100000);
      await engine.saveCustomBudget(
        name: 'Trip',
        amount: const Paise(900000),
        period: BudgetPeriod.month,
        categories: ['food'],
      );
    });
    await rig.pump(tester, engine, location: '/budgets');
    await see(tester, find.text('Month: ₹5,000 left'));
    expect(find.textContaining('15,000'), findsNothing);
  });

  shellTest('the paywall compares the plans', (tester) async {
    final rig = ProfileRig(FakeApi());
    final engine = await openEngine(tester);
    await rig.pump(tester, engine, location: '/paywall');
    await tapText(tester, 'Compare');
    expect(find.text('Free and Premium'), findsOneWidget);
    expect(find.text('₹799 a year or ₹99 a month'), findsOneWidget);
    expect(find.text('Payments and search, last 3 months'), findsOneWidget);
  });

  for (final location in [
    '/settings/plan',
    '/settings/delete',
    '/settings/categories',
    '/paywall',
    '/terms',
  ]) {
    shellTest('$location fits 320 dp at 200% text', (tester) async {
      final rig = ProfileRig(FakeApi());
      rig.api.on('GET', '/v1/balances/summary', (_) => _summary(100, 100));
      final engine = await openEngine(tester, messages: sampleMessages);
      await rig.pump(
        tester,
        engine,
        location: location,
        size: const Size(320, 568),
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
