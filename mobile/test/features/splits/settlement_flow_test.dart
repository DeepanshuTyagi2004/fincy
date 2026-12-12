import 'package:fincy/app/providers.dart';
import 'package:fincy/features/splits/group_page.dart';
import 'package:fincy/features/splits/person_page.dart';
import 'package:fincy/features/splits/settle_page.dart';
import 'package:fincy/features/transaction/transaction_page.dart';
import 'package:fincy_engine/fincy_engine.dart'
    show Direction, FincyEngine, LedgerEntry, Paise;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
import '../../support/shell_harness.dart';
import '../../support/splits_app.dart';
import '../../support/splits_harness.dart';

final _clock = DateTime.utc(2026, 12, 12, 6);

FakeApi _api({
  List<Object?> settlements = const [],
  String? next,
  Map<String, Object?>? created,
}) => splitsApi()
  ..on(
    'POST',
    '/v1/settlements',
    (_) => FakeReply(201, created ?? settlementJson()),
  )
  ..on(
    'GET',
    '/v1/settlements',
    (_) => FakeReply(200, {'items': settlements, 'nextBefore': next}),
  )
  ..on('DELETE', '/v1/settlements/st1', (_) => const FakeReply(204));

Future<void> _open(WidgetTester tester, FakeApi api, String location) =>
    openSplits(
      tester,
      api,
      location: location,
      messages: sampleMessages,
      clock: () => _clock,
    );

FincyEngine _engine(WidgetTester tester) => ProviderScope.containerOf(
  tester.element(find.byType(Scaffold).first),
).read(engineProvider);

Future<List<LedgerEntry>> _ledger(WidgetTester tester) async =>
    (await tester.runAsync(() => _engine(tester).watchLedger().first))!;

Future<int> _idOf(
  WidgetTester tester,
  bool Function(LedgerEntry e) test,
) async => (await _ledger(tester)).firstWhere(test).id;

Future<LedgerEntry> _entry(WidgetTester tester, int id) async =>
    (await _ledger(tester)).firstWhere((e) => e.id == id);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Runs an engine write inside the test's clock, like the app does.
Future<void> _write(WidgetTester tester, Future<void> write) async {
  await tester.pumpAndSettle();
  await write;
}

Finder _amountField() => find.byType(TextField).last;

String _amountText(WidgetTester tester) =>
    tester.widget<TextField>(_amountField()).controller!.text;

Finder _pay(int id) => find.byKey(ValueKey('settle-pay-$id'));

List<Object?> _posted(FakeApi api) => [
  for (final r in api.requests)
    if (r.method == 'POST' && r.path == '/v1/settlements') r.body,
];

bool _credit(LedgerEntry e) => e.direction == Direction.credit;
bool _chai(LedgerEntry e) => e.counterparty == 'CHAI POINT';

void main() {
  group('settle with a payment', () {
    shellTest('only received payments are offered when being paid', (
      tester,
    ) async {
      await _open(tester, _api(), '/settle/$rohanId');
      final credit = await _idOf(tester, _credit);
      expect(find.text('Pick a payment'), findsOneWidget);
      expect(find.text('Suggested'), findsOneWidget);
      expect(_pay(credit), findsOneWidget);
      expect(find.byKey(const ValueKey('settle-picked')), findsNothing);
      for (final e in await _ledger(tester)) {
        if (!_credit(e)) expect(_pay(e.id), findsNothing);
      }
    });

    shellTest('picking fills the amount; part of it can be used and linked', (
      tester,
    ) async {
      final api = _api();
      await _open(tester, api, '/settle/$rohanId');
      final credit = await _idOf(tester, _credit);
      await _tap(tester, _pay(credit));
      expect(find.byKey(const ValueKey('settle-picked')), findsOneWidget);
      // The payment is ₹1,00,000; ₹1,240 is open.
      expect(_amountText(tester), '1240');
      await tester.enterText(_amountField(), '820');
      await tester.pump();
      await _tap(tester, find.text('Record a payment I received'));
      expect(_posted(api), [
        {
          'withUserId': rohanId,
          'paise': 82000,
          'direction': 'received',
          'occurredOn': '2026-12-09',
        },
      ]);
      expect(find.byType(SettlePage), findsNothing);
      final linked = await _entry(tester, credit);
      expect(linked.settlementId, 'st1');
      expect(linked.settledPaise?.value, 82000);
      expect(linked.amount.value, 10000000 - 82000);
    });

    shellTest('a payment smaller than the open amount caps the prefill', (
      tester,
    ) async {
      final api = _api();
      await _open(tester, api, '/settle/$priyaId');
      await _tap(tester, _pay(await _idOf(tester, _chai)));
      // ₹120 of the ₹350 owed.
      expect(_amountText(tester), '120');
      await _tap(tester, find.text('Record a payment'));
      expect(_posted(api).single, containsPair('occurredOn', '2026-12-07'));
      expect(
        (await _entry(tester, await _idOf(tester, _chai))).settledPaise,
        isNotNull,
      );
    });

    shellTest('more than the payment is refused', (tester) async {
      final api = _api();
      await _open(tester, api, '/settle/$priyaId');
      await _tap(tester, _pay(await _idOf(tester, _chai)));
      await tester.enterText(_amountField(), '121');
      await tester.pump();
      await _tap(tester, find.text('Record a payment'));
      expect(find.textContaining('This payment was'), findsOneWidget);
      expect(_posted(api), isEmpty);
      // Exactly the payment is fine.
      await tester.enterText(_amountField(), '120');
      await tester.pump();
      await _tap(tester, find.text('Record a payment'));
      expect(_posted(api), hasLength(1));
    });

    shellTest('the pick can be cleared and a typed amount used', (
      tester,
    ) async {
      final api = _api();
      await _open(tester, api, '/settle/$priyaId');
      final chai = await _idOf(tester, _chai);
      await _tap(tester, _pay(chai));
      await _tap(tester, find.byKey(const ValueKey('settle-unpick')));
      expect(find.byKey(const ValueKey('settle-picked')), findsNothing);
      await tester.enterText(_amountField(), '500');
      await tester.pump();
      await _tap(tester, find.text('Record a payment'));
      expect(_posted(api).single, isNot(contains('occurredOn')));
      expect((await _entry(tester, chai)).settlementId, isNull);
    });

    shellTest('search finds any payment, or says none match', (tester) async {
      await _open(tester, _api(), '/settle/$priyaId');
      final search = find.byKey(const ValueKey('settle-search'));
      await tester.enterText(search, 'swiggy');
      await tester.pump();
      final swiggy = await _idOf(tester, (e) => e.counterparty == 'SWIGGY');
      expect(_pay(swiggy), findsOneWidget);
      expect(_pay(await _idOf(tester, _chai)), findsNothing);
      expect(find.text('Suggested'), findsNothing);
      await tester.enterText(search, 'zzz');
      await tester.pump();
      expect(find.text('No payment matches.'), findsOneWidget);
      await tester.enterText(search, '');
      await tester.pump();
      expect(find.text('Suggested'), findsOneWidget);
    });

    shellTest('no payments at all says to type an amount', (tester) async {
      await openSplits(
        tester,
        _api(),
        location: '/settle/$priyaId',
        clock: () => _clock,
      );
      expect(
        find.text('No payments to pick. Type an amount below.'),
        findsOneWidget,
      );
    });

    shellTest('a failed link never fails the saved settle-up', (tester) async {
      final api = _api();
      await _open(tester, api, '/settle/$priyaId');
      final chai = await _idOf(tester, _chai);
      await _tap(tester, _pay(chai));
      // The payment gets split meanwhile: the engine refuses the link.
      await _write(
        tester,
        _engine(tester).setSplitShare(chai, splitId: 's', myShare: Paise(100)),
      );
      await _tap(tester, find.text('Record a payment'));
      expect(_posted(api), hasLength(1));
      expect(find.byType(SettlePage), findsNothing);
      expect((await _entry(tester, chai)).settlementId, isNull);
    });

    shellTest('a person not on Fincy has no picker', (tester) async {
      await openSplits(
        tester,
        _api(),
        location: '/settle/p-kabir',
        keys: await keysWithKabir(),
        messages: sampleMessages,
      );
      expect(find.text('Pick a payment'), findsNothing);
      expect(find.byKey(const ValueKey('settle-search')), findsNothing);
    });

    shellTest('a linked payment is not offered again', (tester) async {
      await _open(tester, _api(), '/settle/$rohanId');
      final credit = await _idOf(tester, _credit);
      await _write(
        tester,
        _engine(
          tester,
        ).setSettlementLink(credit, settlementId: 'x', settled: Paise(100)),
      );
      await tester.pumpAndSettle();
      expect(_pay(credit), findsNothing);
    });
  });

  group('settle-ups in the histories', () {
    final received = settlementJson(groupId: flatId);
    final others = settlementJson(
      id: 'st2',
      party: false,
      paise: 5000,
      occurredOn: '2026-12-10',
      note: 'cash',
    );

    shellTest('the group lists settle-ups beside splits, newest first', (
      tester,
    ) async {
      await _open(
        tester,
        _api(settlements: [received, others]),
        '/group/$flatId',
      );
      expect(find.byType(GroupPage), findsOneWidget);
      expect(find.text('Settled ₹1,240 · 12 Dec'), findsOneWidget);
      expect(find.text('Rohan Mehta paid you'), findsOneWidget);
      expect(find.text('Settled ₹50 · 10 Dec'), findsOneWidget);
      expect(find.text('Priya Nair paid Rohan Mehta'), findsOneWidget);
      // Settle-ups of 12 and 10 Dec sit above the 5 Dec split.
      final top = tester.getTopLeft(find.text('Settled ₹1,240 · 12 Dec')).dy;
      expect(
        top,
        lessThan(tester.getTopLeft(find.text('BESCOM electricity')).dy),
      );
      expect(find.byKey(const ValueKey('settle-linked-glyph')), findsNothing);
    });

    shellTest('a deleted settle-up is not listed; unknown names say Someone', (
      tester,
    ) async {
      final ghost = settlementJson(
        id: 'st3',
        party: false,
        from: '00000000-0000-4000-8000-0000000000ff',
      );
      await _open(
        tester,
        _api(
          settlements: [
            settlementJson(id: 'gone', deleted: true),
            ghost,
          ],
        ),
        '/group/$flatId',
      );
      expect(find.text('Settled ₹1,240 · 12 Dec'), findsOneWidget);
      expect(find.text('Someone paid Rohan Mehta'), findsOneWidget);
    });

    shellTest('the group page pages on for settle-ups and expenses', (
      tester,
    ) async {
      final first = [
        for (var i = 0; i < 10; i++) expense(id: 'a$i', note: 'First $i'),
      ];
      final api =
          splitsApi(
              detail: groupDetail(expenses: first)..['nextBefore'] = 'cursor-1',
            )
            ..reply('GET', '/v1/settlements', [
              FakeReply(200, {
                'items': [settlementJson(id: 's-a', paise: 111100)],
                'nextBefore': 'sc-1',
              }),
              FakeReply(200, {
                'items': [settlementJson(id: 's-b', paise: 222200)],
                'nextBefore': null,
              }),
            ])
            ..reply('GET', '/v1/splits', [
              FakeReply(200, {
                'items': [expense(id: 'b1', note: 'Second page')],
                'nextBefore': null,
              }),
            ]);
      await _open(tester, api, '/group/$flatId');
      expect(find.text('Settled ₹1,111 · 12 Dec'), findsOneWidget);
      expect(find.text('Settled ₹2,222 · 12 Dec'), findsNothing);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(find.text('Settled ₹2,222 · 12 Dec'), findsOneWidget);
      expect(find.text('Second page'), findsOneWidget);
    });

    shellTest('the group page pages on when only settle-ups are left', (
      tester,
    ) async {
      final first = [
        for (var i = 0; i < 10; i++) expense(id: 'a$i', note: 'First $i'),
      ];
      final api = splitsApi(detail: groupDetail(expenses: first))
        ..reply('GET', '/v1/settlements', [
          FakeReply(200, {
            'items': [settlementJson(id: 's-a')],
            'nextBefore': 'sc-1',
          }),
          FakeReply(200, {
            'items': [settlementJson(id: 's-b', paise: 222200)],
            'nextBefore': 'sc-2',
          }),
          FakeReply(200, {
            'items': [settlementJson(id: 's-c', paise: 333300)],
            'nextBefore': null,
          }),
        ]);
      await _open(tester, api, '/group/$flatId');
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -3000));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(find.text('Settled ₹2,222 · 12 Dec'), findsOneWidget);
      expect(find.text('Settled ₹3,333 · 12 Dec'), findsOneWidget);
      expect(api.count('GET', '/v1/splits'), 0);
    });

    shellTest('the person page lists settle-ups from their view', (
      tester,
    ) async {
      await _open(
        tester,
        _api(
          settlements: [
            received,
            settlementJson(id: 'st4', paid: true, paise: 30000),
          ],
        ),
        '/person/$rohanId',
      );
      expect(find.byType(PersonPage), findsOneWidget);
      expect(find.text('Splits with Rohan Mehta'), findsOneWidget);
      expect(find.text('Settled ₹1,240 · 12 Dec'), findsOneWidget);
      expect(find.text('Rohan Mehta paid you'), findsOneWidget);
      expect(find.text('You paid Rohan Mehta'), findsOneWidget);
    });

    shellTest('the person page pages on for settle-ups', (tester) async {
      final api = splitsApi()
        ..on(
          'GET',
          '/v1/splits',
          (_) =>
              const FakeReply(200, {'items': <Object?>[], 'nextBefore': null}),
        )
        ..reply('GET', '/v1/settlements', [
          FakeReply(200, {
            'items': [
              for (var i = 0; i < 12; i++)
                settlementJson(id: 'p$i', paise: 100000 + i * 100),
            ],
            'nextBefore': 'sc-1',
          }),
          FakeReply(200, {
            'items': [
              for (var i = 0; i < 12; i++)
                settlementJson(id: 'q$i', paise: 300000 + i * 100),
            ],
            'nextBefore': 'sc-2',
          }),
          FakeReply(200, {
            'items': [settlementJson(id: 'p-last', paise: 555500)],
            'nextBefore': null,
          }),
        ]);
      await _open(tester, api, '/person/$rohanId');
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -3000));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -9000));
      await tester.pumpAndSettle();
      expect(find.text('Settled ₹5,555 · 12 Dec'), findsOneWidget);
    });

    shellTest('a failing settle-up read leaves the lists as they were', (
      tester,
    ) async {
      final api = splitsApi()
        ..on(
          'GET',
          '/v1/settlements',
          (_) => const FakeReply(500, {'error': 'boom'}),
        );
      await _open(tester, api, '/group/$flatId');
      expect(find.text('BESCOM electricity'), findsOneWidget);
      expect(find.textContaining('Settled'), findsNothing);
    });

    shellTest('a failing settle-up read leaves the person page as it was', (
      tester,
    ) async {
      final api = splitsApi()
        ..on(
          'GET',
          '/v1/settlements',
          (_) => const FakeReply(500, {'error': 'boom'}),
        );
      await _open(tester, api, '/person/$rohanId');
      expect(find.byType(PersonPage), findsOneWidget);
      expect(find.textContaining('Settled'), findsNothing);
    });

    shellTest('a person without settle-ups or splits shows no section', (
      tester,
    ) async {
      await _open(tester, _api(), '/person/$rohanId');
      expect(find.text('Splits with Rohan Mehta'), findsNothing);
    });
  });

  group('settle-up detail', () {
    shellTest('a party sees who paid whom, the note and Delete', (
      tester,
    ) async {
      await _open(
        tester,
        _api(
          settlements: [settlementJson(groupId: flatId, note: 'cash')],
        ),
        '/group/$flatId',
      );
      await _tap(tester, find.text('Settled ₹1,240 · 12 Dec'));
      expect(find.text('Settle-up'), findsOneWidget);
      expect(find.text('12 Dec 2026'), findsOneWidget);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('settle-detail-who')))
            .data,
        'Rohan Mehta paid you',
      );
      expect(find.text('Note'), findsOneWidget);
      expect(find.text('cash'), findsOneWidget);
      expect(find.text('Linked payment'), findsNothing);
      expect(
        find.byKey(const ValueKey('settle-detail-delete')),
        findsOneWidget,
      );
    });

    shellTest('an onlooker cannot delete and a missing note is not shown', (
      tester,
    ) async {
      await _open(
        tester,
        _api(settlements: [settlementJson(id: 'st2', party: false)]),
        '/group/$flatId',
      );
      await _tap(tester, find.text('Settled ₹1,240 · 12 Dec'));
      expect(find.text('Settle-up'), findsOneWidget);
      expect(find.text('Note'), findsNothing);
      expect(find.byKey(const ValueKey('settle-detail-delete')), findsNothing);
    });

    shellTest('the linked payment shows on this phone and opens', (
      tester,
    ) async {
      await _open(
        tester,
        _api(settlements: [settlementJson(groupId: flatId)]),
        '/group/$flatId',
      );
      final credit = await _idOf(tester, _credit);
      await _write(
        tester,
        _engine(
          tester,
        ).setSettlementLink(credit, settlementId: 'st1', settled: Paise(82000)),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('settle-linked-glyph')), findsOneWidget);
      await _tap(tester, find.text('Settled ₹1,240 · 12 Dec'));
      expect(find.text('Linked payment'), findsOneWidget);
      expect(find.textContaining('₹1,00,000'), findsWidgets);
      expect(find.text('₹820.00 used'), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('settle-linked-payment')));
      expect(find.byType(TransactionPage), findsOneWidget);
    });

    shellTest('Delete asks, deletes, unlinks and refreshes', (tester) async {
      final api = _api(settlements: [settlementJson(groupId: flatId)]);
      await _open(tester, api, '/group/$flatId');
      final credit = await _idOf(tester, _credit);
      await _write(
        tester,
        _engine(
          tester,
        ).setSettlementLink(credit, settlementId: 'st1', settled: Paise(82000)),
      );
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Settled ₹1,240 · 12 Dec'));
      // Cancel first: nothing happens.
      await _tap(tester, find.byKey(const ValueKey('settle-detail-delete')));
      expect(find.text('Delete this settle-up?'), findsOneWidget);
      await _tap(tester, find.text('Cancel'));
      expect(api.count('DELETE', '/v1/settlements/st1'), 0);
      // Now confirm; the list is read again and no longer has it.
      api.on(
        'GET',
        '/v1/settlements',
        (_) => const FakeReply(200, {'items': <Object?>[], 'nextBefore': null}),
      );
      await _tap(tester, find.byKey(const ValueKey('settle-detail-delete')));
      await _tap(tester, find.text('Delete').last);
      expect(api.count('DELETE', '/v1/settlements/st1'), 1);
      expect(find.text('Settle-up'), findsNothing);
      expect(find.text('Settled ₹1,240 · 12 Dec'), findsNothing);
      expect((await _entry(tester, credit)).settlementId, isNull);
    });

    shellTest('a failed delete says so and keeps the link', (tester) async {
      final api = _api(settlements: [settlementJson(groupId: flatId)])
        ..on(
          'DELETE',
          '/v1/settlements/st1',
          (_) => const FakeReply(500, {'error': 'x'}),
        );
      await _open(tester, api, '/group/$flatId');
      final credit = await _idOf(tester, _credit);
      await _write(
        tester,
        _engine(
          tester,
        ).setSettlementLink(credit, settlementId: 'st1', settled: Paise(82000)),
      );
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Settled ₹1,240 · 12 Dec'));
      await _tap(tester, find.byKey(const ValueKey('settle-detail-delete')));
      await _tap(tester, find.text('Delete').last);
      expect(find.text('Could not delete this. Try again.'), findsOneWidget);
      expect((await _entry(tester, credit)).settlementId, 'st1');
    });

    shellTest('from the person page too', (tester) async {
      final api = _api(settlements: [settlementJson()]);
      await _open(tester, api, '/person/$rohanId');
      await _tap(tester, find.text('Settled ₹1,240 · 12 Dec'));
      api.on(
        'GET',
        '/v1/settlements',
        (_) => const FakeReply(200, {'items': <Object?>[], 'nextBefore': null}),
      );
      await _tap(tester, find.byKey(const ValueKey('settle-detail-delete')));
      await _tap(tester, find.text('Delete').last);
      expect(find.text('Settled ₹1,240 · 12 Dec'), findsNothing);
    });
  });
}
