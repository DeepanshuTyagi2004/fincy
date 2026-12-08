import 'package:fincy/app/providers.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/features/linked/linked_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fincy/features/home/home_page.dart';
import 'package:fincy/features/insights/insights_page.dart';
import 'package:fincy/features/linked/link_suggestion_card.dart';
import 'package:fincy/features/linked/linked_group_page.dart';
import 'package:fincy/features/linked/linked_suggestions_page.dart';
import 'package:fincy/features/transaction/transaction_page.dart';
import 'package:fincy/features/transaction/transaction_row.dart';
import 'package:fincy/features/transactions/transactions_page.dart';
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
  VoidCallback? onClub,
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
        onClub: onClub ?? () {},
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

void main() {
  group('suggestion card', () {
    testWidgets('suggestion card lists members and net', (tester) async {
      await _card(tester, _suggestion());
      expect(_text('These look like one payment'), findsOneWidget);
      expect(_text('Ravi Kumar'), findsOneWidget);
      expect(_text('5 Dec 2026'), findsNWidgets(2));
      expect(_text('−₹600'), findsOneWidget);
      expect(_text('+₹500'), findsOneWidget);
      expect(_text('Net'), findsOneWidget);
      expect(_text('−₹100'), findsOneWidget);
      expect(find.byKey(const ValueKey('link-more')), findsNothing);
    });

    testWidgets('a zero net reads Settled', (tester) async {
      await _card(tester, _suggestion(back: 60000));
      expect(_text('Settled · ₹0'), findsOneWidget);
    });

    testWidgets('Club and Keep separate call back; +N more shows', (
      tester,
    ) async {
      final calls = <String>[];
      await _card(
        tester,
        _suggestion(),
        onClub: () => calls.add('club'),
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
    shellTest('Club calls clubGroup: Home shows one linked row', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: _chain());
      await pumpApp(tester, engine, size: _tall);
      expect(find.byType(HomePage), findsOneWidget);
      expect(_text('These look like one payment'), findsOneWidget);
      // Both payments count on their own, each with a chip.
      expect(find.byKey(const ValueKey('linked-chip')), findsNWidgets(2));

      await _answer(tester, find.byKey(const ValueKey('link-club')));
      await tester.pumpAndSettle();
      expect(_text('These look like one payment'), findsNothing);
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
      await pumpApp(tester, engine, size: _tall);
      await _answer(tester, find.byKey(const ValueKey('link-keep')));
      await tester.pumpAndSettle();
      expect(_text('These look like one payment'), findsNothing);
      expect(find.byKey(const ValueKey('linked-chip')), findsNothing);
      expect(find.byType(TransactionRow), findsNWidgets(2));
    });

    shellTest('Insights shows the card too', (tester) async {
      final engine = await openEngine(tester, messages: _chain());
      await pumpApp(
        tester,
        engine,
        size: _tall,
        initialLocation: Routes.insights,
      );
      expect(find.byType(InsightsPage), findsOneWidget);
      expect(_text('These look like one payment'), findsOneWidget);
    });

    shellTest('no suggestion, no card', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, size: _tall);
      expect(find.byType(LinkSuggestionCard), findsNothing);
    });

    shellTest('suggested row shows Linked? chip and opens the group', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: _chain());
      await pumpApp(tester, engine, size: _tall);
      expect(_text('Linked?'), findsNWidgets(2));
      await tester.tap(find.byKey(const ValueKey('linked-chip')).first);
      await tester.pumpAndSettle();
      expect(find.byType(LinkedGroupPage), findsOneWidget);
      expect(find.byKey(const ValueKey('link-club')), findsOneWidget);
    });

    shellTest('+N more opens the list of every suggestion', (tester) async {
      final engine = await openEngine(
        tester,
        messages: [..._chain(), ..._second()],
      );
      await pumpApp(tester, engine, size: _tall);
      expect(_text('+1 more'), findsOneWidget);
      // The newest group is the one on the card.
      expect(
        find.descendant(
          of: find.byType(LinkSuggestionCard),
          matching: _text('ASHA NAIR'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('link-more')));
      await tester.pumpAndSettle();
      expect(find.byType(LinkedSuggestionsPage), findsOneWidget);
      expect(find.byType(LinkSuggestionCard), findsNWidgets(2));

      await _answer(tester, find.byKey(const ValueKey('link-club')).first);
      await tester.pumpAndSettle();
      expect(find.byType(LinkSuggestionCard), findsOneWidget);
      await _answer(tester, find.byKey(const ValueKey('link-keep')));
      await tester.pumpAndSettle();
      expect(_text('Nothing to decide right now.'), findsOneWidget);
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
      expect(find.byType(TransactionRow), findsNWidgets(2));
      expect(_text('−₹600'), findsOneWidget);
      expect(_text('+₹500'), findsOneWidget);
      expect(_text('Counted once, as the net.'), findsOneWidget);
      expect(find.byKey(const ValueKey('link-club')), findsNothing);

      // A member opens its own payment.
      await _answer(tester, find.byType(TransactionRow).first);
      expect(find.byType(TransactionPage), findsOneWidget);
      expect(_text('−₹600.00'), findsWidgets);
      await tester.pageBack();
      await tester.pumpAndSettle();

      await _answer(tester, find.byKey(const ValueKey('link-unclub')));
      await tester.pumpAndSettle();
      expect(find.byType(TransactionRow), findsNWidgets(2));
      expect(find.byKey(const ValueKey('link-unclub')), findsNothing);
      // Not suggested again, so no answer to give.
      expect(find.byKey(const ValueKey('link-club')), findsNothing);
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
