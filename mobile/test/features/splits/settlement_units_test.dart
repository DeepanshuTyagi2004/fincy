import 'package:fincy/app/providers.dart';
import 'package:fincy/features/splits/payment_suggestions.dart';
import 'package:fincy/features/splits/settle_parts.dart';
import 'package:fincy/features/splits/settlement_link.dart';
import 'package:fincy/features/splits/split_payment_step.dart'
    show splittablePayments;
import 'package:fincy/features/splits/splits_models.dart';
import 'package:fincy/features/splits/splits_repository.dart';
import 'package:fincy/features/transaction/swipe_to_split.dart';
import 'package:fincy/features/transaction/transaction_page.dart';
import 'package:fincy/features/transaction/transaction_row.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/entries.dart';
import '../../support/fake_api.dart';
import '../../support/pump_fincy.dart';
import '../../support/shell_harness.dart';
import '../../support/splits_harness.dart';

final _now = DateTime.utc(2026, 12, 12, 6);

SplitsRepository _repo(FakeApi api) =>
    SplitsRepository(ApiHarness(api, session: oldSession).client);

Settlement _settlement(String id) =>
    Settlement.fromJson(settlementJson(id: id));

void main() {
  group('Settlement model', () {
    test('a party sees direction and the other person', () {
      final s = Settlement.fromJson(settlementJson(paid: true, note: 'hi'));
      expect(s.paid, isTrue);
      expect(s.withUserId, rohanId);
      expect(s.fromUserId, meId);
      expect(s.toUserId, rohanId);
      expect(s.isParty, isTrue);
      expect(s.note, 'hi');
      expect(s.occurredOn, DateTime(2026, 12, 12));
      expect(s.deleted, isFalse);
      expect(Settlement.fromJson(settlementJson()).paid, isFalse);
    });

    test('an onlooker has no direction and is not a party', () {
      final s = Settlement.fromJson(settlementJson(party: false));
      expect(s.paid, isNull);
      expect(s.withUserId, isNull);
      expect(s.isParty, isFalse);
      expect(s.fromUserId, priyaId);
    });

    test('a page reads items and the cursor', () {
      final page = SettlementPage.fromJson({
        'items': [settlementJson(deleted: true)],
        'nextBefore': 'c',
      });
      expect(page.items.single.deleted, isTrue);
      expect(page.nextBefore, 'c');
    });
  });

  group('SplitsRepository settlements', () {
    test('settle sends the day and note and returns the settlement', () async {
      final api = FakeApi()
        ..on(
          'POST',
          '/v1/settlements',
          (_) => FakeReply(201, settlementJson(id: 'st9')),
        );
      final s = await _repo(api).settle(
        withUserId: rohanId,
        paise: 500,
        paid: true,
        occurredOn: DateTime(2026, 3, 4),
        note: 'cash',
      );
      expect(s.id, 'st9');
      expect(api.requests.single.body, {
        'withUserId': rohanId,
        'paise': 500,
        'direction': 'paid',
        'occurredOn': '2026-03-04',
        'note': 'cash',
      });
    });

    test('settlements asks for a page; deleteSettlement deletes', () async {
      final api = FakeApi()
        ..on(
          'GET',
          '/v1/settlements',
          (_) => FakeReply(200, {
            'items': [settlementJson()],
            'nextBefore': null,
          }),
        )
        ..on('DELETE', '/v1/settlements/st1', (_) => const FakeReply(204));
      final repo = _repo(api);
      final page = await repo.settlements(
        groupId: flatId,
        before: 'b',
        limit: 5,
      );
      expect(page.items, hasLength(1));
      await repo.deleteSettlement('st1');
      expect(api.count('DELETE', '/v1/settlements/st1'), 1);
    });
  });

  group('payment suggestions', () {
    LedgerEntry credit(
      int id, {
      int daysAgo = 1,
      String? who,
      int paise = 5000,
    }) => entry(
      id: id,
      paise: paise,
      direction: Direction.credit,
      counterparty: who,
      at: _now.subtract(Duration(days: daysAgo)),
    );
    LedgerEntry debit(
      int id, {
      int daysAgo = 1,
      String? who,
      int paise = 5000,
    }) => entry(
      id: id,
      paise: paise,
      counterparty: who,
      at: _now.subtract(Duration(days: daysAgo)),
    );

    test('a payment in a linked group is never offered, split or settled', () {
      for (final status in GroupStatus.values) {
        final inGroup = entry(groupStatus: status, groupId: 1);
        expect(canSettleWith(inGroup, receiving: false), isFalse);
        expect(canSplitOrSettle(inGroup, direction: Direction.debit), isFalse);
        expect(canSwipeToSplit(inGroup), isFalse);
        expect(splittablePayments([inGroup], _now), isEmpty);
        expect(
          suggestPayments([inGroup], receiving: false, name: 'x', now: _now),
          isEmpty,
        );
      }
      expect(canSplitOrSettle(entry(), direction: Direction.debit), isTrue);
      expect(canSplitOrSettle(entry(), direction: Direction.credit), isFalse);
    });

    test('canSettleWith needs the right direction and a free payment', () {
      expect(canSettleWith(credit(1), receiving: true), isTrue);
      expect(canSettleWith(debit(1), receiving: true), isFalse);
      expect(canSettleWith(debit(1), receiving: false), isTrue);
      expect(
        canSettleWith(entry(splitId: 's', myShare: 1), receiving: false),
        isFalse,
      );
      // A payment can serve several settle-ups, while something is left.
      expect(
        canSettleWith(
          entry(paise: 4999, settlementId: 'x', settledPaise: 1),
          receiving: false,
        ),
        isTrue,
      );
      expect(
        canSettleWith(
          entry(
            paise: 0,
            paidPaise: 5000,
            settlementId: 'x',
            settledPaise: 5000,
          ),
          receiving: false,
        ),
        isFalse,
      );
      expect(canSettleWith(entry(excluded: true), receiving: false), isFalse);
      expect(
        canSettleWith(
          entry(ledgerClass: LedgerClass.transfer),
          receiving: false,
        ),
        isFalse,
      );
    });

    test('the person\'s payments come first, then the newest; 30 days', () {
      final ledger = [
        credit(1, daysAgo: 1, who: 'Someone'),
        credit(2, daysAgo: 5, who: 'ROHAN MEHTA'),
        credit(3, daysAgo: 40, who: 'Rohan'),
        credit(4, daysAgo: 2),
        debit(5, who: 'Rohan'),
        credit(6, daysAgo: -3, who: 'Rohan'),
      ];
      final ids = [
        for (final e in suggestPayments(
          ledger,
          receiving: true,
          name: 'Rohan Mehta',
          now: _now,
        ))
          e.id,
      ];
      expect(ids, [2, 1, 4]);
    });

    test('a UPI id match counts; at most four', () {
      final ledger = [
        entry(
          id: 1,
          direction: Direction.credit,
          counterparty: null,
          upiId: 'rohan@okaxis',
          at: _now.subtract(const Duration(days: 9)),
        ),
        for (var i = 2; i < 9; i++) credit(i, daysAgo: i % 5),
      ];
      final got = suggestPayments(
        ledger,
        receiving: true,
        name: 'Ro Rohan',
        now: _now,
      );
      expect(got, hasLength(maxSuggestions));
      expect(got.first.id, 1);
    });
  });

  group('settle-up parts', () {
    SettlePart cash(int paise) => SettlePart(PartKind.cash, paise);

    test('an extra is cut from the last parts first', () {
      final parts = [cash(100), cash(50), cash(30)];
      expect([for (final p in trimParts(parts, 120)) p.paise], [100, 20]);
      expect([for (final p in trimParts(parts, 180)) p.paise], [100, 50, 30]);
      expect(trimParts(parts, 0), isEmpty);
    });

    test(
      'a new payment takes what is left to cover, never more than it has',
      () {
        final small = entry(id: 1, paise: 4000);
        final part = entry(
          id: 2,
          paise: 8000,
          paidPaise: 10000,
          settlementId: 'x',
          settledPaise: 2000,
        );
        final got = takePayments([cash(1000)], [small, part], target: 10000);
        expect([for (final p in got) p.paise], [1000, 4000, 5000]);
        // Unticking drops that payment only.
        final less = takePayments(got, [part], target: 10000);
        expect([for (final p in less) p.payment?.id], [null, 2]);
        // Still short, so the kept one grows to what it has left.
        expect(paymentParts(less), {2: Paise(8000)});
      },
    );
  });

  group('settlement link helpers', () {
    test('settlementPaymentsProvider maps linked payments by id', () async {
      final c = ProviderContainer(
        overrides: [
          ledgerOf([
            entry(id: 1, settlementId: 'a', settledPaise: 100),
            entry(id: 2),
          ]),
        ],
      );
      addTearDown(c.dispose);
      c.listen(settlementPaymentsProvider, (_, _) {});
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(c.read(settlementPaymentsProvider).keys, ['a']);
    });

    test('link, unlink and delete against a real engine', () async {
      final engine = await openMemoryEngine();
      addTearDown(engine.close);
      await engine.ingest([sampleMessages.first]);
      final id = (await engine.watchLedger().first).single.id;
      Future<void> link(String settlementId, int paise) => linkSettlement(
        engine,
        settlementId: settlementId,
        parts: {id: Paise(paise)},
      );
      await link('s1', 100);
      expect(await engine.txnForSettlement('s1'), id);
      // Nothing to link is left out.
      await link('s2', 0);
      expect(await engine.txnForSettlement('s2'), isNull);
      await unlinkSettlement(engine, 's1');
      expect(await engine.txnForSettlement('s1'), isNull);
      // Nothing linked: nothing to do.
      await unlinkSettlement(engine, 'nope');

      // A part is cut to what the payment still has.
      final paid = (await engine.watchLedger().first).single.paidAmount.value;
      await link('s3', paid + 1);
      expect((await engine.watchLedger().first).single.settlementLinks, {
        's3': Paise(paid),
      });
      expect((await engine.settlementLeft(id)).value, 0);
      final api = FakeApi()
        ..on('DELETE', '/v1/settlements/s3', (_) => const FakeReply(204));
      await deleteSettlementLinked(_repo(api), engine, _settlement('s3'));
      expect(await engine.txnForSettlement('s3'), isNull);

      // The server refusing keeps the link.
      await link('s4', 100);
      final failing = FakeApi()
        ..on(
          'DELETE',
          '/v1/settlements/s4',
          (_) => const FakeReply(500, {'error': 'x'}),
        );
      await expectLater(
        deleteSettlementLinked(_repo(failing), engine, _settlement('s4')),
        throwsA(anything),
      );
      expect(await engine.txnForSettlement('s4'), id);
    });
  });

  group('settled payments on the transaction screens', () {
    final linked = entry(
      id: 7,
      direction: Direction.credit,
      paise: 918000,
      paidPaise: 1000000,
      settledPaise: 82000,
      settlementId: 'st1',
      counterparty: 'Rohan',
    );

    testWidgets('a settled credit cannot be swiped into a split', (
      tester,
    ) async {
      expect(
        canSwipeToSplit(entry(settlementId: 'x', settledPaise: 5)),
        isFalse,
      );
      expect(canSwipeToSplit(entry()), isTrue);
    });

    testWidgets('the page shows Settle-up on a linked payment only', (
      tester,
    ) async {
      await pumpFincy(
        tester,
        ProviderScope(
          overrides: [
            ledgerOf([linked, entry(id: 8)]),
          ],
          child: const TransactionPage(id: 7),
        ),
      );
      expect(find.byKey(const ValueKey('txn-settle-up')), findsOneWidget);
      expect(find.text('Settle-up ₹820'), findsOneWidget);
    });

    testWidgets('an ordinary payment has no Settle-up line', (tester) async {
      await pumpFincy(
        tester,
        ProviderScope(
          overrides: [
            ledgerOf([entry(id: 8)]),
            // The silk on the card would never settle.
            ambientMotionProvider.overrideWithValue(false),
          ],
          child: const TransactionPage(id: 8),
        ),
      );
      expect(find.byKey(const ValueKey('txn-settle-up')), findsNothing);
    });

    testWidgets('the row says what was paid under a settled credit', (
      tester,
    ) async {
      await pumpFincy(
        tester,
        Scaffold(
          body: TransactionRow(
            entry: linked,
            now: _now,
            bundledLogos: const {},
            fullLogos: const {},
          ),
        ),
      );
      expect(find.text('of ₹10,000'), findsOneWidget);
      expect(find.byIcon(Icons.link_rounded), findsOneWidget);
    });

    testWidgets('the row tags a linked payment', (tester) async {
      await pumpFincy(
        tester,
        Scaffold(
          body: TransactionRow(
            entry: linked,
            now: _now,
            bundledLogos: const {},
            fullLogos: const {},
          ),
        ),
      );
      expect(
        find.textContaining('Settle-up ₹820', findRichText: true),
        findsOneWidget,
      );
    });
  });
}
