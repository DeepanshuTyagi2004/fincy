import 'package:fincy/app/format.dart';
import 'package:fincy/app/mask_amounts.dart';
import 'package:fincy/app/theme/tokens.dart';
import 'package:fincy/features/add/add_expense_page.dart';
import 'package:fincy/features/balance/balance_gaps.dart';
import 'package:fincy/features/home/hero_card.dart';
import 'package:fincy/features/linked/linked_providers.dart';
import 'package:fincy/features/sorting/sorting_providers.dart';
import 'package:fincy/widgets/asking_card.dart';
import 'package:fincy/widgets/month_wave.dart';
import 'package:fincy/widgets/rolling_number.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../support/entries.dart';
import '../support/questions.dart';
import '../support/shell_harness.dart';

final _link = LinkSuggestion(
  id: 9,
  counterparty: 'Ravi',
  members: [
    entry(id: 11, counterparty: 'Ravi', paise: 50000),
    entry(id: 12, counterparty: 'Ravi', paise: 20000),
  ],
  net: const Paise(70000),
  netDirection: Direction.debit,
);

final _gap = BalanceGap(
  bank: 'Canara',
  accountLast4: '1234',
  amount: const Paise(48000),
  direction: Direction.credit,
  from: DateTime.utc(2026, 12, 3, 6),
  to: DateTime.utc(2026, 12, 4, 6),
  fromEventId: 1,
  toEventId: 2,
);

List<Override> _allThree() => [
  categoryQuestionsProvider.overrideWith(
    (ref) => Stream.value([question(rulePattern: null)]),
  ),
  linkSuggestionsProvider.overrideWith((ref) => Stream.value([_link])),
  balanceGapsProvider.overrideWith((ref) => [_gap]),
];

const _tall = Size(390, 2000);

/// The card on top of the stack, by the words on it.
Finder _onTop(String text) => find
    .descendant(of: find.byType(AskingCard), matching: find.text(text))
    .hitTestable();

Future<void> _fling(WidgetTester tester, double dx) async {
  await tester.fling(
    find.byType(AskingCard).hitTestable().first,
    Offset(dx, 0),
    2000,
  );
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pumpAndSettle();
}

Future<void> _open(
  WidgetTester tester, {
  List<Override>? overrides,
  Size size = _tall,
}) async {
  final engine = await openEngine(tester, messages: sampleMessages);
  await pumpApp(
    tester,
    engine,
    size: size,
    overrides: overrides ?? _allThree(),
  );
  await _settle(tester);
}

void main() {
  shellTest('one stack asks payments, then linked, then gaps, in that order', (
    tester,
  ) async {
    await _open(tester);
    expect(_onTop('3 to answer'), findsOneWidget);
    expect(_onTop('Yes, food'), findsOneWidget);
  });

  shellTest('the payee name on a card is a full target', (tester) async {
    await _open(tester);
    expect(
      tester.getSize(find.byKey(const ValueKey('ask-open')).first).height,
      greaterThanOrEqualTo(Space.minTarget),
    );
  });

  shellTest('linked card: Later goes to the balance card', (tester) async {
    await _open(
      tester,
      overrides: [
        categoryQuestionsProvider.overrideWith((ref) => Stream.value([])),
        linkSuggestionsProvider.overrideWith((ref) => Stream.value([_link])),
        balanceGapsProvider.overrideWith((ref) => [_gap]),
      ],
    );
    expect(_onTop('2 payments with Ravi'), findsOneWidget);
    expect(find.text('Count 2 as one'), findsWidgets);
    expect(find.text('Keep separate'), findsWidgets);
    await _fling(tester, -300);
    expect(_onTop('Came in without a message'), findsOneWidget);
    expect(find.text('Add it'), findsWidgets);
    await _fling(tester, -300);
    expect(_onTop('2 payments with Ravi'), findsOneWidget);
  });

  shellTest('a balance card: Not now is offered and right adds it', (
    tester,
  ) async {
    await _open(
      tester,
      overrides: [
        categoryQuestionsProvider.overrideWith((ref) => Stream.value([])),
        linkSuggestionsProvider.overrideWith((ref) => Stream.value([])),
        balanceGapsProvider.overrideWith((ref) => [_gap]),
      ],
    );
    expect(find.text('Not now'), findsWidgets);
    await tester.fling(
      find.byType(AskingCard).hitTestable().first,
      const Offset(300, 0),
      2000,
    );
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(AddExpensePage), findsOneWidget);
  });

  shellTest('a right swipe takes the guess, and Undo asks again', (
    tester,
  ) async {
    final engine = await openEngine(tester, messages: unbrandedMessages);
    await pumpApp(tester, engine, size: _tall, reducedMotion: true);
    await _settle(tester);
    Future<int> open() async => (await tester.runAsync(
      () => engine
          .watchCategoryQuestions(now: () => DateTime.utc(2026, 12, 9, 6))
          .first,
    ))!.length;
    final before = await open();
    expect(_onTop('$before to answer'), findsOneWidget);
    final card = tester.widget<AskingCard>(
      find.byType(AskingCard).hitTestable().first,
    );
    if (find.byKey(const ValueKey('ask-yes')).evaluate().isNotEmpty) {
      await tester.tap(find.byKey(const ValueKey('ask-yes')).hitTestable());
      await _settle(tester);
      expect(await open(), before - 1);
      await tester.tap(find.text('Undo'));
      await _settle(tester);
      expect(await open(), before);
      expect(find.bySemanticsLabel(card.title).hitTestable(), findsOneWidget);
    } else {
      expect(find.byKey(const ValueKey('ask-pick')), findsWidgets);
    }
  });

  shellTest('dragging the wave shows that day; Whole month returns', (
    tester,
  ) async {
    await _open(tester);
    String big() => tester
        .widget<RollingNumber>(
          find.descendant(
            of: find.byType(HeroCard),
            matching: find.byType(RollingNumber),
          ),
        )
        .text;
    final month = big();
    final wave = tester.getRect(find.byType(MonthWave));
    await tester.dragFrom(
      Offset(wave.left + 30, wave.center.dy),
      const Offset(-20, 0),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('on Tue 1 December'), findsOneWidget);
    expect(big(), isNot(month));
    await tester.tap(find.byKey(const ValueKey('home-day-open')));
    await tester.pumpAndSettle();
    expect(find.text('One day'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('day-after')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Wed'), findsWidgets);
    Navigator.of(tester.element(find.text('One day'))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('home-whole-month')));
    await tester.pumpAndSettle();
    expect(big(), month);
  });

  shellTest('hidden amounts are hidden on the card and the big number', (
    tester,
  ) async {
    final engine = await openEngine(tester, messages: sampleMessages);
    await pumpApp(tester, engine, size: _tall, overrides: _allThree());
    await _settle(tester);
    final context = tester.element(find.byType(HeroCard));
    expect(AmountMask.of(context), isFalse);
    ProviderScope.containerOf(
      context,
    ).read(maskAmountsProvider.notifier).set(true);
    await _settle(tester);
    expect(_onTop(maskedAmount), findsOneWidget);
    expect(
      find.textContaining(formatRupees(question().shown.amount)),
      findsNothing,
    );
  });
}
