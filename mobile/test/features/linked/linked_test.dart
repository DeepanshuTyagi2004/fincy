import 'package:fincy/widgets/fincy_check.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/features/linked/linked_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fincy/features/home/home_page.dart';
import 'package:fincy/features/insights/insights_page.dart';
import 'package:fincy/features/insights/top_spends.dart';
import 'package:fincy/features/linked/link_suggestion_card.dart';
import 'package:fincy/features/linked/linked_group_page.dart';
import 'package:fincy/features/linked/linked_suggestions_page.dart';
import 'package:fincy/features/transaction/transaction_page.dart';
import 'package:fincy/features/transaction/transaction_row.dart';
import 'package:fincy/features/transactions/transactions_page.dart';
import 'package:fincy/features/linked/linked_group_widgets.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/entries.dart';
import '../../support/pump_fincy.dart';
import '../../support/shell_harness.dart';

const _tall = Size(390, 2400);

/// Ravi: 600 out, then 500 back, within a day: a group nets to 100 out.
List<IncomingSms> _chain() => [
  fixtureSms('slice_upi_sent', receivedAt: DateTime.utc(2026, 12, 5, 6)),
  fixtureSms('icici_upi_credit', receivedAt: DateTime.utc(2026, 12, 5, 9)),
];

const _otherRefs = {
  '400000000003': '400000000203',
  '400000000012': '400000000212',
};

/// A third payment of the same chain, within the same day.
List<IncomingSms> _third() => [
  fixtureSms(
    'icici_upi_credit',
    receivedAt: DateTime.utc(2026, 12, 5, 12),
    rename: _otherRefs,
  ),
];

/// A payment with Ravi 4 days after the chain: near, but a group of its own.
List<IncomingSms> _later() => [
  fixtureSms(
    'slice_upi_sent',
    receivedAt: DateTime.utc(2026, 12, 9, 6),
    rename: _otherRefs,
  ),
];

/// A second chain with another person, so two suggestions wait.
List<IncomingSms> _second() => [
  fixtureSms(
    'slice_upi_sent',
    receivedAt: DateTime.utc(2026, 12, 6, 6),
    rename: {
      'RAVI KUMAR': 'ASHA NAIR',
      '400000000003': '400000000103',
      '400000000012': '400000000112',
    },
  ),
  fixtureSms(
    'icici_upi_credit',
    receivedAt: DateTime.utc(2026, 12, 6, 9),
    rename: {
      'RAVI KUMAR': 'ASHA NAIR',
      '400000000003': '400000000103',
      '400000000012': '400000000112',
    },
  ),
];

LinkSuggestion _suggestion({
  int id = 7,
  int out = 60000,
  int back = 50000,
  String who = 'Ravi Kumar',
}) {
  final net = (out - back).abs();
  return LinkSuggestion(
    id: id,
    counterparty: who,
    members: [
      LedgerEntry(
        id: 1,
        amount: Paise(out),
        direction: Direction.debit,
        ledgerClass: LedgerClass.spend,
        occurredAt: DateTime.utc(2026, 12, 5, 6),
        bank: 'HDFC',
        method: PaymentMethod.upi,
        counterparty: who,
      ),
      LedgerEntry(
        id: 2,
        amount: Paise(back),
        direction: Direction.credit,
        ledgerClass: LedgerClass.income,
        occurredAt: DateTime.utc(2026, 12, 5, 9),
        bank: 'HDFC',
        method: PaymentMethod.upi,
        counterparty: who,
      ),
    ],
    net: Paise(net),
    netDirection: net == 0
        ? Direction.unknown
        : out > back
        ? Direction.debit
        : Direction.credit,
  );
}

Future<void> _card(
  WidgetTester tester,
  LinkSuggestion s, {
  void Function(Set<int>)? onClub,
  VoidCallback? onKeep,
  int more = 0,
  VoidCallback? onMore,
  bool dark = true,
  double textScale = 1,
  Size size = const Size(390, 844),
}) => pumpFincy(
  tester,
  Scaffold(
    body: SingleChildScrollView(
      child: LinkSuggestionCard(
        suggestion: s,
        onClub: onClub ?? (_) {},
        onKeepSeparate: onKeep ?? () {},
        moreCount: more,
        onMore: onMore,
      ),
    ),
  ),
  dark: dark,
  textScale: textScale,
  size: size,
);

Finder _text(String t) => find.text(t, findRichText: true);

/// Taps an answer button, lets the engine's real I/O finish, then settles.
Future<void> _answer(WidgetTester tester, Finder button) async {
  await tester.tap(button);
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pumpAndSettle();
}

/// The subtitle of a clubbed row: the type word, then the date.
final _linkedRow = find.textContaining(
  'Linked · 2 payments',
  findRichText: true,
);

/// The small deck cards of the Home and Insights row.
final _minis = find.byWidgetPredicate(
  (w) => w.key.toString().contains('link-mini-'),
);

/// Answers a suggestion from the chip on its payment's row, then goes back.
Future<void> _answerFromRow(WidgetTester tester, Key button) async {
  await tester.tap(find.byKey(const ValueKey('linked-chip')).first);
  await tester.pumpAndSettle();
  await _answer(tester, find.byKey(button));
  await tester.pageBack();
  await tester.pumpAndSettle();
}

void main() {
  group('suggestion card', () {
    testWidgets('suggestion card lists members and net', (tester) async {
      await _card(tester, _suggestion());
      expect(_text('LINKED? · 2 PAYMENTS · 1 DAY'), findsOneWidget);
      expect(_text('Ravi Kumar'), findsOneWidget);
      expect(_text('5 Dec 2026'), findsNWidgets(2));
      expect(_text('−₹600'), findsOneWidget);
      expect(_text('+₹500'), findsOneWidget);
      expect(_text('Net ₹100 paid'), findsOneWidget);
      expect(_text('Count 2 as one'), findsOneWidget);
      expect(find.byKey(const ValueKey('link-more')), findsNothing);
    });

    testWidgets('a net received reads received', (tester) async {
      await _card(tester, _suggestion(out: 50000, back: 60000));
      expect(_text('Net ₹100 received'), findsOneWidget);
    });

    testWidgets('unticking a payment drops it from the net and the count', (
      tester,
    ) async {
      final calls = <Set<int>>[];
      await _card(tester, _suggestion(), onClub: calls.add);
      await tester.tap(find.byKey(const ValueKey('link-check-2')));
      await tester.pump();
      expect(_text('Net ₹600 paid'), findsOneWidget);
      expect(_text('Count as one'), findsOneWidget);
      expect(
        _text('Keep at least 2 payments ticked to count them as one.'),
        findsOne,
      );
      // Under two ticked, Club does nothing.
      await tester.tap(find.byKey(const ValueKey('link-club')));
      expect(calls, isEmpty);
      await tester.tap(find.byKey(const ValueKey('link-check-2')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('link-club')));
      expect(calls, [
        {1, 2},
      ]);
    });

    testWidgets('tapping the tick itself toggles the payment', (tester) async {
      await _card(tester, _suggestion());
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('link-member-2')),
          matching: find.byType(Checkbox),
        ),
      );
      await tester.pump();
      expect(_text('Count as one'), findsOneWidget);
    });

    testWidgets('club passes only the ticked payments', (tester) async {
      final s = _suggestion();
      final three = LinkSuggestion(
        id: s.id,
        counterparty: s.counterparty,
        members: [
          ...s.members,
          LedgerEntry(
            id: 3,
            amount: const Paise(50000),
            direction: Direction.credit,
            ledgerClass: LedgerClass.income,
            occurredAt: DateTime.utc(2026, 12, 6, 9),
            bank: 'HDFC',
            method: PaymentMethod.upi,
            counterparty: s.counterparty,
          ),
        ],
        net: const Paise(40000),
        netDirection: Direction.credit,
      );
      final calls = <Set<int>>[];
      await _card(tester, three, onClub: calls.add);
      expect(_text('LINKED? · 3 PAYMENTS · 2 DAYS'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('link-check-3')));
      await tester.pump();
      expect(_text('Net ₹100 paid'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('link-club')));
      expect(calls, [
        {1, 2},
      ]);
      // A refreshed suggestion with new members ticks them all again.
      await _card(tester, _suggestion(), onClub: calls.add);
      expect(_text('Count 2 as one'), findsOneWidget);
    });

    testWidgets('a zero net reads Settled', (tester) async {
      await _card(tester, _suggestion(back: 60000));
      expect(_text('Settled ₹0'), findsOneWidget);
    });

    testWidgets('Club and Keep separate call back; +N more shows', (
      tester,
    ) async {
      final calls = <String>[];
      await _card(
        tester,
        _suggestion(),
        onClub: (_) => calls.add('club'),
        onKeep: () => calls.add('keep'),
        more: 2,
        onMore: () => calls.add('more'),
      );
      await _answer(tester, find.byKey(const ValueKey('link-club')));
      await _answer(tester, find.byKey(const ValueKey('link-keep')));
      await tester.tap(find.byKey(const ValueKey('link-more')));
      expect(calls, ['club', 'keep', 'more']);
      expect(_text('+2 more'), findsOneWidget);
    });

    for (final dark in [true, false]) {
      testWidgets('large text on 320 dp does not overflow (dark: $dark)', (
        tester,
      ) async {
        await _card(
          tester,
          _suggestion(who: 'A very long name of a person Fincy has paid'),
          more: 3,
          dark: dark,
          textScale: 2,
          size: smallPhone,
        );
        expect(tester.takeException(), isNull);
        expect(find.byKey(const ValueKey('link-club')), findsOneWidget);
      });
    }
  });

  group('with the engine', () {
    shellTest('Club calls clubGroup: one linked row is left', (tester) async {
      final engine = await openEngine(tester, messages: _chain());
      await pumpApp(
        tester,
        engine,
        size: _tall,
        initialLocation: Routes.transactions,
      );
      // Both payments count on their own, each with a chip.
      expect(find.byKey(const ValueKey('linked-chip')), findsNWidgets(2));

      await _answerFromRow(tester, const ValueKey('link-club'));
      expect(find.byKey(const ValueKey('linked-chip')), findsNothing);
      // The members left the list: one linked row with the net.
      expect(find.byType(TransactionRow), findsOneWidget);
      expect(_linkedRow, findsOneWidget);
      expect(_text('−₹100'), findsWidgets);
    });

    shellTest('Keep separate calls keepSeparate: the card goes, rows stay', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: _chain());
      await pumpApp(
        tester,
        engine,
        size: _tall,
        initialLocation: Routes.transactions,
      );
      await _answerFromRow(tester, const ValueKey('link-keep'));
      expect(find.byKey(const ValueKey('linked-chip')), findsNothing);
      expect(find.byType(TransactionRow), findsNWidgets(2));
    });

    shellTest('Insights shows the card below Top spends, not at the top', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: _chain());
      await pumpApp(
        tester,
        engine,
        size: _tall,
        initialLocation: Routes.insights,
      );
      expect(find.byType(InsightsPage), findsOneWidget);
      final card = find.byType(LinkSuggestionSection);
      expect(card, findsOneWidget);
      // Top spends live in SpendInsights; the card sits right under it.
      final spends = find.byType(SpendInsights);
      expect(spends, findsOneWidget);
      expect(
        tester.getTopLeft(card).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(spends).dy),
      );
      expect(
        tester.getTopLeft(card).dy,
        greaterThan(tester.getTopLeft(find.text('Insights').first).dy),
      );
    });

    shellTest('no suggestion, no card', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(
        tester,
        engine,
        size: _tall,
        initialLocation: Routes.insights,
      );
      expect(_text('Linked payments?'), findsNothing);
      expect(_minis, findsNothing);
    });

    shellTest('suggested row shows Linked? chip and opens the group', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: _chain());
      await pumpApp(
        tester,
        engine,
        size: _tall,
        initialLocation: Routes.transactions,
      );
      expect(_text('Linked?'), findsNWidgets(2));
      await tester.tap(find.byKey(const ValueKey('linked-chip')).first);
      await tester.pumpAndSettle();
      expect(find.byType(LinkedGroupPage), findsOneWidget);
      expect(find.byKey(const ValueKey('link-club')), findsOneWidget);
    });

    shellTest('See all opens the list of every suggestion', (tester) async {
      final engine = await openEngine(
        tester,
        messages: [..._chain(), ..._second()],
      );
      await pumpApp(
        tester,
        engine,
        size: _tall,
        initialLocation: Routes.insights,
      );
      expect(_text('See all 2'), findsOneWidget);
      expect(_minis, findsNWidgets(2));
      // The newest group comes first in the row.
      expect(
        find.descendant(of: _minis.first, matching: _text('ASHA NAIR')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('link-see-all')));
      await tester.pumpAndSettle();
      expect(find.byType(LinkedSuggestionsPage), findsOneWidget);
      expect(find.byType(LinkDeckCard), findsNWidgets(2));

      await tester.tap(find.byType(LinkDeckCard).first);
      await tester.pumpAndSettle();
      await _answer(tester, find.byKey(const ValueKey('link-club')));
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(LinkDeckCard), findsOneWidget);
      await tester.tap(find.byType(LinkDeckCard));
      await tester.pumpAndSettle();
      await _answer(tester, find.byKey(const ValueKey('link-keep')));
      await tester.pageBack();
      await tester.pumpAndSettle();
      // Nothing waits; the counted group keeps its row.
      expect(find.byType(LinkDeckCard), findsNothing);
      expect(_text('Counted as one'), findsOneWidget);
      expect(find.byType(TransactionRow), findsOneWidget);
    });

    shellTest('clubbed members are hidden from the recent list', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: _chain());
      final id = (await tester.runAsync(
        () => engine.watchLinkSuggestions().first,
      ))!.single.id;
      await tester.runAsync(() => engine.clubGroup(id));
      await pumpApp(tester, engine, size: _tall);
      expect(find.byType(TransactionRow), findsOneWidget);
      expect(_linkedRow, findsOneWidget);
    });

    shellTest('transactions list shows the anchor only', (tester) async {
      final engine = await openEngine(tester, messages: _chain());
      final id = (await tester.runAsync(
        () => engine.watchLinkSuggestions().first,
      ))!.single.id;
      await tester.runAsync(() => engine.clubGroup(id));
      await pumpApp(
        tester,
        engine,
        size: _tall,
        reducedMotion: true,
        initialLocation: Routes.transactions,
      );
      expect(find.byType(TransactionsPage), findsOneWidget);
      expect(find.byType(TransactionRow), findsOneWidget);
      expect(_linkedRow, findsOneWidget);
    });

    shellTest('group page lists members and Unclub', (tester) async {
      final engine = await openEngine(tester, messages: _chain());
      final id = (await tester.runAsync(
        () => engine.watchLinkSuggestions().first,
      ))!.single.id;
      await tester.runAsync(() => engine.clubGroup(id));
      await pumpApp(tester, engine, size: _tall);
      await tester.tap(find.byType(TransactionRow));
      await tester.pumpAndSettle();
      expect(find.byType(LinkedGroupPage), findsOneWidget);
      expect(find.byType(LinkedPaymentRow), findsNWidgets(2));
      expect(_text('−₹600'), findsOneWidget);
      expect(_text('+₹500'), findsOneWidget);
      expect(_text('Counted once, as the net.'), findsOneWidget);
      expect(find.byKey(const ValueKey('link-club')), findsNothing);

      // A member opens its own payment.
      await _answer(tester, find.byType(LinkedPaymentRow).first);
      expect(find.byType(TransactionPage), findsOneWidget);
      expect(_text('₹600'), findsWidgets);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Unlinking asks first; keeping them changes nothing.
      await _answer(tester, find.byKey(const ValueKey('link-unclub')));
      expect(_text('Count these separately?'), findsOneWidget);
      await _answer(tester, find.text('Keep as one'));
      expect(find.byKey(const ValueKey('link-unclub')), findsOneWidget);
      await _answer(tester, find.byKey(const ValueKey('link-unclub')));
      await _answer(tester, find.text('Separate'));
      await tester.pumpAndSettle();
      expect(find.byType(LinkedPaymentRow), findsNWidgets(2));
      expect(find.byKey(const ValueKey('link-unclub')), findsNothing);
      // Not suggested again, so no answer to give.
      expect(find.byKey(const ValueKey('link-club')), findsNothing);
      // A separate group's payment still opens on a tap.
      await _answer(tester, find.byType(LinkedPaymentRow).first);
      expect(find.byType(TransactionPage), findsOneWidget);
    });

    shellTest('group page: an unknown or bad id', (tester) async {
      final engine = await openEngine(tester, messages: _chain());
      await pumpApp(tester, engine, initialLocation: Routes.linkedGroupOf(99));
      expect(_text('Group not found'), findsOneWidget);
      await tester.tap(find.text('Go home'));
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
    });

    shellTest('a netted-out payment opens as Linked while its group loads', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: Routes.txn(1),
        overrides: [
          ledgerOf([
            LedgerEntry(
              id: 1,
              amount: const Paise(0),
              direction: Direction.unknown,
              ledgerClass: LedgerClass.grouped,
              occurredAt: DateTime.utc(2026, 12, 5, 6),
              bank: 'HDFC',
              method: PaymentMethod.upi,
              counterparty: 'Ravi Kumar',
              groupId: 3,
              groupStatus: GroupStatus.clubbed,
              groupRole: GroupRole.member,
            ),
          ]),
        ],
      );
      expect(find.byType(TransactionPage), findsOneWidget);
      expect(_text('Linked'), findsOneWidget);
    });

    shellTest('suggested group page: Keep separate answers it', (tester) async {
      final engine = await openEngine(tester, messages: _chain());
      final id = (await tester.runAsync(
        () => engine.watchLinkSuggestions().first,
      ))!.single.id;
      await pumpApp(
        tester,
        engine,
        size: _tall,
        initialLocation: Routes.linkedGroupOf(id),
      );
      await _answer(tester, find.byKey(const ValueKey('link-keep')));
      expect(find.byKey(const ValueKey('link-club')), findsNothing);
      expect(find.byKey(const ValueKey('link-unclub')), findsNothing);
    });

    for (final failing in [Routes.linkedGroupOf(1), Routes.linked]) {
      shellTest('$failing: a read that fails shows retry', (tester) async {
        final engine = await openEngine(tester);
        var tries = 0;
        await pumpApp(
          tester,
          engine,
          initialLocation: failing,
          overrides: [
            linkedGroupProvider.overrideWith((ref, id) {
              tries++;
              throw StateError('no');
            }),
            linkSuggestionsProvider.overrideWith((ref) {
              tries++;
              return Stream.error(StateError('no'));
            }),
          ],
        );
        expect(find.text('Try again'), findsOneWidget);
        final before = tries;
        await tester.tap(find.text('Try again'));
        await tester.pumpAndSettle();
        expect(tries, greaterThan(before));
      });
    }

    shellTest('a bad group id goes home', (tester) async {
      final engine = await openEngine(tester, messages: _chain());
      await pumpApp(tester, engine, initialLocation: '/linked/abc');
      expect(find.byType(HomePage), findsOneWidget);
    });

    shellTest('suggested group page offers Club', (tester) async {
      final engine = await openEngine(tester, messages: _chain());
      final id = (await tester.runAsync(
        () => engine.watchLinkSuggestions().first,
      ))!.single.id;
      await pumpApp(
        tester,
        engine,
        size: _tall,
        initialLocation: Routes.linkedGroupOf(id),
      );
      expect(_text('Counted on their own until you decide.'), findsOneWidget);
      await _answer(tester, find.byKey(const ValueKey('link-club')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('link-unclub')), findsOneWidget);
    });

    shellTest('club only the ticked payments (a third one stays out)', (
      tester,
    ) async {
      final engine = await openEngine(
        tester,
        messages: [..._chain(), ..._third()],
      );
      await pumpApp(
        tester,
        engine,
        size: _tall,
        initialLocation: Routes.transactions,
      );
      await tester.tap(find.byKey(const ValueKey('linked-chip')).first);
      await tester.pumpAndSettle();
      expect(_text('net received · 3 payments · 5 Dec'), findsOneWidget);
      // The newest payment (the last row) is left out.
      await tester.tap(find.byType(FincyCheck).last);
      await tester.pump();
      expect(_text('Count 2 as one'), findsOneWidget);
      await _answer(tester, find.byKey(const ValueKey('link-club')));
      await tester.pageBack();
      await tester.pumpAndSettle();
      // The linked row, and the left-out payment on its own.
      expect(_linkedRow, findsOneWidget);
      expect(find.byType(TransactionRow), findsNWidgets(2));
    });

    shellTest('suggested group page: untick below two disables Club', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: _chain());
      final id = (await tester.runAsync(
        () => engine.watchLinkSuggestions().first,
      ))!.single.id;
      await pumpApp(
        tester,
        engine,
        size: _tall,
        initialLocation: Routes.linkedGroupOf(id),
      );
      await tester.tap(find.byType(FincyCheck).first);
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('link-club')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('link-unclub')), findsNothing);
      expect(find.byKey(const ValueKey('link-club')), findsOneWidget);
    });

    Future<int> clubbedGroupId(WidgetTester tester, FincyEngine engine) async {
      final id = (await tester.runAsync(
        () => engine.watchLinkSuggestions().first,
      ))!.single.id;
      await tester.runAsync(() => engine.clubGroup(id));
      return id;
    }

    shellTest('clubbed group: remove down to one payment unclubs', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: _chain());
      final id = await clubbedGroupId(tester, engine);
      final detail = (await tester.runAsync(() => engine.groupDetail(id)))!;
      await pumpApp(
        tester,
        engine,
        size: _tall,
        initialLocation: Routes.linkedGroupOf(id),
      );
      expect(_text('net paid · 2 payments · 5 Dec'), findsOneWidget);
      expect(_text('−₹100'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('link-add')));
      await tester.pumpAndSettle();
      await _answer(
        tester,
        find.byKey(ValueKey('link-remove-${detail.members.first.id}')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('link-unclub')), findsNothing);
      expect(find.byKey(const ValueKey('link-remove-1')), findsNothing);
      expect(find.byType(LinkedPaymentRow), findsNWidgets(2));
    });

    shellTest('clubbed group: add a nearby payment', (tester) async {
      final engine = await openEngine(
        tester,
        messages: [..._chain(), ..._later()],
      );
      final id = await clubbedGroupId(tester, engine);
      await pumpApp(
        tester,
        engine,
        size: _tall,
        initialLocation: Routes.linkedGroupOf(id),
      );
      expect(find.byType(LinkedPaymentRow), findsNWidgets(2));
      await tester.tap(find.byKey(const ValueKey('link-add')));
      await tester.pumpAndSettle();
      expect(_text('Add a payment'), findsOneWidget);
      final candidate = find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('link-candidate-'),
      );
      expect(candidate, findsOneWidget);
      await _answer(tester, candidate);
      await tester.pumpAndSettle();
      expect(find.byType(LinkedPaymentRow), findsNWidgets(3));
      expect(_text('net paid · 3 payments · 5–9 Dec'), findsOneWidget);
      expect(_text('−₹700'), findsOneWidget);
    });

    group('during a read that has not settled (#115)', () {
      /// The group page with a read that never settles; [reads] counts how
      /// often the group is read from the engine.
      Future<void> pumpDuringRead(
        WidgetTester tester,
        FincyEngine engine,
        int id,
        List<int> reads,
      ) async {
        await pumpApp(
          tester,
          engine,
          size: _tall,
          initialLocation: Routes.linkedGroupOf(id),
          settle: false,
          overrides: [
            settledProvider.overrideWith((ref) => Stream.value(false)),
            ledgerProvider.overrideWith((ref) => const Stream.empty()),
            linkedGroupProvider.overrideWith((ref, id) {
              reads.add(id);
              return engine.groupDetail(id);
            }),
          ],
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pumpAndSettle();
      }

      /// Two taps in a row, then the engine's real I/O.
      Future<void> doubleTap(WidgetTester tester, Key button) async {
        await tester.tap(find.byKey(button));
        await tester.tap(find.byKey(button), warnIfMissed: false);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );
        await tester.pumpAndSettle();
      }

      shellTest('the group page opens at once', (tester) async {
        final engine = await openEngine(tester, messages: _chain());
        final id = (await tester.runAsync(
          () => engine.watchLinkSuggestions().first,
        ))!.single.id;
        await pumpDuringRead(tester, engine, id, []);
        expect(find.byType(LinkedPaymentRow), findsNWidgets(2));
        expect(find.byKey(const ValueKey('link-club')), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      });

      shellTest('a double tap on Club fires once and shows the club', (
        tester,
      ) async {
        final engine = await openEngine(tester, messages: _chain());
        final id = (await tester.runAsync(
          () => engine.watchLinkSuggestions().first,
        ))!.single.id;
        final reads = <int>[];
        await pumpDuringRead(tester, engine, id, reads);
        expect(reads, hasLength(1));
        await doubleTap(tester, const ValueKey('link-club'));
        expect(find.text('Could not save that. Try again.'), findsNothing);
        expect(find.byKey(const ValueKey('link-unclub')), findsOneWidget);
        // One answer, one re-read.
        expect(reads, hasLength(2));
        await tester.pumpWidget(const SizedBox());
      });

      shellTest('Keep separate fires once and shows the new state', (
        tester,
      ) async {
        final engine = await openEngine(tester, messages: _chain());
        final id = (await tester.runAsync(
          () => engine.watchLinkSuggestions().first,
        ))!.single.id;
        final reads = <int>[];
        await pumpDuringRead(tester, engine, id, reads);
        await doubleTap(tester, const ValueKey('link-keep'));
        expect(find.byKey(const ValueKey('link-club')), findsNothing);
        expect(reads, hasLength(2));
        await tester.pumpWidget(const SizedBox());
      });

      shellTest('Unclub, remove and Add fire once each', (tester) async {
        final engine = await openEngine(
          tester,
          messages: [..._chain(), ..._third(), ..._later()],
        );
        final id = (await tester.runAsync(
          () => engine.watchLinkSuggestions().first,
        ))!.single.id;
        await tester.runAsync(() => engine.clubGroup(id));
        final reads = <int>[];
        await pumpDuringRead(tester, engine, id, reads);
        final members = (await tester.runAsync(
          () => engine.groupDetail(id),
        ))!.members;
        await tester.tap(find.byKey(const ValueKey('link-add')));
        await tester.pumpAndSettle();
        await doubleTap(tester, ValueKey('link-remove-${members.last.id}'));
        expect(
          find.byType(LinkedPaymentRow),
          findsNWidgets(members.length - 1),
        );
        expect(reads, hasLength(2));
        await tester.tap(find.byKey(const ValueKey('link-add')));
        await tester.pumpAndSettle();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pumpAndSettle();
        final candidate = find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('link-candidate-'),
        );
        await tester.tap(candidate.first);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );
        await tester.pumpAndSettle();
        expect(find.byType(LinkedPaymentRow), findsNWidgets(members.length));
        await tester.tap(find.byKey(const ValueKey('link-unclub')));
        await tester.pumpAndSettle();
        await _answer(tester, find.text('Separate'));
        expect(find.byKey(const ValueKey('link-unclub')), findsNothing);
        await tester.pumpWidget(const SizedBox());
      });
    });

    shellTest('clubbed group: nothing to add says so', (tester) async {
      final engine = await openEngine(tester, messages: _chain());
      final id = await clubbedGroupId(tester, engine);
      await pumpApp(
        tester,
        engine,
        size: _tall,
        initialLocation: Routes.linkedGroupOf(id),
      );
      await tester.tap(find.byKey(const ValueKey('link-add')));
      await tester.pumpAndSettle();
      expect(
        _text('No other payment with this person within 7 days.'),
        findsOneWidget,
      );
    });

    for (final scale in [1.0, 2.0]) {
      shellTest('suggested group page at text ${scale}x on 320 dp, light', (
        tester,
      ) async {
        final engine = await openEngine(tester, messages: _chain());
        final id = (await tester.runAsync(
          () => engine.watchLinkSuggestions().first,
        ))!.single.id;
        await pumpApp(
          tester,
          engine,
          dark: false,
          textScale: scale,
          size: smallPhone,
          initialLocation: Routes.linkedGroupOf(id),
        );
        expect(find.byType(LinkedPaymentRow), findsNWidgets(2));
        expect(tester.takeException(), isNull);
      });
    }

    for (final scale in [1.0, 2.0]) {
      shellTest('group page at text ${scale}x on 320 dp, light', (
        tester,
      ) async {
        final engine = await openEngine(tester, messages: _chain());
        final id = (await tester.runAsync(
          () => engine.watchLinkSuggestions().first,
        ))!.single.id;
        await tester.runAsync(() => engine.clubGroup(id));
        await pumpApp(
          tester,
          engine,
          dark: false,
          textScale: scale,
          size: smallPhone,
          initialLocation: Routes.linkedGroupOf(id),
        );
        expect(find.byType(LinkedGroupPage), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    shellTest('a failed answer says so', (tester) async {
      final engine = await openEngine(tester);
      bool? ok;
      await pumpFincy(
        tester,
        ProviderScope(
          overrides: [engineProvider.overrideWithValue(engine)],
          child: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => TextButton(
                onPressed: () async =>
                    ok = await answerLink(context, ref, (e) => e.clubGroup(99)),
                child: const Text('go'),
              ),
            ),
          ),
        ),
      );
      await tester.runAsync(() async {
        await tester.tap(find.text('go'));
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pump();
      expect(ok, isFalse);
      expect(find.text('Could not save that. Try again.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    shellTest('answerLink returns true when the answer works', (tester) async {
      final engine = await openEngine(tester, messages: _chain());
      final id = (await tester.runAsync(
        () => engine.watchLinkSuggestions().first,
      ))!.single.id;
      bool? ok;
      await pumpFincy(
        tester,
        ProviderScope(
          overrides: [engineProvider.overrideWithValue(engine)],
          child: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => TextButton(
                onPressed: () async =>
                    ok = await answerLink(context, ref, (e) => e.clubGroup(id)),
                child: const Text('go'),
              ),
            ),
          ),
        ),
      );
      await tester.runAsync(() async {
        await tester.tap(find.text('go'));
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      expect(ok, isTrue);
    });
  });
}
