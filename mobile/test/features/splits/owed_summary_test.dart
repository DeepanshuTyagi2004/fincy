import 'package:fincy/app/mask_amounts.dart';
import 'package:fincy/features/splits/splits_overview.dart';
import 'package:fincy/features/splits/splits_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
import '../../support/memory_key_store.dart';
import '../../support/shell_harness.dart';
import '../../support/splits_app.dart';
import '../../support/splits_harness.dart';

FakeApi _api({int owed = 124000, int owe = 0, int lent = 50000}) =>
    splitsApi()..on(
      'GET',
      '/v1/balances/summary',
      (_) => FakeReply(200, {
        'owedToYouPaise': owed,
        'youOwePaise': owe,
        'lentThisMonthPaise': lent,
        'borrowedThisMonthPaise': 0,
      }),
    );

const _overview = '/splits/overview';

void main() {
  shellTest('the overview leads with the net, then in, out and lent', (
    tester,
  ) async {
    await openSplits(tester, _api(owe: 35000), location: _overview);
    expect(find.text('Overall you get back'), findsOneWidget);
    expect(find.text('₹890'), findsOneWidget);
    expect(
      find.textContaining('₹1,240 coming in, ₹350 going out'),
      findsOneWidget,
    );
    expect(find.textContaining('Lent this month ₹500'), findsOneWidget);
  });

  shellTest('a negative net says you owe', (tester) async {
    await openSplits(
      tester,
      _api(owed: 20000, owe: 35000),
      location: _overview,
    );
    expect(find.text('Overall you owe'), findsOneWidget);
    expect(find.text('₹150'), findsOneWidget);
    expect(find.text('Settled up'), findsNothing);
  });

  shellTest('a net under 50 paise reads cancel out, not ₹0', (tester) async {
    await openSplits(
      tester,
      _api(owed: 35033, owe: 35000),
      location: _overview,
    );
    expect(find.text('Balances cancel out'), findsOneWidget);
    expect(find.text('₹0'), findsNothing);
  });

  shellTest('a zero net with money both ways reads cancel out', (tester) async {
    await openSplits(
      tester,
      _api(owed: 35000, owe: 35000),
      location: _overview,
    );
    expect(find.text('Balances cancel out'), findsOneWidget);
    expect(find.text('Settled up'), findsNothing);
  });

  shellTest('nothing either way reads Settled up', (tester) async {
    await openSplits(
      tester,
      _api(owed: 0)
        ..on('GET', '/v1/balances', (_) => const FakeReply(200, <Object?>[])),
      location: _overview,
    );
    expect(find.text('Settled up'), findsOneWidget);
  });

  shellTest('home chip shows when owed > 0 and opens splits', (tester) async {
    await openSplits(tester, _api(), location: '/home');
    final chip = find.byKey(const ValueKey('owed-chip'));
    expect(chip, findsOneWidget);
    expect(balanceRow('Owed to you ₹1,240'), findsOneWidget);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(find.byType(SplitsOverviewPage), findsOneWidget);
  });

  shellTest('home chip masks the amount while Home hides amounts', (
    tester,
  ) async {
    final keys = MemoryKeyStore()..values['mask_amounts'] = 'on'.codeUnits;
    await openSplits(tester, _api(), location: '/home', keys: keys);
    expect(balanceRow('Owed to you $maskedAmount'), findsOneWidget);
    expect(find.textContaining('1,240'), findsNothing);
  });

  shellTest('Home says what you owe too, and it opens splits', (tester) async {
    await openSplits(tester, _api(owe: 35000), location: '/home');
    expect(balanceRow('Owed to you ₹1,240'), findsOneWidget);
    expect(balanceRow('You owe ₹350'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('owe-chip')));
    await tester.pumpAndSettle();
    expect(find.byType(SplitsOverviewPage), findsOneWidget);
  });

  shellTest('Home shows only what you owe when no one owes you', (
    tester,
  ) async {
    await openSplits(tester, _api(owed: 0, owe: 35000), location: '/home');
    expect(find.byKey(const ValueKey('owed-chip')), findsNothing);
    expect(balanceRow('You owe ₹350'), findsOneWidget);
  });

  shellTest('home chip hidden at 0', (tester) async {
    await openSplits(tester, _api(owed: 0), location: '/home');
    expect(find.byKey(const ValueKey('owed-chip')), findsNothing);
  });

  shellTest('home chip hidden on error', (tester) async {
    await openSplits(
      tester,
      splitsApi()
        ..on('GET', '/v1/balances/summary', (_) => const FakeReply(500)),
      location: '/home',
    );
    expect(find.byKey(const ValueKey('owed-chip')), findsNothing);
  });

  shellTest('a failed refresh hides the chip and dashes the header', (
    tester,
  ) async {
    final api = _api()
      ..reply('GET', '/v1/balances/summary', [
        const FakeReply(200, {
          'owedToYouPaise': 124000,
          'youOwePaise': 0,
          'lentThisMonthPaise': 50000,
          'borrowedThisMonthPaise': 0,
        }),
        const FakeReply(500, {'error': 'boom'}),
      ]);
    await openSplits(tester, api, location: '/home');
    expect(find.byKey(const ValueKey('owed-chip')), findsOneWidget);
    final container = ProviderScope.containerOf(
      tester.element(find.byKey(const ValueKey('owed-chip'))),
    );
    container.invalidate(balanceSummaryProvider);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('owed-chip')), findsNothing);
    await tester.tap(find.byTooltip('Splits'));
    await tester.pumpAndSettle();
    await openOverview(tester);
    expect(find.text('–'), findsOneWidget);
    expect(find.textContaining('– coming in, – going out'), findsOneWidget);
    expect(find.textContaining('Lent this month –'), findsOneWidget);
  });
}
