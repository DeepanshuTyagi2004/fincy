import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/classify/classifier.dart';
import 'package:fincy_engine/src/classify/linked_groups.dart';
import 'package:fincy_engine/src/domain/transaction.dart' show ledgerEffectOf;
import 'package:fincy_engine/src/store/database.dart'
    show TransactionsCompanion, UserDecisionsCompanion;
import 'package:test/test.dart';

import 'support.dart';

/// A UTC instant for an IST wall-clock time.
DateTime ist(int y, int mo, int d, [int h = 12, int mi = 0]) => DateTime.utc(
  y,
  mo,
  d,
  h,
  mi,
).subtract(const Duration(hours: 5, minutes: 30));

LinkTxn link(
  int id,
  int rupees,
  Direction direction,
  DateTime at, {
  String key = 'asha',
}) => LinkTxn(
  id: id,
  amount: Paise(rupees * 100),
  direction: direction,
  at: at,
  key: key,
);

void main() {
  group('findLinkedGroups', () {
    final t0 = DateTime.utc(2026, 12, 1, 10);
    const d = Direction.debit;
    const c = Direction.credit;

    test('one chain with both directions is one group', () {
      final groups = findLinkedGroups([
        link(3, 600, c, t0.add(const Duration(days: 2))),
        link(1, 2000, c, t0),
        link(2, 600, d, t0.add(const Duration(days: 1))),
      ]);
      expect(groups, hasLength(1));
      expect(groups.single.memberIds, [1, 2, 3]);
      expect(groups.single.memberKey, '1,2,3');
      expect(groups.single.anchorId, 1);
      expect(groups.single.net, const Paise(200000));
      expect(groups.single.netDirection, Direction.credit);
    });

    test('same direction only is no group', () {
      expect(
        findLinkedGroups([
          link(1, 100, d, t0),
          link(2, 100, d, t0.add(const Duration(hours: 1))),
        ]),
        isEmpty,
      );
    });

    test('a single payment is no group', () {
      expect(findLinkedGroups([link(1, 100, d, t0)]), isEmpty);
    });

    test('gap over 72 h splits', () {
      final groups = findLinkedGroups([
        link(1, 100, d, t0),
        link(2, 100, c, t0.add(const Duration(hours: 73))),
      ]);
      expect(groups, isEmpty);
      expect(
        findLinkedGroups([
          link(1, 100, d, t0),
          link(2, 100, c, t0.add(const Duration(hours: 72))),
        ]),
        hasLength(1),
      );
    });

    test('a run past 7 days is cut into consecutive groups', () {
      final groups = findLinkedGroups([
        for (var i = 0; i < 6; i++)
          link(i + 1, 100, i.isEven ? d : c, t0.add(Duration(days: i * 2))),
      ]);
      // Days 0, 2, 4, 6 fit in 7 days; days 8, 10 start the next group.
      expect(
        [for (final g in groups) g.memberIds],
        [
          [1, 2, 3, 4],
          [5, 6],
        ],
      );
    });

    test('a run past 8 members is cut', () {
      final groups = findLinkedGroups([
        for (var i = 0; i < 10; i++)
          link(i + 1, 100, i.isEven ? d : c, t0.add(Duration(hours: i))),
      ]);
      expect([for (final g in groups) g.memberIds.length], [8, 2]);
    });

    test('counterparties group apart and sort by time', () {
      final groups = findLinkedGroups([
        link(1, 100, d, t0.add(const Duration(days: 3)), key: 'b'),
        link(2, 100, c, t0.add(const Duration(days: 3, hours: 1)), key: 'b'),
        link(3, 100, d, t0),
        link(4, 100, c, t0.add(const Duration(hours: 1))),
      ]);
      expect([for (final g in groups) g.anchorId], [3, 1]);
    });

    test('equal and opposite nets to unknown', () {
      final group = findLinkedGroups([
        link(1, 600, d, t0),
        link(2, 600, c, t0.add(const Duration(hours: 1))),
      ]).single;
      expect(group.net, const Paise(0));
      expect(group.netDirection, Direction.unknown);
    });

    test('a net debit', () {
      final group = findLinkedGroups([
        link(1, 600, d, t0),
        link(2, 100, c, t0.add(const Duration(hours: 1))),
      ]).single;
      expect(group.net, const Paise(50000));
      expect(group.netDirection, Direction.debit);
    });

    test('same instant orders by id', () {
      final group = findLinkedGroups([
        link(2, 100, c, t0),
        link(1, 100, d, t0),
      ]).single;
      expect(group.anchorId, 1);
    });
  });

  group('classifier', () {
    ClassInput input({GroupMark? group, bool excluded = false}) => ClassInput(
      id: 1,
      amount: const Paise(10000),
      direction: Direction.debit,
      ingestClass: LedgerClass.spend,
      occurredAt: DateTime.utc(2026, 12, 1),
      group: group,
      excluded: excluded,
    );

    test('a member is grouped; an anchor takes the class of its net', () {
      expect(
        effectiveClass(
          input(group: const GroupMark(1, role: GroupRole.member)),
        ),
        LedgerClass.grouped,
      );
      for (final (direction, expected) in [
        (Direction.credit, LedgerClass.income),
        (Direction.debit, LedgerClass.spend),
        (Direction.unknown, LedgerClass.grouped),
      ]) {
        expect(
          effectiveClass(
            input(
              group: GroupMark(
                1,
                role: GroupRole.anchor,
                amount: const Paise(5),
                direction: direction,
              ),
            ),
          ),
          expected,
        );
      }
    });

    test('a suggested group changes nothing', () {
      expect(
        effectiveClass(input(group: const GroupMark(1))),
        LedgerClass.spend,
      );
    });

    test('exclusion beats the group', () {
      expect(
        effectiveClass(
          input(
            group: const GroupMark(1, role: GroupRole.member),
            excluded: true,
          ),
        ),
        LedgerClass.needsReview,
      );
    });

    test('patterns read the net of an anchor', () {
      final txn = patternTxnOf(
        input(
          group: const GroupMark(
            1,
            role: GroupRole.anchor,
            amount: Paise(2500),
            direction: Direction.debit,
          ),
        ),
      );
      expect(txn!.paise, 2500);
      expect(patternTxnOf(input())!.paise, 10000);
    });

    test('a grouped row has no ledger effect', () {
      expect(
        ledgerEffectOf(LedgerClass.grouped, const Paise(5)),
        const Paise(0),
      );
    });
  });

  group('engine', () {
    late FincyEngine engine;

    setUp(() async {
      engine = await FincyEngine.open(
        executor: NativeDatabase.memory(),
        parserBundleJson: bundleJson(),
        merchantsJson: merchantsJson(),
        shopWordsJson: shopWordsJson(),
        fingerprintKey: List<int>.generate(32, (i) => i),
      );
    });
    tearDown(() => engine.close());

    Future<int> add(
      int rupees,
      DateTime at, {
      String direction = 'debit',
      String? who = 'ASHA RAO',
      String? upi,
    }) => engine.database
        .into(engine.database.transactions)
        .insert(
          TransactionsCompanion.insert(
            amountPaise: rupees * 100,
            direction: direction,
            ledgerClass: direction == 'debit' ? 'spend' : 'income',
            occurredAt: at,
            bank: 'HDFC',
            method: 'upi',
            counterparty: Value(who),
            upiId: Value(upi),
          ),
        );

    /// The owner's example: +2000, -600, +600 over two days.
    Future<List<int>> ownerExample() async => [
      await add(2000, ist(2026, 12, 3, 10), direction: 'credit'),
      await add(600, ist(2026, 12, 4, 10)),
      await add(600, ist(2026, 12, 5, 10), direction: 'credit'),
    ];

    Future<LedgerEntry> entry(int id) async =>
        (await engine.watchLedger().first).firstWhere((e) => e.id == id);

    Future<List<LinkSuggestion>> suggestions() =>
        engine.watchLinkSuggestions().first;

    Future<MonthSummary> december() => engine.monthSummary(2026, 12);

    test('a clubbed anchor takes categories of its net direction', () async {
      // +900, -500, -500: the anchor is the credit, but the net is a spend.
      final ids = [
        await add(900, ist(2026, 12, 3, 10), direction: 'credit'),
        await add(500, ist(2026, 12, 4, 10)),
        await add(500, ist(2026, 12, 5, 10)),
      ];
      await engine.reclassify();
      await engine.clubGroup((await suggestions()).single.id);
      expect((await entry(ids[0])).direction, Direction.debit);
      await expectLater(
        engine.setCategory(ids[0], 'salary'),
        throwsArgumentError,
      );
      await engine.setCategory(ids[0], 'food');
      expect((await entry(ids[0])).category, 'food');
    });

    test('owner example forms one suggestion', () async {
      final ids = await ownerExample();
      await engine.reclassify();
      final list = await suggestions();
      expect(list, hasLength(1));
      final s = list.single;
      expect(s.counterparty, 'ASHA RAO');
      expect(s.net, const Paise(200000));
      expect(s.netDirection, Direction.credit);
      expect([for (final m in s.members) m.id], ids);
      expect(
        [for (final m in s.members) m.amount.value],
        [200000, 60000, 60000],
      );
      // Counted normally until the user decides.
      final summary = await december();
      expect(summary.income, const Paise(260000));
      expect(summary.spend, const Paise(60000));
      final e = await entry(ids.first);
      expect(e.groupStatus, GroupStatus.suggested);
      expect(e.groupId, s.id);
      expect(e.groupRole, isNull);
      expect(e.amount, const Paise(200000));
    });

    test('same direction only is no group', () async {
      await add(100, ist(2026, 12, 3));
      await add(100, ist(2026, 12, 4));
      await engine.reclassify();
      expect(await suggestions(), isEmpty);
    });

    test('gap over 72 h splits', () async {
      await add(100, ist(2026, 12, 3));
      await add(100, ist(2026, 12, 7), direction: 'credit');
      await engine.reclassify();
      expect(await suggestions(), isEmpty);
    });

    test('UPI id keys the counterparty over the name', () async {
      await add(100, ist(2026, 12, 3), who: 'A', upi: 'x@ok');
      await add(
        100,
        ist(2026, 12, 4),
        direction: 'credit',
        who: 'B',
        upi: 'X@ok',
      );
      await engine.reclassify();
      final s = (await suggestions()).single;
      expect(s.counterparty, 'A');
    });

    test('a payee with only a UPI id is named by it', () async {
      await add(100, ist(2026, 12, 3), who: null, upi: 'x@ok');
      await add(
        100,
        ist(2026, 12, 4),
        direction: 'credit',
        who: null,
        upi: 'x@ok',
      );
      await engine.reclassify();
      expect((await suggestions()).single.counterparty, 'x@ok');
    });

    test('a payment with no payee is never grouped', () async {
      await add(100, ist(2026, 12, 3), who: null);
      await add(100, ist(2026, 12, 4), direction: 'credit', who: null);
      await engine.reclassify();
      expect(await suggestions(), isEmpty);
    });

    test('a payment of unknown direction is never grouped', () async {
      await add(100, ist(2026, 12, 3));
      await add(100, ist(2026, 12, 4), direction: 'unknown');
      await engine.reclassify();
      expect(await suggestions(), isEmpty);
    });

    test('transfer member excluded', () async {
      final ids = await ownerExample();
      await engine.setTransfer(ids[0], isTransfer: true);
      final list = await suggestions();
      expect([for (final m in list.single.members) m.id], [ids[1], ids[2]]);
      await engine.setTransfer(ids[2], isTransfer: true);
      expect(await suggestions(), isEmpty);
    });

    test('an excluded member leaves the group', () async {
      final ids = await ownerExample();
      await engine.setExcluded(ids[2], excluded: true);
      expect([
        for (final m in (await suggestions()).single.members) m.id,
      ], ids.take(2));
    });

    test('club counts net once', () async {
      final ids = await ownerExample();
      await engine.reclassify();
      final group = (await suggestions()).single;
      await engine.clubGroup(group.id);
      final summary = await december();
      expect(summary.income, const Paise(200000));
      expect(summary.spend, const Paise(0));
      final anchor = await entry(ids[0]);
      expect(anchor.amount, const Paise(200000));
      expect(anchor.ledgerClass, LedgerClass.income);
      expect(anchor.groupStatus, GroupStatus.clubbed);
      expect(anchor.groupRole, GroupRole.anchor);
      for (final id in ids.skip(1)) {
        final member = await entry(id);
        expect(member.ledgerClass, LedgerClass.grouped);
        expect(member.groupStatus, GroupStatus.clubbed);
        expect(member.groupRole, GroupRole.member);
        // The member keeps its own amount for the group page.
        expect(member.amount, const Paise(60000));
      }
      // A clubbed group is no longer a suggestion, but its detail opens.
      expect(await suggestions(), isEmpty);
      final detail = (await engine.groupDetail(group.id))!;
      expect(
        [for (final m in detail.members) m.amount.value],
        [200000, 60000, 60000],
      );
      expect(detail.net, const Paise(200000));
    });

    test('clubbed zero-net group leaves totals', () async {
      final out = await add(600, ist(2026, 12, 3));
      final back = await add(600, ist(2026, 12, 4), direction: 'credit');
      await engine.reclassify();
      final group = (await suggestions()).single;
      expect(group.net, const Paise(0));
      expect(group.netDirection, Direction.unknown);
      await engine.clubGroup(group.id);
      final summary = await december();
      expect(summary.spend, const Paise(0));
      expect(summary.income, const Paise(0));
      final anchor = await entry(out);
      expect(anchor.amount, const Paise(0));
      expect(anchor.direction, Direction.unknown);
      expect(anchor.ledgerClass, LedgerClass.grouped);
      expect(anchor.groupRole, GroupRole.anchor);
      expect((await entry(back)).ledgerClass, LedgerClass.grouped);
      final period = await engine.periodSummary(
        ist(2026, 12, 1, 0),
        ist(2027, 1, 1, 0),
      );
      expect(period.spend, const Paise(0));
      expect(period.count, 0);
    });

    test('keep separate is remembered after reclassify', () async {
      final ids = await ownerExample();
      await engine.reclassify();
      await engine.keepSeparate((await suggestions()).single.id);
      await engine.reclassify();
      expect(await suggestions(), isEmpty);
      final e = await entry(ids.first);
      expect(e.groupId, isNull);
      expect(e.groupStatus, isNull);
      expect((await december()).income, const Paise(260000));
    });

    test('new member re-suggests', () async {
      await ownerExample();
      await engine.reclassify();
      final first = (await suggestions()).single;
      await engine.keepSeparate(first.id);
      final extra = await add(50, ist(2026, 12, 6, 10));
      await engine.reclassify();
      final again = (await suggestions()).single;
      expect(again.id, isNot(first.id));
      expect(again.members, hasLength(4));
      expect(again.members.last.id, extra);
    });

    test('unclub restores', () async {
      await ownerExample();
      await engine.reclassify();
      final id = (await suggestions()).single.id;
      await engine.clubGroup(id);
      await engine.unclub(id);
      final summary = await december();
      expect(summary.income, const Paise(260000));
      expect(summary.spend, const Paise(60000));
      // Not asked again.
      expect(await suggestions(), isEmpty);
      expect(await engine.groupDetail(id), isNotNull);
    });

    group('split or settled payments are never grouped', () {
      /// +2000, -600, +600, -100 with one person.
      Future<List<int>> four() async => [
        ...await ownerExample(),
        await add(100, ist(2026, 12, 5, 11)),
      ];

      Future<void> split(int id) =>
          engine.setSplitShare(id, splitId: 's1', myShare: const Paise(10000));

      test('a split or settled payment is never suggested', () async {
        final ids = await four();
        await engine.reclassify();
        await split(ids[1]);
        await engine.setSettlementLink(
          ids[2],
          settlementId: 'x',
          settled: const Paise(60000),
        );
        final s = (await suggestions()).single;
        expect([for (final m in s.members) m.id], [ids[0], ids[3]]);
        expect((await entry(ids[1])).groupId, isNull);
        expect((await entry(ids[2])).groupId, isNull);
      });

      test('clubbing a group that holds one is refused', () async {
        final ids = await four();
        await engine.reclassify();
        final id = (await suggestions()).single.id;
        await engine.keepSeparate(id);
        await split(ids[1]);
        await expectLater(engine.clubGroup(id), throwsArgumentError);
        await expectLater(
          engine.clubGroup(id, memberTxnIds: {ids[0], ids[1]}),
          throwsArgumentError,
        );
        // An answered group that is not clubbed keeps its payments.
        expect((await engine.groupDetail(id))!.members, hasLength(4));
      });

      test('a clubbed group cannot take one in', () async {
        final ids = await four();
        await engine.reclassify();
        final id = (await suggestions()).single.id;
        await engine.clubGroup(id, memberTxnIds: {ids[0], ids[2]});
        await split(ids[1]);
        expect(
          [for (final c in await engine.groupCandidates(id)) c.id],
          [ids[3]],
        );
        await expectLater(
          engine.editGroup(id, memberTxnIds: {ids[0], ids[1], ids[2]}),
          throwsArgumentError,
        );
      });

      test('splitting one of a waiting club takes it out', () async {
        final ids = await four();
        await engine.reclassify();
        final id = (await suggestions()).single.id;
        await engine.clubGroup(id);
        // The club waits while a payment is out, so the split is accepted.
        await engine.setExcluded(ids[3], excluded: true);
        await split(ids[1]);
        await engine.setExcluded(ids[3], excluded: false);
        final detail = (await engine.groupDetail(id))!;
        expect(
          [for (final m in detail.members) m.id],
          [ids[0], ids[2], ids[3]],
        );
        expect((await entry(ids[0])).amount, detail.net);
        expect((await entry(ids[1])).amount, const Paise(10000));
        expect((await december()).spend, const Paise(10000));
        expect((await december()).income, detail.net);
      });
    });

    group('include and exclude (#112)', () {
      Future<(List<int>, int)> clubbedPair() async {
        final ids = await ownerExample();
        await engine.reclassify();
        final id = (await suggestions()).single.id;
        await engine.clubGroup(id, memberTxnIds: {ids[0], ids[1]});
        return (ids, id);
      }

      test('club only the chosen payments; the rest counts normally', () async {
        final (ids, id) = await clubbedPair();
        final summary = await december();
        // +2000 and -600 net to 1400 in; the other +600 counts on its own.
        expect(summary.income, const Paise(200000));
        expect(summary.spend, const Paise(0));
        final anchor = await entry(ids[0]);
        expect(anchor.amount, const Paise(140000));
        expect(anchor.groupRole, GroupRole.anchor);
        expect((await entry(ids[1])).ledgerClass, LedgerClass.grouped);
        final left = await entry(ids[2]);
        expect(left.ledgerClass, LedgerClass.income);
        expect(left.groupId, isNull);
        final detail = (await engine.groupDetail(id))!;
        expect([for (final m in detail.members) m.id], [ids[0], ids[1]]);
        expect(detail.net, const Paise(140000));
        expect(await suggestions(), isEmpty);
      });

      test('the chosen set survives reclassify, not re-suggested', () async {
        final (ids, id) = await clubbedPair();
        await engine.reclassify();
        await engine.reclassify();
        expect(await suggestions(), isEmpty);
        expect((await december()).income, const Paise(200000));
        expect((await entry(ids[0])).groupId, id);
        expect((await entry(ids[2])).groupId, isNull);
      });

      test('a later payment with the same person is not suggested', () async {
        await clubbedPair();
        await add(50, ist(2026, 12, 6, 10), direction: 'credit');
        await engine.reclassify();
        expect(await suggestions(), isEmpty);
      });

      test('club validates the chosen set', () async {
        final ids = await ownerExample();
        await engine.reclassify();
        final id = (await suggestions()).single.id;
        expect(
          () => engine.clubGroup(id, memberTxnIds: {ids[0]}),
          throwsArgumentError,
        );
        expect(
          () => engine.clubGroup(id, memberTxnIds: {ids[0], 999}),
          throwsArgumentError,
        );
        expect(
          () => engine.clubGroup(99, memberTxnIds: {1, 2}),
          throwsArgumentError,
        );
        expect((await suggestions()).single.id, id);
      });

      test('a chosen set replaces an answered group with its set', () async {
        final ids = await ownerExample();
        await engine.setExcluded(ids[2], excluded: true);
        final old = (await suggestions()).single.id;
        await engine.keepSeparate(old);
        await engine.setExcluded(ids[2], excluded: false);
        final fresh = (await suggestions()).single.id;
        await engine.clubGroup(fresh, memberTxnIds: {ids[0], ids[1]});
        expect(await engine.groupDetail(old), isNull);
        expect((await entry(ids[0])).groupId, fresh);
      });

      test('edit adds a payment and recomputes the net', () async {
        final (ids, id) = await clubbedPair();
        await engine.editGroup(id, memberTxnIds: ids.toSet());
        final anchor = await entry(ids[0]);
        expect(anchor.amount, const Paise(200000));
        expect((await entry(ids[2])).ledgerClass, LedgerClass.grouped);
        expect((await december()).income, const Paise(200000));
      });

      test('edit removes a payment; one direction is fine', () async {
        final ids = await ownerExample();
        await engine.reclassify();
        final id = (await suggestions()).single.id;
        await engine.clubGroup(id);
        await engine.editGroup(id, memberTxnIds: {ids[0], ids[2]});
        final anchor = await entry(ids[0]);
        expect(anchor.amount, const Paise(260000));
        expect(anchor.direction, Direction.credit);
        final out = await entry(ids[1]);
        expect(out.ledgerClass, LedgerClass.spend);
        expect(out.groupId, isNull);
        final summary = await december();
        expect(summary.income, const Paise(260000));
        expect(summary.spend, const Paise(60000));
      });

      test('removing down to one payment unclubs', () async {
        final (ids, id) = await clubbedPair();
        await engine.editGroup(id, memberTxnIds: {ids[0]});
        final summary = await december();
        expect(summary.income, const Paise(260000));
        expect(summary.spend, const Paise(60000));
        // Counted on their own again; the group is kept as answered, and the
        // full set the owner first saw is offered anew.
        expect((await entry(ids[0])).groupStatus, GroupStatus.suggested);
        expect((await suggestions()).single.id, isNot(id));
        await engine.reclassify();
        expect(await suggestions(), hasLength(1));
        expect(await engine.groupDetail(id), isNotNull);
      });

      test('edit validates', () async {
        final (ids, id) = await clubbedPair();
        expect(
          () => engine.editGroup(id, memberTxnIds: {ids[0], 999}),
          throwsArgumentError,
        );
        expect(
          () => engine.editGroup(99, memberTxnIds: ids.toSet()),
          throwsArgumentError,
        );
        await engine.unclub(id);
        expect(
          () => engine.editGroup(id, memberTxnIds: ids.toSet()),
          throwsArgumentError,
        );
      });

      test('candidates: same person within 7 days, not in a club', () async {
        final (ids, id) = await clubbedPair();
        final near = await add(70, ist(2026, 12, 10, 10));
        await add(70, ist(2026, 12, 20, 10));
        await add(70, ist(2026, 12, 4, 11), who: 'OTHER ONE');
        final taken = await add(90, ist(2026, 12, 8, 10), who: 'ZED');
        await add(90, ist(2026, 12, 8, 11), who: 'ZED', direction: 'credit');
        await engine.reclassify();
        await engine.clubGroup((await suggestions()).single.id);
        final candidates = await engine.groupCandidates(id);
        expect([for (final c in candidates) c.id], [ids[2], near]);
        expect(candidates.first.amount, const Paise(60000));
        expect(
          candidates.every((c) => c.id != taken && c.groupId == null),
          isTrue,
        );
        expect(await engine.groupCandidates(99), isEmpty);
      });
    });

    test(
      'an answered group survives its payment leaving and returning',
      () async {
        final ids = await ownerExample();
        await engine.reclassify();
        await engine.clubGroup((await suggestions()).single.id);
        await engine.setExcluded(ids[2], excluded: true);
        expect((await december()).income, const Paise(260000 - 60000));
        await engine.setExcluded(ids[2], excluded: false);
        expect((await december()).income, const Paise(200000));
      },
    );

    test('a suggestion that is no longer found is dropped', () async {
      final ids = await ownerExample();
      await engine.reclassify();
      final id = (await suggestions()).single.id;
      await engine.setExcluded(ids[1], excluded: true);
      await engine.setExcluded(ids[2], excluded: true);
      expect(await suggestions(), isEmpty);
      expect(await engine.groupDetail(id), isNull);
    });

    test('unknown group id', () async {
      expect(await engine.groupDetail(99), isNull);
      expect(() => engine.clubGroup(99), throwsArgumentError);
      expect(() => engine.keepSeparate(99), throwsArgumentError);
      expect(() => engine.unclub(99), throwsArgumentError);
    });

    test('deleting a member removes its groups', () async {
      final ids = await ownerExample();
      await engine.reclassify();
      final id = (await suggestions()).single.id;
      await engine.database.deleteTransactions([ids[1]]);
      expect(await engine.groupDetail(id), isNull);
    });

    test('a ledger without a classification shows no group', () async {
      final id = await add(100, ist(2026, 12, 3));
      final e = (await engine.watchLedger().first).singleWhere(
        (e) => e.id == id,
      );
      expect(e.groupId, isNull);
    });

    group('effective amounts', () {
      /// Debit 1000 then credit 400 with one payee: a net spend of 600.
      Future<void> netSpend({int day = 3, String who = 'RAVI'}) async {
        await add(1000, ist(2026, 12, day, 9, 30), who: who);
        await add(400, ist(2026, 12, day, 11), direction: 'credit', who: who);
      }

      Future<void> club() async {
        for (final s in await suggestions()) {
          await engine.clubGroup(s.id);
        }
      }

      final from = ist(2026, 12, 1, 0);
      final to = ist(2027, 1, 1, 0);

      test('summaries, top spends, heatmap and daily spend', () async {
        await netSpend();
        await engine.reclassify();
        await club();
        final period = await engine.periodSummary(from, to);
        expect(period.spend, const Paise(60000));
        expect(period.income, const Paise(0));
        expect(period.count, 1);
        expect(period.byDay[2], const Paise(60000));
        final top = await engine.topSpends(from, to);
        expect(top.single.total, const Paise(60000));
        expect(top.single.count, 1);
        final heat = await engine.spendHeatmap(from, to);
        final cells = [for (final row in heat) ...row];
        expect(cells.fold<int>(0, (a, p) => a + p.value), 60000);
        final daily = await engine.dailySpend(from, to);
        expect(daily.values.single, const Paise(60000));
        final month = await december();
        expect(month.spend, const Paise(60000));
        expect(month.income, const Paise(0));
      });

      test('compare reads both sides effectively', () async {
        await netSpend();
        await engine.reclassify();
        await club();
        final cmp = await engine.compare(
          (fromUtc: from, toUtc: to),
          (fromUtc: ist(2026, 11, 1, 0), toUtc: from),
        );
        expect(cmp.a.spend, const Paise(60000));
        expect(cmp.b.spend, const Paise(0));
      });

      test('budgets use the net', () async {
        await netSpend();
        await engine.setBudget(monthlyPaise: 100000);
        await engine.reclassify();
        var usage = (await engine.budgetUsage(2026, 12)).single;
        expect(usage.spent, const Paise(100000));
        await club();
        usage = (await engine.budgetUsage(2026, 12)).single;
        expect(usage.spent, const Paise(60000));
      });

      test('recurring uses the net', () async {
        for (final month in [9, 10, 11]) {
          await add(1500, ist(2026, month, 3), who: 'LANDLORD');
          await add(
            500,
            ist(2026, month, 4),
            direction: 'credit',
            who: 'LANDLORD',
          );
        }
        await engine.reclassify();
        await club();
        // A fixed clock: recurring drops payees not seen within 35 days.
        final rent = (await engine.recurring(
          nowUtc: DateTime.utc(2026, 11, 20),
        )).single;
        expect(rent.amount, const Paise(100000));
      });

      test('salary cycles use the net', () async {
        for (final month in [6, 7, 8]) {
          await add(
            50000,
            ist(2026, month, 1),
            direction: 'credit',
            who: 'ACME PAYROLL',
          );
          await add(5000, ist(2026, month, 2), who: 'ACME PAYROLL');
        }
        await engine.reclassify();
        await club();
        final cycles = await engine.salaryCycles(nowUtc: ist(2026, 12, 1));
        expect(cycles, isNotEmpty);
        expect({for (final c in cycles) c.amount}, {const Paise(4500000)});
      });

      test('savings tips income uses the net', () async {
        await add(50000, ist(2026, 11, 3), direction: 'credit', who: 'ACME');
        await add(5000, ist(2026, 11, 4), who: 'ACME');
        await engine.reclassify();
        await club();
        final report = await engine.savingsTips(ist(2026, 12, 8));
        expect(report, isNotNull);
      });
    });
  });

  group('a stored club with a split payment', () {
    late Directory dir;

    setUp(() => dir = Directory.systemTemp.createTempSync('fincy_club'));
    tearDown(() => dir.deleteSync(recursive: true));

    Future<FincyEngine> open() => FincyEngine.open(
      executor: NativeDatabase(File('${dir.path}/fincy.db')),
      parserBundleJson: bundleJson(),
      merchantsJson: merchantsJson(),
      shopWordsJson: shopWordsJson(),
      fingerprintKey: List<int>.generate(32, (i) => i),
    );

    /// Clubs [payments] (rupees, credits positive), then stores a split of
    /// the second one the way an older version allowed, and opens again.
    Future<(FincyEngine, List<int>, int)> stored(List<int> payments) async {
      var engine = await open();
      final db = engine.database;
      final ids = [
        for (final (i, rupees) in payments.indexed)
          await db
              .into(db.transactions)
              .insert(
                TransactionsCompanion.insert(
                  amountPaise: rupees.abs() * 100,
                  direction: rupees < 0 ? 'debit' : 'credit',
                  ledgerClass: rupees < 0 ? 'spend' : 'income',
                  occurredAt: ist(2026, 12, 3 + i),
                  bank: 'HDFC',
                  method: 'upi',
                  counterparty: const Value('ASHA RAO'),
                ),
              ),
      ];
      await engine.reclassify();
      final id = (await engine.watchLinkSuggestions().first).single.id;
      await engine.clubGroup(id);
      await db
          .into(db.userDecisions)
          .insert(
            UserDecisionsCompanion.insert(
              txnId: ids[1],
              kind: 'splitShare',
              value: '10000:s1',
              decidedAt: ist(2026, 12, 10),
            ),
          );
      await engine.close();
      engine = await open();
      addTearDown(engine.close);
      return (engine, ids, id);
    }

    test('totals are right on the first read, and the split stays', () async {
      final (engine, ids, id) = await stored([2000, -600, -500]);
      final month = await engine.monthSummary(2026, 12);
      // +2000 and -500 net to 1500 in; the split counts its share of 100.
      expect(month.income, const Paise(150000));
      expect(month.spend, const Paise(10000));
      final ledger = await engine.watchLedger().first;
      int total(LedgerClass c) => ledger
          .where((e) => e.ledgerClass == c)
          .fold(0, (sum, e) => sum + e.amount.value);
      expect(total(LedgerClass.income), month.income.value);
      expect(total(LedgerClass.spend), month.spend.value);
      final detail = (await engine.groupDetail(id))!;
      expect([for (final m in detail.members) m.id], [ids[0], ids[2]]);
      expect(detail.net, month.income);
      final split = ledger.firstWhere((e) => e.id == ids[1]);
      expect(split.splitId, 's1');
      expect(split.groupId, isNull);
    });

    test('a club with one payment left is gone', () async {
      final (engine, ids, id) = await stored([2000, -600]);
      final month = await engine.monthSummary(2026, 12);
      expect(month.income, const Paise(200000));
      expect(month.spend, const Paise(10000));
      expect(await engine.groupDetail(id), isNull);
    });
  });
}
