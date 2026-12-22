import 'dart:io';

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/classify/classifier.dart' show payeeKeyOf;
import 'package:fincy_engine/src/classify/merchants.dart' show categoryKeys;
import 'package:fincy_engine/src/classify/today_payments.dart';
import 'package:fincy_engine/src/store/database.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  // 2026-12-10 11:30 IST.
  final now = DateTime.utc(2026, 12, 10, 6);
  DateTime clock() => now;

  // An IST wall-clock time on 2026-12-10, as UTC.
  DateTime ist(int hour, int minute, [int second = 0, int day = 10]) =>
      DateTime.utc(
        2026,
        12,
        day,
        hour,
        minute,
        second,
      ).subtract(const Duration(hours: 5, minutes: 30));

  group('buildTodayPayments', () {
    LedgerEntry e(
      int id, {
      String? payee,
      DateTime? at,
      LedgerClass cls = LedgerClass.spend,
      CategorySource source = CategorySource.none,
      String category = 'other',
      bool excluded = false,
      GroupStatus? groupStatus,
      GroupRole? groupRole,
      bool manual = false,
    }) => LedgerEntry(
      id: id,
      amount: Paise(id * 100),
      direction: Direction.debit,
      ledgerClass: cls,
      occurredAt: at ?? ist(10, 0),
      bank: 'HDFC',
      method: PaymentMethod.upi,
      counterparty: payee,
      category: category,
      categorySource: source,
      excluded: excluded,
      groupStatus: groupStatus,
      groupRole: groupRole,
      channels: manual ? const {} : const {Channel.sms},
    );

    List<TodayPayment> build(
      List<LedgerEntry> entries, {
      Set<int> handled = const {},
      Set<int> notified = const {},
      Map<int, DateTime> snoozes = const {},
      DateTime? at,
    }) => buildTodayPayments(
      words: loadShopWords(),
      entries: entries,
      handled: handled,
      notified: notified,
      snoozes: snoozes,
      payeeKeys: {
        for (final e in entries)
          e.id: ?payeeKeyOf(upiId: e.upiId, counterparty: e.counterparty),
      },
      categoryKeys: categoryKeys,
      now: at ?? now,
    );

    test('only today spend payments', () {
      final list = build([
        e(1, payee: 'Raju Kirana'),
        e(2, payee: 'Yesterday', at: ist(23, 59, 0, 9)),
        e(3, payee: 'Credit', cls: LedgerClass.income),
        e(4, payee: 'Self', cls: LedgerClass.transfer),
        e(5, payee: 'Gone', excluded: true),
        e(
          6,
          payee: 'Club',
          groupStatus: GroupStatus.clubbed,
          groupRole: GroupRole.member,
        ),
      ]);
      expect(list.map((p) => p.entry.id), [1]);
    });

    test('IST day edges', () {
      final midnight = ist(0, 0, 30);
      final list = build([
        e(1, payee: 'Late', at: ist(23, 59, 59, 9)),
        e(2, payee: 'Early', at: ist(0, 0, 10)),
      ], at: midnight);
      expect(list.map((p) => p.entry.id), [2]);
    });

    test('a one-payment question per payment', () {
      final p = build([e(7, payee: 'Raju Kirana')]).single;
      expect(p.question.key, 'txn:7');
      expect(p.question.rulePattern, 'raju kirana');
      expect(p.question.txnIds, [7]);
      expect(p.question.count, 1);
      expect(p.question.totalPaise, 700);
      expect(p.question.guess, 'groceries');
      expect(p.question.guessReason, GuessReason.shopWord);
      expect(p.question.guessWord, 'Kirana');
      expect(p.question.likely.first, 'groceries');
      expect(p.question.likely, hasLength(4));
      expect(p.sorted, isFalse);
      expect(p.source, CategorySource.none);
    });

    test('a hand-added entry has no rule pattern', () {
      // Its payee is only the label it was given: a rule on it would change
      // every entry with that label.
      final manual = build([e(1, payee: 'Food', manual: true)]).single;
      expect(manual.question.rulePattern, isNull);
    });

    test('no payee means no rule pattern', () {
      expect(build([e(1)]).single.question.rulePattern, isNull);
    });

    test('a sorted payment has no guess and lists its category first', () {
      final p = build([
        e(
          1,
          payee: 'Raju Kirana',
          source: CategorySource.userRule,
          category: 'fuel',
        ),
      ]).single;
      expect(p.sorted, isTrue);
      expect(p.source, CategorySource.userRule);
      expect(p.category, 'fuel');
      expect(p.question.guess, isNull);
      expect(p.question.guessReason, GuessReason.none);
      expect(p.question.guessWord, isNull);
      expect(p.question.likely.first, 'fuel');
    });

    test('handled are dropped, notified and snoozed are flagged', () {
      final list = build(
        [e(1, payee: 'A'), e(2, payee: 'B'), e(3, payee: 'C')],
        handled: {1},
        notified: {2},
        snoozes: {3: now},
      );
      expect(list.map((p) => p.entry.id), [2, 3]);
      expect(list.map((p) => p.notified), [true, false]);
      expect(list.map((p) => p.snoozed), [false, true]);
      expect(list.last.question.snoozed, isTrue);
    });

    test('newest first, then snoozed oldest snooze first', () {
      final list = build(
        [
          e(1, payee: 'A', at: ist(9, 0)),
          e(2, payee: 'B', at: ist(10, 0)),
          e(3, payee: 'C', at: ist(11, 0)),
          e(4, payee: 'D', at: ist(8, 0)),
          e(5, payee: 'E', at: ist(10, 0)),
        ],
        snoozes: {3: now.add(const Duration(minutes: 5)), 4: now, 1: now},
      );
      // Unsnoozed: 5 and 2 tie on time (higher id first). Snoozed: 1 and 4
      // tie on time (lower id first), then 3.
      expect(list.map((p) => p.entry.id), [5, 2, 1, 4, 3]);
    });

    test('isTodayPayment ignores handled marks', () {
      expect(isTodayPayment(e(1), now), isTrue);
      expect(isTodayPayment(e(1, at: ist(23, 0, 0, 9)), now), isFalse);
    });
  });

  group('FincyEngine today payments', () {
    late FincyEngine engine;
    late FincyDatabase db;

    setUp(() async {
      engine = await openTestEngine();
      db = engine.database;
    });
    tearDown(() => engine.close());

    Future<int> addSpend(String payee, {DateTime? at}) => db
        .into(db.transactions)
        .insert(
          TransactionsCompanion.insert(
            amountPaise: 30000,
            direction: Direction.debit.name,
            ledgerClass: LedgerClass.spend.name,
            occurredAt: at ?? ist(10, 0),
            bank: 'HDFC',
            counterparty: Value(payee),
            method: PaymentMethod.upi.name,
          ),
        );

    Future<List<int>> today() async => [
      for (final p in await engine.watchTodayPayments(now: clock).first)
        p.entry.id,
    ];

    test('a payment sorted by a rule is still listed', () async {
      final id = await addSpend('Raju Kirana');
      await db
          .into(db.categoryRules)
          .insert(
            CategoryRulesCompanion.insert(
              pattern: 'raju kirana',
              category: 'food',
              source: 'you',
            ),
          );
      await engine.reclassify();
      final p = (await engine.watchTodayPayments(now: clock).first).single;
      expect(p.entry.id, id);
      expect(p.sorted, isTrue);
      expect(p.source, CategorySource.userRule);
      expect(p.category, 'food');
      expect(p.question.guess, isNull);
    });

    test('markHandled hides, clearHandled restores', () async {
      for (final how in HandledHow.values) {
        final id = await addSpend('Shop ${how.name}');
        expect(await today(), contains(id));
        await engine.markHandled(id, how);
        expect(await today(), isNot(contains(id)));
        final row = await (db.select(
          db.paymentPrompts,
        )..where((p) => p.txnId.equals(id))).getSingle();
        expect(row.handledHow, how.name);
        await engine.clearHandled(id);
        expect(await today(), contains(id));
      }
    });

    test('paymentById: listed, handled, earlier day, missing', () async {
      final a = await addSpend('Raju Kirana');
      final old = await addSpend('Old Shop', at: ist(10, 0, 0, 8));
      expect((await engine.paymentById(a, now: clock))!.entry.id, a);
      await engine.markHandled(a, HandledHow.sorted);
      expect((await engine.paymentById(a, now: clock))!.question.txnIds, [a]);
      final p = (await engine.paymentById(old, now: clock))!;
      expect(p.entry.id, old);
      expect(p.question.likely, hasLength(4));
      // Added by hand (no message behind it), so nothing to remember.
      expect(p.question.rulePattern, isNull);
      expect(await engine.paymentById(9999, now: clock), isNull);
    });

    test('clearHandled on an unmarked payment writes nothing', () async {
      final id = await addSpend('Shop');
      await engine.clearHandled(id);
      expect(await db.select(db.paymentPrompts).get(), isEmpty);
    });

    test('snoozeToday moves to the back', () async {
      final a = await addSpend('A', at: ist(9, 0));
      final b = await addSpend('B', at: ist(10, 0));
      final c = await addSpend('C', at: ist(11, 0));
      expect(await today(), [c, b, a]);
      await engine.snoozeToday(c);
      expect(await today(), [b, a, c]);
      final list = await engine.watchTodayPayments(now: clock).first;
      expect(list.map((p) => p.snoozed), [false, false, true]);
    });

    test('alertPlan tracks new, shown and cleared payments', () async {
      final a = await addSpend('A');
      final b = await addSpend('B');
      final old = await addSpend('Old', at: ist(22, 0, 0, 9));
      var plan = await engine.alertPlan(now: clock);
      expect(plan.show.map((p) => p.entry.id), unorderedEquals([a, b]));
      expect(plan.newIds, unorderedEquals([a, b]));
      expect(plan.clear, isEmpty);

      await engine.markNotified([a, b, old]);
      plan = await engine.alertPlan(now: clock);
      expect(plan.newIds, isEmpty);
      expect(plan.show, hasLength(2));
      expect(plan.clear, [old]);

      await engine.markHandled(a, HandledHow.yes);
      plan = await engine.alertPlan(now: clock);
      expect(plan.show.map((p) => p.entry.id), [b]);
      expect(plan.clear, unorderedEquals([a, old]));

      await engine.markCleared([a, old]);
      plan = await engine.alertPlan(now: clock);
      expect(plan.clear, isEmpty);
    });

    // #73: the user knows about an entry they have just typed.
    test('a hand-added entry is listed but never alerted', () async {
      final typed = await engine.addManualExpense(
        amount: const Paise(5000),
        occurredAt: ist(10, 0),
        label: 'Chai',
      );
      final message = await addSpend('Shop');
      final plan = await engine.alertPlan(now: clock);
      expect(plan.newIds, [message]);
      expect(plan.clear, isEmpty);
      expect(await today(), contains(typed));
    });

    test('a handled payment that was never notified is not cleared', () async {
      final a = await addSpend('A');
      await engine.markHandled(a, HandledHow.split);
      final plan = await engine.alertPlan(now: clock);
      expect(plan.newIds, isEmpty);
      expect(plan.clear, isEmpty);
    });

    test('deleting a payment drops its prompt row', () async {
      final a = await addSpend('A');
      await engine.markNotified([a]);
      await db.deleteTransactions([a]);
      expect(await db.select(db.paymentPrompts).get(), isEmpty);
    });

    group('category writes', () {
      Future<PaymentPromptRow?> prompt(int id) => (db.select(
        db.paymentPrompts,
      )..where((p) => p.txnId.equals(id))).getSingleOrNull();

      test('setCategory marks handled', () async {
        final id = await addSpend('Shop');
        await engine.setCategory(id, 'food');
        expect((await prompt(id))!.handledHow, HandledHow.sorted.name);
        expect(await today(), isEmpty);
      });

      test('clearCategory clears handled', () async {
        final id = await addSpend('Shop');
        await engine.setCategory(id, 'food');
        await engine.clearCategory(id);
        expect((await prompt(id))!.handledAt, isNull);
        expect(await today(), [id]);
      });

      test('clearCategory keeps a split or confirmed mark', () async {
        final id = await addSpend('Shop');
        await engine.setCategory(id, 'food');
        // The user then splits it: the handled mark is no longer `sorted`.
        await engine.markHandled(id, HandledHow.split);
        await engine.clearCategory(id);
        expect((await prompt(id))!.handledHow, HandledHow.split.name);
        expect(await today(), isEmpty);
      });

      test('upsertRule with handledTxnId marks that payment and every other '
          'today payment of the payee', () async {
        final a = await addSpend('Raju Kirana');
        final b = await addSpend('Raju Kirana');
        final c = await addSpend('Mohan Stall');
        final yesterday = await addSpend('Raju Kirana', at: ist(22, 0, 0, 9));
        await engine.upsertRule(
          'raju kirana',
          'food',
          handledTxnId: a,
          now: clock,
        );
        expect((await prompt(a))!.handledHow, HandledHow.sorted.name);
        expect((await prompt(b))!.handledHow, HandledHow.sorted.name);
        expect(await prompt(c), isNull);
        expect(await prompt(yesterday), isNull);
        expect(await today(), [c]);
        // Without a handled id nothing is marked.
        await engine.upsertRule('mohan stall', 'groceries', now: clock);
        expect(await prompt(c), isNull);
      });

      test('upsertRule leaves a payment the user split alone', () async {
        final a = await addSpend('Raju Kirana');
        final b = await addSpend('Raju Kirana');
        await engine.markHandled(b, HandledHow.split);
        await engine.upsertRule(
          'raju kirana',
          'food',
          handledTxnId: a,
          now: clock,
        );
        expect((await prompt(b))!.handledHow, HandledHow.split.name);
      });

      Future<Map<int, String>> categories() async => {
        for (final e in await engine.watchLedger().first) e.id: e.category,
      };

      test('an "always" answer replaces the just-this choice of the corrected '
          'payment only', () async {
        final a = await addSpend('Raju Kirana');
        final b = await addSpend('Raju Kirana');
        final c = await addSpend('Raju Kirana');
        await engine.setCategory(a, 'food');
        await engine.setCategory(b, 'food');
        await engine.upsertRule('raju kirana', 'groceries', correctedTxnId: a);
        expect(await categories(), {a: 'groceries', b: 'food', c: 'groceries'});
        // It follows the rule from now on, as any other payment of the payee.
        await engine.upsertRule('raju kirana', 'shopping');
        expect(await categories(), {a: 'shopping', b: 'food', c: 'shopping'});
        // The today answer corrects the payment it was given for.
        await engine.upsertRule('raju kirana', 'travel', handledTxnId: b);
        expect((await categories())[b], 'travel');
      });

      test(
        'a payment the rule cannot match takes the category itself',
        () async {
          final a = await addSpend('Raju Kirana');
          await engine.setCategory(a, 'food');
          // The payee shown can come from a scan; rules match the stored row.
          await engine.upsertRule('raju@upi', 'groceries', correctedTxnId: a);
          expect((await categories())[a], 'groceries');
        },
      );

      Future<String?> choice(int id) async => (await (db.select(
        db.userDecisions,
      )..where((d) => d.txnId.equals(id))).getSingleOrNull())?.value;

      test('restoreAnswer removes a rule answer that had nothing before '
          'it', () async {
        final a = await addSpend('Raju Kirana');
        final b = await addSpend('Raju Kirana');
        final before = await engine.captureAnswer(
          a,
          pattern: 'raju kirana',
          now: clock,
        );
        await engine.upsertRule(
          'raju kirana',
          'food',
          handledTxnId: a,
          now: clock,
        );
        await engine.restoreAnswer(before);
        expect(await engine.rules(), isEmpty);
        expect((await prompt(a))!.handledAt, isNull);
        expect((await prompt(b))!.handledAt, isNull);
        expect(await today(), unorderedEquals([a, b]));
      });

      test('restoreAnswer puts back the earlier rule, choice and marks, and '
          'keeps a later split', () async {
        final a = await addSpend('Raju Kirana');
        final b = await addSpend('Raju Kirana');
        await engine.upsertRule('raju kirana', 'shopping');
        await engine.setCategory(a, 'food');
        await engine.markHandled(a, HandledHow.yes);
        final before = await engine.captureAnswer(
          a,
          pattern: 'raju kirana',
          now: clock,
        );
        await engine.upsertRule(
          'raju kirana',
          'travel',
          handledTxnId: a,
          now: clock,
        );
        expect(await choice(a), isNull);
        await engine.markHandled(b, HandledHow.split);
        await engine.restoreAnswer(before);
        expect((await engine.rules()).single.category, 'shopping');
        expect(await choice(a), 'food');
        expect((await prompt(a))!.handledHow, HandledHow.yes.name);
        expect((await prompt(b))!.handledHow, HandledHow.split.name);
      });

      test('removeRule removes the rule', () async {
        await engine.upsertRule('raju kirana', 'food');
        await engine.removeRule('Raju Kirana');
        expect(await engine.rules(), isEmpty);
      });
    });
  });

  test('notifyExternalWrite re-emits watchTodayPayments', () async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final dir = Directory.systemTemp.createTempSync('fincy_ext');
    final file = File('${dir.path}/db.sqlite');
    Future<FincyEngine> open() => FincyEngine.open(
      executor: NativeDatabase(file),
      parserBundleJson: bundleJson(),
      merchantsJson: merchantsJson(),
      shopWordsJson: shopWordsJson(),
      fingerprintKey: List<int>.generate(32, (i) => i),
    );
    final first = await open();
    final second = await open();
    addTearDown(() async {
      await first.close();
      await second.close();
      dir.deleteSync(recursive: true);
    });
    final id = await first.database
        .into(first.database.transactions)
        .insert(
          TransactionsCompanion.insert(
            amountPaise: 30000,
            direction: Direction.debit.name,
            ledgerClass: LedgerClass.spend.name,
            occurredAt: ist(10, 0),
            bank: 'HDFC',
            method: PaymentMethod.upi.name,
          ),
        );
    final emissions = <List<TodayPayment>>[];
    final sub = first.watchTodayPayments(now: clock).listen(emissions.add);
    addTearDown(sub.cancel);
    await pumpEventQueue();
    expect(emissions.last, hasLength(1));

    await second.markHandled(id, HandledHow.yes);
    first.notifyExternalWrite();
    await pumpEventQueue();
    expect(emissions.last, isEmpty);
  });
}
