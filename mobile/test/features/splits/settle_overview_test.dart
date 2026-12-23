import 'package:fincy/app/providers.dart';
import 'package:fincy/features/splits/person_page.dart';
import 'package:fincy/features/splits/settle_page.dart';
import 'package:fincy_engine/fincy_engine.dart'
    show Direction, FincyEngine, LedgerEntry, Paise;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
import '../../support/shell_harness.dart';
import '../../support/splits_app.dart';
import '../../support/splits_harness.dart';

/// Rohan's parts in two groups cancel out: he is not in `/v1/balances`.
FakeApi _cancelling() => splitsApi(
  balances: [balance(priyaId, 'Priya Nair', -35000)],
  breakdown: [
    {
      ...balance(rohanId, 'Rohan Mehta', 0),
      'parts': [
        {'groupId': flatId, 'groupName': 'Flat 302', 'netPaise': 30000},
        {'groupId': null, 'groupName': null, 'netPaise': -30000},
      ],
    },
  ],
);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

FincyEngine _engine(WidgetTester tester) => ProviderScope.containerOf(
  tester.element(find.byType(Scaffold).first),
).read(engineProvider);

Future<List<LedgerEntry>> _ledger(WidgetTester tester) async =>
    (await tester.runAsync(() => _engine(tester).watchLedger().first))!;

void main() {
  shellTest(
    'a zero total with open parts is listed and settled with no money',
    (tester) async {
      final api = _cancelling()
        ..on(
          'POST',
          '/v1/settlements',
          (_) => FakeReply(201, settlementJson(paise: 0)),
        );
      await openSplits(tester, api);
      await _tap(tester, find.byKey(const ValueKey('splits-tab-1')));
      expect(find.text('Flat 302 · +₹300'), findsOneWidget);

      await _tap(tester, find.text('Balances with Rohan Mehta cancel out.'));
      expect(find.byType(PersonPage), findsOneWidget);
      expect(
        find.text('Balances with Rohan Mehta cancel out.'),
        findsOneWidget,
      );

      await _tap(tester, find.text('Settle up'));
      expect(find.byType(SettlePage), findsOneWidget);
      expect(find.text('No money moves'), findsOneWidget);
      expect(find.byKey(const ValueKey('settle-amount')), findsNothing);
      expect(find.text('Pick a payment'), findsNothing);
      await _tap(tester, find.text('Mark as settled'));

      final posted = api.requests.singleWhere((r) => r.method == 'POST').body!;
      expect(posted, containsPair('paise', 0));
      expect(posted, isNot(contains('groupId')));
      expect(find.byType(SettlePage), findsNothing);
    },
  );

  shellTest('a settle-up of no money says the balances cancelled out', (
    tester,
  ) async {
    final api = splitsApi()
      ..on(
        'GET',
        '/v1/settlements',
        (_) => FakeReply(200, {
          'items': [settlementJson(paise: 0)],
          'nextBefore': null,
        }),
      );
    await openSplits(tester, api, location: '/person/$rohanId');
    expect(find.text('Balances cancelled out'), findsOneWidget);
  });

  shellTest('deleting one part of a settle-up says so and frees its payment', (
    tester,
  ) async {
    final api = splitsApi()
      ..on(
        'GET',
        '/v1/settlements',
        (_) => FakeReply(200, {
          'items': [
            {...settlementJson(id: 'st2'), 'settleUpId': 'st1'},
          ],
          'nextBefore': null,
        }),
      )
      ..on('DELETE', '/v1/settlements/st2', (_) => const FakeReply(204));
    await openSplits(
      tester,
      api,
      location: '/person/$rohanId',
      messages: sampleMessages,
      clock: () => DateTime.utc(2026, 12, 12, 6),
    );
    final credit = (await _ledger(
      tester,
    )).firstWhere((e) => e.direction == Direction.credit).id;
    await _engine(
      tester,
    ).setSettlementLink(credit, settlementId: 'st1', settled: Paise(100));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('settle-linked-glyph')), findsOneWidget);

    await _tap(tester, find.byKey(const ValueKey('settle-row-st2')));
    expect(find.byKey(const ValueKey('settle-linked-payment')), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('settle-detail-delete')));
    expect(find.textContaining('in every group it covered'), findsOneWidget);
    await _tap(tester, find.text('Delete').last);

    expect(
      (await _ledger(tester)).firstWhere((e) => e.id == credit).settlementId,
      isNull,
    );
  });
}
