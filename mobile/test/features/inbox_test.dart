import 'dart:async';

import 'package:fincy/app/clock.dart';
import 'package:fincy/app/local_data.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/inbox/inbox_page.dart';
import 'package:fincy/features/inbox/inbox_store.dart';
import 'package:fincy/features/linked/linked_group_page.dart';
import 'package:fincy/features/transaction/original_sms.dart';
import 'package:fincy/features/transaction/transaction_page.dart';
import 'package:fincy/features/transaction/txn_tile.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../support/entries.dart';
import '../support/profile_harness.dart' show settleReal;
import '../support/pump_fincy.dart' show smallPhone;
import '../support/shell_harness.dart';

final _now = DateTime.utc(2026, 12, 8, 16, 20);

/// An entry whose time follows its id, a second apart from 16:12 UTC.
LedgerEntry _e({
  required int id,
  int paise = 48600,
  Direction direction = Direction.debit,
  String? counterparty = 'Swiggy',
  String? upiId,
}) => entry(
  id: id,
  paise: paise,
  direction: direction,
  counterparty: counterparty,
  upiId: upiId,
  at: DateTime.utc(2026, 12, 8, 16, 12).add(Duration(seconds: id)),
);

final _at = DateTime.utc(2026, 12, 9, 6);

Override _ledger(Stream<List<LedgerEntry>> s) =>
    ledgerProvider.overrideWith((ref) => s);

class _Read extends Notifier<int> {
  @override
  int build() => 0;

  void next() => state++;
}

final _field = find.byKey(const ValueKey('list-search'));
final _none = find.byKey(const ValueKey('list-search-none'));

void main() {
  group('store', () {
    test('adds notices newest first and counts the unread', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final inbox = c.read(inboxProvider.notifier);
      inbox.add(kind: InboxKind.budget, at: _at, title: 'a', body: 'b');
      inbox.add(kind: InboxKind.security, at: _at, title: 'c', body: 'd');
      expect(c.read(inboxProvider).map((i) => i.title), ['c', 'a']);
      expect(c.read(inboxUnreadProvider), 2);

      inbox.markRead(c.read(inboxProvider).last.id);
      expect(c.read(inboxUnreadProvider), 1);
      inbox.markAllRead();
      expect(c.read(inboxUnreadProvider), 0);
      inbox.clear();
      expect(c.read(inboxProvider), isEmpty);
    });

    test('keeps only the newest $inboxLimit', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final inbox = c.read(inboxProvider.notifier);
      for (var i = 0; i < inboxLimit + 5; i++) {
        inbox.add(kind: InboxKind.split, at: _at, title: '$i', body: '');
      }
      final items = c.read(inboxProvider);
      expect(items, hasLength(inboxLimit));
      expect(items.first.title, '${inboxLimit + 4}');
    });

    test('a new ledger entry becomes a payment notice', () async {
      final ledger = Stream.fromIterable([
        [_e(id: 1)],
        [
          _e(id: 2, counterparty: null, upiId: 'a@b'),
          _e(id: 3, direction: Direction.credit, paise: 5000),
          _e(id: 1),
        ],
      ]);
      final c = ProviderContainer(
        overrides: [
          _ledger(ledger),
          clockSourceProvider.overrideWithValue(() => _now),
        ],
      );
      addTearDown(c.dispose);
      c.listen(inboxProvider, (_, _) {});
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      final items = c.read(inboxProvider);
      expect(items.map((i) => i.kind), everyElement(InboxKind.payment));
      expect(items.map((i) => i.entry!.payeeLabel.name), ['a@b', 'Swiggy']);
      expect(items.map((i) => i.received), [false, true]);
    });

    test('only spend and income are announced', () async {
      final at = DateTime.utc(2026, 12, 8, 16, 15);
      LedgerEntry e(int id, LedgerClass c) => entry(
        id: id,
        ledgerClass: c,
        at: at.add(Duration(seconds: id)),
      );
      final ledger = Stream.fromIterable([
        <LedgerEntry>[],
        [
          e(1, LedgerClass.spend),
          e(2, LedgerClass.transfer),
          e(3, LedgerClass.needsReview),
          e(4, LedgerClass.grouped),
          e(5, LedgerClass.income),
        ],
      ]);
      final c = ProviderContainer(
        overrides: [
          _ledger(ledger),
          clockSourceProvider.overrideWithValue(() => _now),
        ],
      );
      addTearDown(c.dispose);
      c.listen(inboxProvider, (_, _) {});
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      final items = c.read(inboxProvider);
      expect(
        {for (final i in items) i.entry!.id: i.received},
        {1: false, 5: true},
      );
    });
  });

  group('a wipe', () {
    // The patterns are read again after the wipe; until that read answers,
    // the provider still carries the old user's candidates.
    shellTest('keeps the old user out while patterns are re-read', (
      tester,
    ) async {
      const candidate = PatternCandidate(
        id: 'p1',
        kind: PatternKind.recurring,
        rule: null,
        category: 'rent',
        status: PatternStatus.suggested,
        evidence: 4,
        facts: {'count': 4, 'minPaise': 1500000, 'maxPaise': 1500000},
      );
      final reads = <Stream<List<PatternCandidate>>>[
        Stream.value([candidate]),
        // A read that has not answered yet.
        StreamController<List<PatternCandidate>>().stream,
        Stream.value([candidate]),
      ];
      final read = NotifierProvider<_Read, int>(_Read.new);
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        reducedMotion: true,
        initialLocation: '/inbox',
        overrides: [
          patternsProvider.overrideWith((ref) => reads[ref.watch(read)]),
        ],
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(InboxPage)),
      );
      expect(container.read(inboxProvider), hasLength(1));

      await tester.runAsync(
        () => container.read(FutureProvider<void>(wipeLocalData).future),
      );
      await tester.pump();
      // The emptied ledger starts a new read; it still carries A's.
      container.read(read.notifier).next();
      await settleReal(tester);
      expect(container.read(inboxProvider), isEmpty);
      expect(find.text('All caught up'), findsOneWidget);

      // The next user's own candidate is announced, even under the same id.
      container.read(read.notifier).next();
      await settleReal(tester);
      expect(container.read(inboxProvider), hasLength(1));
    });

    shellTest('forgets which message backs a payment', (tester) async {
      var sms = SourceSmsRef(inboxId: 1, receivedAt: _at);
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        overrides: [sourceSmsProvider.overrideWith((ref, id) async => sms)],
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(Scaffold).first),
      );
      Future<int?> source() async => (await tester.runAsync(
        () => container.read(sourceSmsProvider(1).future),
      ))?.inboxId;
      expect(await source(), 1);
      // Ledger ids start again after a wipe.
      sms = SourceSmsRef(inboxId: 2, receivedAt: _at);
      await tester.runAsync(
        () => container.read(FutureProvider<void>(wipeLocalData).future),
      );
      expect(await source(), 2);
    });
  });

  group('screen', () {
    shellTest('empty: says all caught up and offers no menu', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        reducedMotion: true,
        initialLocation: '/inbox',
      );
      expect(find.text('All caught up'), findsOneWidget);
      expect(find.byKey(const ValueKey('inbox-read-all')), findsNothing);
      expect(find.byKey(const ValueKey('inbox-clear')), findsNothing);
      expect(find.text('0 new'), findsNothing);
      // What will arrive, only what has a sender, and the way back.
      expect(find.text('Payments'), findsOneWidget);
      expect(find.text('Patterns'), findsOneWidget);
      expect(find.text('Back to Home'), findsOneWidget);
    });

    shellTest('the header scrolls with the list', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        reducedMotion: true,
        initialLocation: '/inbox',
      );
      expect(
        find.ancestor(
          of: find.byType(BackButton),
          matching: find.byType(ListView),
        ),
        findsOneWidget,
      );
    });

    shellTest('lists notices, marks them read and clears', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        reducedMotion: true,
        initialLocation: '/inbox',
      );
      final container = ProviderScope.containerOf(
        tester.element(find.text('All caught up')),
      );
      final inbox = container.read(inboxProvider.notifier);
      inbox.add(
        kind: InboxKind.budget,
        at: _at,
        title: 'Food is at 90%',
        body: 'Nearly there',
      );
      inbox.add(
        kind: InboxKind.split,
        at: _at,
        title: 'Rohan paid you back',
        body: '',
      );
      inbox.add(
        kind: InboxKind.security,
        at: _at,
        title: 'New sign-in',
        body: 'x',
      );
      await tester.pumpAndSettle();

      expect(find.text('Food is at 90%'), findsOneWidget);
      expect(find.textContaining('Nearly there'), findsOneWidget);
      expect(find.text('3 new'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('^Unread')), findsNWidgets(3));
      // The time and New keep their own line under the body.
      expect(find.textContaining('· New'), findsNWidgets(3));

      await tester.tap(find.text('Food is at 90%'));
      await tester.pumpAndSettle();
      expect(container.read(inboxUnreadProvider), 2);

      await tester.tap(find.byKey(const ValueKey('inbox-read-all')));
      await tester.pumpAndSettle();
      expect(container.read(inboxUnreadProvider), 0);

      // Nothing unread: only clear is offered, and it asks first.
      expect(find.byKey(const ValueKey('inbox-read-all')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('inbox-clear')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Keep them'));
      await tester.pumpAndSettle();
      expect(find.text('Food is at 90%'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('inbox-clear')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Clear all'));
      await tester.pumpAndSettle();
      expect(find.text('All caught up'), findsOneWidget);
    });

    shellTest('words payments from their data', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        reducedMotion: true,
        initialLocation: '/inbox',
        now: _now,
        overrides: [
          _ledger(
            Stream.fromIterable([
              [_e(id: 1)],
              [
                _e(id: 2, counterparty: null, upiId: null),
                _e(id: 3, direction: Direction.credit, paise: 500000),
                _e(id: 1),
              ],
            ]),
          ),
        ],
      );
      // The inbox listens as soon as it is read, so the page alone starts it.
      expect(find.text('Received ₹5,000 from Swiggy'), findsOneWidget);
      expect(find.text('Spent ₹486 at UPI payment · HDFC'), findsOneWidget);
    });

    shellTest('a payment that is no longer a spend is not called one', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      final announced = [for (var i = 1; i <= 5; i++) _e(id: i)];
      LedgerEntry now(
        int id,
        LedgerClass c, {
        TransferKind? transfer,
        bool excluded = false,
      }) => entry(
        excluded: excluded,
        id: id,
        ledgerClass: c,
        transfer: transfer,
        at: DateTime.utc(2026, 12, 8, 16, 12, id),
      );
      await pumpApp(
        tester,
        engine,
        reducedMotion: true,
        initialLocation: '/inbox',
        now: _now,
        overrides: [
          _ledger(
            Stream.fromIterable([
              <LedgerEntry>[],
              announced,
              [
                now(1, LedgerClass.transfer),
                now(2, LedgerClass.transfer, transfer: TransferKind.cardBill),
                now(3, LedgerClass.grouped),
                now(4, LedgerClass.needsReview),
                now(5, LedgerClass.needsReview, excluded: true),
              ],
            ]),
          ),
        ],
      );
      expect(find.text('Moved ₹486 · Swiggy'), findsOneWidget);
      expect(find.textContaining('Paid ₹486 · '), findsOneWidget);
      expect(find.text('Linked · ₹486 · Swiggy'), findsOneWidget);
      expect(find.text('Check this: ₹486 · Swiggy'), findsOneWidget);
      expect(find.text('Not a payment: ₹486 · Swiggy'), findsOneWidget);
      expect(find.textContaining('Spent'), findsNothing);
    });

    shellTest('a payment uses the transaction tile and opens the payment', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        reducedMotion: true,
        initialLocation: '/inbox',
        now: _now,
        overrides: [
          _ledger(
            Stream.fromIterable([
              [_e(id: 1)],
              [_e(id: 2), _e(id: 1)],
            ]),
          ),
        ],
      );
      expect(find.byType(TxnTile), findsOneWidget);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(TxnTile)),
      );
      await tester.tap(find.text('Spent ₹486 at Swiggy'));
      await tester.pumpAndSettle();
      expect(find.byType(TransactionPage), findsOneWidget);
      expect(container.read(inboxUnreadProvider), 0);
    });

    shellTest('a payment clubbed since shows its current values and opens '
        'the group', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        reducedMotion: true,
        initialLocation: '/inbox',
        now: _now,
        overrides: [
          _ledger(
            Stream.fromIterable([
              [_e(id: 1)],
              [_e(id: 1), _e(id: 2)],
              [
                _e(id: 1),
                entry(
                  id: 2,
                  paise: 10000,
                  counterparty: 'Swiggy',
                  at: DateTime.utc(2026, 12, 8, 16, 12, 2),
                  groupId: 7,
                  groupStatus: GroupStatus.clubbed,
                  groupRole: GroupRole.anchor,
                ),
              ],
            ]),
          ),
        ],
      );
      expect(find.text('Linked · ₹100 · Swiggy'), findsOneWidget);
      await tester.tap(find.text('Linked · ₹100 · Swiggy'));
      await tester.pumpAndSettle();
      expect(find.byType(LinkedGroupPage), findsOneWidget);
    });

    shellTest('a budget notice only gets read', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        reducedMotion: true,
        initialLocation: '/inbox',
      );
      final container = ProviderScope.containerOf(
        tester.element(find.text('All caught up')),
      );
      container
          .read(inboxProvider.notifier)
          .add(kind: InboxKind.budget, at: _at, title: 'Food 90%', body: 'x');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Food 90%'));
      await tester.pumpAndSettle();
      expect(find.byType(InboxPage), findsOneWidget);
      expect(container.read(inboxUnreadProvider), 0);
    });

    for (final dark in [true, false]) {
      shellTest('320 wide at 2.0 text, dark $dark', (tester) async {
        final engine = await openEngine(tester);
        await pumpApp(
          tester,
          engine,
          reducedMotion: true,
          dark: dark,
          textScale: 2,
          size: smallPhone,
          initialLocation: '/inbox',
        );
        final container = ProviderScope.containerOf(
          tester.element(find.text('All caught up')),
        );
        container
            .read(inboxProvider.notifier)
            .add(
              kind: InboxKind.budget,
              at: _at,
              title: 'A very long notice title that must wrap or cut',
              body: 'And a long body that also has to wrap without overflow',
            );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('search', () {
    for (final count in [7, 8]) {
      shellTest('$count notices: a search field from 8 on', (tester) async {
        final engine = await openEngine(tester);
        await pumpApp(
          tester,
          engine,
          reducedMotion: true,
          initialLocation: '/inbox',
          now: _now,
          size: const Size(390, 3000),
          overrides: [_ledger(Stream.value(const []))],
        );
        final container = ProviderScope.containerOf(
          tester.element(find.byType(InboxPage)),
        );
        final inbox = container.read(inboxProvider.notifier);
        for (var i = 1; i <= count; i++) {
          inbox.add(
            kind: InboxKind.budget,
            at: i == 1 ? DateTime.utc(2026, 12, 1, 5) : _now,
            title: 'Notice$i',
            body: 'body',
          );
        }
        await tester.pumpAndSettle();
        if (count < 8) {
          expect(_field, findsNothing);
          return;
        }
        await tester.enterText(_field, 'notice1');
        await tester.pumpAndSettle();
        expect(find.text('Notice1'), findsOneWidget);
        expect(find.text('Notice2'), findsNothing);
        // Only the matching day is headed.
        expect(find.text('Today'), findsNothing);
        expect(find.text('Earlier'), findsOneWidget);
        await tester.enterText(_field, 'zzzz');
        await tester.pumpAndSettle();
        expect(_none, findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('inbox-clear')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Clear all'));
        await tester.pumpAndSettle();
        expect(container.read(inboxProvider), isEmpty);
      });
    }
  });
}
