import 'dart:async';

import 'package:fincy/app/providers.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/features/splits/group_page.dart';
import 'package:fincy/features/splits/person_page.dart';
import 'package:fincy/features/splits/settle_page.dart';
import 'package:fincy/features/transaction/transaction_page.dart';
import 'package:fincy_engine/fincy_engine.dart'
    show Direction, FincyEngine, LedgerEntry, Paise;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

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

Finder _amountField() => find.byKey(const ValueKey('settle-amount'));

String _amountText(WidgetTester tester) =>
    tester.widget<TextField>(_amountField()).controller!.text;

Finder _pay(int id) => find.byKey(ValueKey('settle-pay-$id'));

List<Object?> _posted(FakeApi api) => [
  for (final r in api.requests)
    if (r.method == 'POST' && r.path == '/v1/settlements')
      {...r.body! as Map<String, Object?>}..remove('clientId'),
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

    shellTest('a retry answered with a since deleted settle-up links nothing', (
      tester,
    ) async {
      final api = _api(created: settlementJson()..['deleted'] = true);
      await _open(tester, api, '/settle/$priyaId');
      final chai = await _idOf(tester, _chai);
      await _tap(tester, _pay(chai));
      await _tap(tester, find.text('Record a payment I made'));
      expect((await _entry(tester, chai)).settlementId, isNull);
    });

    shellTest('leaving the page while recording still links the payment', (
      tester,
    ) async {
      final api = _api();
      await _open(tester, api, '/person/$priyaId');
      await _tap(tester, find.text('Settle up'));
      final chai = await _idOf(tester, _chai);
      await _tap(tester, _pay(chai));
      final answer = Completer<void>();
      api.gate = answer.future;
      await _tap(tester, find.text('Record a payment I made'));
      GoRouter.of(tester.element(find.byType(SettlePage))).pop();
      await tester.pumpAndSettle();
      expect(find.byType(SettlePage), findsNothing);
      final reads = api.count('GET', '/v1/balances');
      api.gate = null;
      answer.complete();
      await tester.pumpAndSettle();

      expect((await _entry(tester, chai)).settlementId, 'st1');
      // The screen behind reads again, and is not popped a second time.
      expect(api.count('GET', '/v1/balances'), greaterThan(reads));
      expect(find.byType(PersonPage), findsOneWidget);
    });

    shellTest('a payment smaller than the open amount caps the prefill', (
      tester,
    ) async {
      final api = _api();
      await _open(tester, api, '/settle/$priyaId');
      await _tap(tester, _pay(await _idOf(tester, _chai)));
      // ₹120 of the ₹350 owed.
      expect(_amountText(tester), '120');
      await _tap(tester, find.text('Record a payment I made'));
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
      await _tap(tester, find.text('Record a payment I made'));
      expect(find.textContaining('This payment was'), findsOneWidget);
      expect(_posted(api), isEmpty);
      // Exactly the payment is fine.
      await tester.enterText(_amountField(), '120');
      await tester.pump();
      await _tap(tester, find.text('Record a payment I made'));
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
      await _tap(tester, find.text('Record a payment I made'));
      expect(_posted(api).single, containsPair('occurredOn', '2026-12-12'));
      expect((await _entry(tester, chai)).settlementId, isNull);
    });

    shellTest('the day starts today, follows the picked payment, and goes '
        'back to today when the pick is cleared', (tester) async {
      await _open(tester, _api(), '/settle/$priyaId');
      Finder dateText(String t) => find.descendant(
        of: find.byKey(const ValueKey('split-date-row')),
        matching: find.text(t),
      );
      expect(dateText('Today'), findsOneWidget);
      await _tap(tester, _pay(await _idOf(tester, _chai)));
      expect(dateText('7 Dec'), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('settle-unpick')));
      expect(dateText('Today'), findsOneWidget);
    });

    shellTest('a day chosen in the calendar is the one posted', (tester) async {
      final api = _api();
      await _open(tester, api, '/settle/$rohanId');
      await _tap(tester, find.byKey(const ValueKey('split-date-row')));
      await _tap(tester, find.byKey(const ValueKey('split-cal-day-5')));
      await _tap(tester, find.byKey(const ValueKey('split-cal-done')));
      await _tap(tester, find.text('Record a payment I received'));
      expect(_posted(api).single, containsPair('occurredOn', '2026-12-05'));
    });

    shellTest('the note is sent trimmed', (tester) async {
      final api = _api();
      await _open(tester, api, '/settle/$rohanId');
      await tester.enterText(
        find.byKey(const ValueKey('settle-note-field')),
        '  cash at lunch  ',
      );
      await tester.pump();
      await _tap(tester, find.text('Record a payment I received'));
      expect(_posted(api).single, containsPair('note', 'cash at lunch'));
    });

    shellTest('a blank note is left out', (tester) async {
      final bare = _api();
      await _open(tester, bare, '/settle/$rohanId');
      await tester.enterText(
        find.byKey(const ValueKey('settle-note-field')),
        '   ',
      );
      await tester.pump();
      await _tap(tester, find.text('Record a payment I received'));
      expect(_posted(bare).single, isNot(contains('note')));
    });

    shellTest('the note stops at 200 characters', (tester) async {
      await _open(tester, _api(), '/settle/$rohanId');
      await tester.enterText(
        find.byKey(const ValueKey('settle-note-field')),
        'x' * 250,
      );
      await tester.pump();
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('settle-note-field')))
            .controller!
            .text,
        hasLength(200),
      );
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
        find.text('No recent payments. Search, or type an amount below.'),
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
      await _tap(tester, find.text('Record a payment I made'));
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
      expect(find.text('Settled ₹1,240 · 12 Dec 2026'), findsOneWidget);
      expect(find.text('Rohan Mehta paid you'), findsOneWidget);
      expect(find.text('Settled ₹50 · 10 Dec 2026'), findsOneWidget);
      expect(find.text('Priya Nair paid Rohan Mehta'), findsOneWidget);
      // Settle-ups of 12 and 10 Dec sit above the 5 Dec split.
      final top = tester
          .getTopLeft(find.text('Settled ₹1,240 · 12 Dec 2026'))
          .dy;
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
      expect(find.text('Settled ₹1,240 · 12 Dec 2026'), findsOneWidget);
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
      expect(find.text('Settled ₹1,111 · 12 Dec 2026'), findsOneWidget);
      expect(find.text('Settled ₹2,222 · 12 Dec 2026'), findsNothing);
      // The settle-ups are the newer stream (12 Dec against 5 Dec): they are
      // read on first, the splits after.
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(find.text('Settled ₹2,222 · 12 Dec 2026'), findsOneWidget);
      expect(find.text('Second page'), findsNothing);
      expect(api.count('GET', '/v1/splits'), 0);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(find.text('Second page'), findsOneWidget);
    });

    shellTest('older settle-ups wait until the splits between are read', (
      tester,
    ) async {
      Map<String, Object?> dated(String id, String note, String day) =>
          expense(id: id, note: note)..['occurredOn'] = day;
      final first = [
        for (var i = 0; i < 3; i++) dated('a$i', 'First $i', '2026-12-10'),
      ];
      final api =
          splitsApi(
              detail: groupDetail(expenses: first)..['nextBefore'] = 'cursor-1',
            )
            ..on(
              'GET',
              '/v1/settlements',
              (_) => FakeReply(200, {
                'items': [
                  settlementJson(id: 's-new', paise: 111100),
                  settlementJson(
                    id: 's-old',
                    paise: 222200,
                    occurredOn: '2026-12-03',
                  ),
                ],
                'nextBefore': 'sc-1',
              }),
            )
            ..reply('GET', '/v1/splits', [
              FakeReply(200, {
                'items': [dated('b1', 'Between', '2026-12-08')],
                'nextBefore': null,
              }),
            ]);
      await _open(tester, api, '/group/$flatId');
      // The 3 Dec settle-up could have 4-9 Dec splits above it that are not
      // read yet: it is held back, the newer one shows.
      expect(find.text('Settled ₹1,111 · 12 Dec 2026'), findsOneWidget);
      expect(find.text('Settled ₹2,222 · 3 Dec 2026'), findsNothing);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(find.text('Between'), findsOneWidget);
      expect(api.count('GET', '/v1/splits'), 1);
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
      expect(find.text('Settled ₹2,222 · 12 Dec 2026'), findsOneWidget);
      expect(find.text('Settled ₹3,333 · 12 Dec 2026'), findsOneWidget);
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
      expect(find.text('Settled ₹1,240 · 12 Dec 2026'), findsOneWidget);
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
      expect(find.text('Settled ₹5,555 · 12 Dec 2026'), findsOneWidget);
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
      await _tap(tester, find.text('Settled ₹1,240 · 12 Dec 2026'));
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
      await _tap(tester, find.text('Settled ₹1,240 · 12 Dec 2026'));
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
      await _tap(tester, find.text('Settled ₹1,240 · 12 Dec 2026'));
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
      await _tap(tester, find.text('Settled ₹1,240 · 12 Dec 2026'));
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
      expect(find.text('Settled ₹1,240 · 12 Dec 2026'), findsNothing);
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
      await _tap(tester, find.text('Settled ₹1,240 · 12 Dec 2026'));
      await _tap(tester, find.byKey(const ValueKey('settle-detail-delete')));
      await _tap(tester, find.text('Delete').last);
      expect(find.text('Could not delete this. Try again.'), findsOneWidget);
      expect((await _entry(tester, credit)).settlementId, 'st1');
    });

    shellTest('from the person page too', (tester) async {
      final api = _api(settlements: [settlementJson()]);
      await _open(tester, api, '/person/$rohanId');
      await _tap(tester, find.text('Settled ₹1,240 · 12 Dec 2026'));
      api.on(
        'GET',
        '/v1/settlements',
        (_) => const FakeReply(200, {'items': <Object?>[], 'nextBefore': null}),
      );
      await _tap(tester, find.byKey(const ValueKey('settle-detail-delete')));
      await _tap(tester, find.text('Delete').last);
      expect(find.text('Settled ₹1,240 · 12 Dec 2026'), findsNothing);
    });
  });

  group('the Settle-up line on the payment page', () {
    /// Opens the credit's page with it linked to settle-up st1.
    Future<int> openLinked(WidgetTester tester, FakeApi api) async {
      await _open(tester, api, '/home');
      final credit = await _idOf(tester, _credit);
      await _write(
        tester,
        _engine(tester).setSettlementLink(
          credit,
          settlementId: 'st1',
          settled: const Paise(82000),
        ),
      );
      GoRouter.of(
        tester.element(find.byType(Scaffold).first),
      ).push(Routes.txn(credit));
      await tester.pumpAndSettle();
      return credit;
    }

    FakeApi withSettlement(FakeReply Function() reply) =>
        _api()..on('GET', '/v1/settlements/st1', (_) => reply());

    shellTest('a tap opens the settle-up', (tester) async {
      await openLinked(
        tester,
        withSettlement(() => FakeReply(200, settlementJson())),
      );
      await _tap(tester, find.byKey(const ValueKey('txn-settle-up')));
      // Nothing had loaded the people yet: they are read before it opens.
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('settle-detail-who')))
            .data,
        'Rohan Mehta paid you',
      );
    });

    shellTest('names are waited for, and left out when they cannot be read', (
      tester,
    ) async {
      await openLinked(
        tester,
        withSettlement(() => FakeReply(200, settlementJson()))
          ..on('GET', '/v1/people', (_) => const FakeReply(500, {})),
      );
      await _tap(tester, find.byKey(const ValueKey('txn-settle-up')));
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('settle-detail-who')))
            .data,
        'Someone paid you',
      );
    });

    shellTest('the opened settle-up names the user as You', (tester) async {
      await openLinked(
        tester,
        withSettlement(
          () => FakeReply(
            200,
            settlementJson(party: false, from: meId, to: rohanId),
          ),
        ),
      );
      await _tap(tester, find.byKey(const ValueKey('txn-settle-up')));
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('settle-detail-who')))
            .data,
        'You paid Rohan Mehta',
      );
    });

    shellTest('a removed settle-up frees the payment at once', (tester) async {
      final credit = await openLinked(
        tester,
        withSettlement(() => FakeReply(200, settlementJson(deleted: true))),
      );
      await _tap(tester, find.byKey(const ValueKey('txn-settle-up')));
      expect((await _entry(tester, credit)).settlementId, isNull);
      expect(find.byKey(const ValueKey('txn-settle-up')), findsNothing);
    });

    shellTest('one that cannot be found offers to remove the link', (
      tester,
    ) async {
      final credit = await openLinked(
        tester,
        withSettlement(() => const FakeReply(404, {'error': 'not_found'})),
      );
      await _tap(tester, find.byKey(const ValueKey('txn-settle-up')));
      expect(find.text('Settle-up not found'), findsOneWidget);
      await _tap(tester, find.text('Cancel'));
      expect((await _entry(tester, credit)).settlementId, 'st1');
      await _tap(tester, find.byKey(const ValueKey('txn-settle-up')));
      await _tap(tester, find.text('Remove link'));
      expect((await _entry(tester, credit)).settlementId, isNull);
      expect(find.byKey(const ValueKey('txn-settle-up')), findsNothing);
    });

    shellTest('an unexpected error says so and keeps the link', (tester) async {
      final credit = await openLinked(
        tester,
        // A body the app cannot read throws a plain error, not an ApiException.
        withSettlement(() => const FakeReply(200, {'id': 1})),
      );
      await _tap(tester, find.byKey(const ValueKey('txn-settle-up')));
      expect(
        find.text('Could not open this settle-up. Try again.'),
        findsOneWidget,
      );
      expect((await _entry(tester, credit)).settlementId, 'st1');
    });

    shellTest('a failed read says so and keeps the link', (tester) async {
      final credit = await openLinked(
        tester,
        withSettlement(() => const FakeReply(500, {'error': 'boom'})),
      );
      await _tap(tester, find.byKey(const ValueKey('txn-settle-up')));
      expect(
        find.text('Could not open this settle-up. Try again.'),
        findsOneWidget,
      );
      expect((await _entry(tester, credit)).settlementId, 'st1');
    });
  });
}
