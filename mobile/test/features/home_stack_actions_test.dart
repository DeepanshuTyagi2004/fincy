import 'package:fincy/features/linked/linked_providers.dart';
import 'package:fincy/features/linked/linked_group_page.dart';
import 'package:fincy/features/profile/profile_page.dart';
import 'package:fincy/features/sorting/just_paid_page.dart';
import 'package:fincy/features/sorting/sorting_providers.dart';
import 'package:fincy/features/splits/split_form.dart';
import 'package:fincy/features/transaction/transaction_page.dart';
import 'package:fincy/features/balance/balance_checks_page.dart';
import 'package:fincy/features/balance/balance_gaps.dart';
import 'package:fincy/widgets/asking_card.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../support/entries.dart';
import '../support/pick_just.dart';
import '../support/questions.dart';
import '../support/shell_harness.dart';

const _tall = Size(390, 2000);

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.tap(find.byKey(ValueKey(key)).hitTestable().first);
  await _settle(tester);
}

Future<List<CategoryQuestion>> _questions(
  WidgetTester tester,
  FincyEngine engine,
) async => (await tester.runAsync(
  () => engine
      .watchCategoryQuestions(now: () => DateTime.utc(2026, 12, 9, 6))
      .first,
))!;

Future<List<LinkSuggestion>> _links(
  WidgetTester tester,
  FincyEngine engine,
) async => (await tester.runAsync(() => engine.watchLinkSuggestions().first))!;

List<Override> _only({
  List<CategoryQuestion>? questions,
  List<BalanceGap>? gaps,
}) => [
  if (questions != null)
    categoryQuestionsProvider.overrideWith((ref) => Stream.value(questions)),
  balanceGapsProvider.overrideWith((ref) => gaps ?? const []),
];

final _linkMessages = [
  fixtureSms('slice_upi_sent', receivedAt: DateTime.utc(2026, 12, 5, 6)),
  fixtureSms('icici_upi_credit', receivedAt: DateTime.utc(2026, 12, 5, 9)),
];

Future<FincyEngine> _open(
  WidgetTester tester, {
  List<IncomingSms>? messages,
  List<Override> overrides = const [],
  bool reducedMotion = true,
}) async {
  final engine = await openEngine(
    tester,
    messages: messages ?? unbrandedMessages,
  );
  await pumpApp(
    tester,
    engine,
    size: _tall,
    overrides: overrides,
    reducedMotion: reducedMotion,
  );
  await _settle(tester);
  return engine;
}

AskingCard _top(WidgetTester tester) =>
    tester.widget<AskingCard>(find.byType(AskingCard).hitTestable().first);

void main() {
  shellTest('Change on a card saves the picked category', (tester) async {
    final engine = await _open(tester, overrides: _only());
    final before = await _questions(tester, engine);
    final change = find.byKey(const ValueKey('ask-change')).hitTestable();
    await _tap(tester, change.evaluate().isEmpty ? 'ask-pick' : 'ask-change');
    await pickJust(tester, 'transport');
    await _settle(tester);
    expect(await _questions(tester, engine), hasLength(before.length - 1));
  });

  shellTest('Split, the name and the count each open their screen', (
    tester,
  ) async {
    await _open(tester, overrides: _only());
    await _tap(tester, 'ask-split');
    expect(find.byType(SplitForm), findsOneWidget);
    await tester.binding.handlePopRoute();
    await _settle(tester);
    await _tap(tester, 'ask-open');
    expect(find.byType(TransactionPage), findsOneWidget);
    await tester.binding.handlePopRoute();
    await _settle(tester);
    await _tap(tester, 'ask-change');
    await tester.tap(find.byKey(const ValueKey('cat-open-payment')));
    await _settle(tester);
    expect(find.byType(TransactionPage), findsOneWidget);
    await tester.binding.handlePopRoute();
    await _settle(tester);
    await tester.binding.handlePopRoute();
    await _settle(tester);
    // Anywhere on the card away from its answers does the same.
    await tester.tap(find.byType(AskFigure).hitTestable().first);
    await _settle(tester);
    expect(find.byType(TransactionPage), findsOneWidget);
    await tester.binding.handlePopRoute();
    await _settle(tester);
    await _tap(tester, 'ask-count');
    expect(find.byType(JustPaidPage), findsOneWidget);
  });

  shellTest('with no guess the card offers the choices', (tester) async {
    await _open(tester, overrides: _only(questions: [question(guess: null)]));
    await _tap(tester, 'ask-pick');
    expect(find.byType(BottomSheet), findsOneWidget);
  });

  shellTest('a screen reader opens Just paid from the count', (tester) async {
    final semantics = tester.ensureSemantics();
    await _open(tester, overrides: _only());
    tester.semantics.performAction(
      find.semantics.byLabel(RegExp(r'^\d+ to answer$')),
      SemanticsAction.tap,
    );
    await _settle(tester);
    expect(find.byType(JustPaidPage), findsOneWidget);
    semantics.dispose();
  });

  shellTest('a yes to a payment that is gone asks the card again', (
    tester,
  ) async {
    await _open(
      tester,
      overrides: _only(
        questions: [
          CategoryQuestion(
            key: 'swiggy',
            rulePattern: null,
            txnIds: const [1],
            shown: entry(id: 999, counterparty: 'Swiggy'),
            count: 1,
            totalPaise: 48600,
            guess: 'food',
            guessReason: GuessReason.shopWord,
            guessWord: null,
            likely: const ['food'],
            snoozed: false,
          ),
        ],
      ),
    );
    await _tap(tester, 'ask-yes');
    expect(_top(tester).title, '₹486 for food?');
    expect(find.byKey(const ValueKey('ask-yes')).hitTestable(), findsOneWidget);
  });

  shellTest('a card with no guess cannot be swiped to yes; a screen reader '
      'gets the choices', (tester) async {
    final semantics = tester.ensureSemantics();
    await _open(
      tester,
      overrides: _only(questions: [question(guess: null)]),
      reducedMotion: false,
    );
    await tester.fling(
      find.byType(AskingCard).hitTestable().first,
      const Offset(300, 0),
      2000,
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Pick a category first'), findsWidgets);
    await _settle(tester);
    final yes = tester
        .widgetList<Semantics>(find.byType(Semantics))
        .expand(
          (w) => <CustomSemanticsAction, VoidCallback>{
            ...?w.properties.customSemanticsActions,
          }.entries,
        )
        .firstWhere((e) => e.key.label == 'Pick a category');
    yes.value();
    await _settle(tester);
    expect(find.byType(BottomSheet), findsOneWidget);
    semantics.dispose();
  });

  shellTest('See them and the name open the linked screens', (tester) async {
    final engine = await _open(
      tester,
      messages: _linkMessages,
      overrides: _only(questions: const []),
    );
    expect(await _links(tester, engine), hasLength(1));
    await _tap(tester, 'ask-see');
    expect(find.byType(LinkedGroupPage), findsOneWidget);
    await tester.binding.handlePopRoute();
    await _settle(tester);
    await _tap(tester, 'ask-open');
    expect(find.byType(LinkedGroupPage), findsOneWidget);
  });

  for (final (key, words) in [
    ('ask-club', 'Counted as one'),
    ('ask-keep', 'Kept separate'),
  ]) {
    shellTest('$key answers the linked card', (tester) async {
      final engine = await _open(
        tester,
        messages: _linkMessages,
        overrides: _only(questions: const []),
      );
      await tester.tap(find.byKey(ValueKey(key)).hitTestable().first);
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 200));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
      }
      expect(find.text(words), findsOneWidget);
      await _settle(tester);
      expect(await _links(tester, engine), isEmpty);
    });
  }

  shellTest('a link that cannot be saved says so and stays asked', (
    tester,
  ) async {
    final engine = await openEngine(tester, messages: sampleMessages);
    await pumpApp(
      tester,
      engine,
      size: _tall,
      reducedMotion: true,
      overrides: [
        ..._only(questions: const []),
        linkSuggestionsProvider.overrideWith(
          (ref) => Stream.value([
            LinkSuggestion(
              id: 9,
              counterparty: 'Ravi',
              members: [entry(id: 1, counterparty: 'Ravi')],
              net: const Paise(70000),
              netDirection: Direction.debit,
            ),
          ]),
        ),
      ],
    );
    await _settle(tester);
    await _tap(tester, 'ask-club');
    expect(find.text('Could not save that. Try again.'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('ask-club')).hitTestable(),
      findsOneWidget,
    );
  });

  shellTest('the name on a balance card opens the balance checks', (
    tester,
  ) async {
    await _open(
      tester,
      overrides: [
        ..._only(
          questions: const [],
          gaps: [
            BalanceGap(
              bank: 'Canara',
              accountLast4: '1234',
              amount: const Paise(48000),
              direction: Direction.credit,
              from: DateTime.utc(2026, 12, 3, 6),
              to: DateTime.utc(2026, 12, 4, 6),
              fromEventId: 1,
              toEventId: 2,
            ),
          ],
        ),
        linkSuggestionsProvider.overrideWith((ref) => Stream.value(const [])),
      ],
    );
    await _tap(tester, 'ask-open');
    expect(find.byType(BalanceChecksPage), findsOneWidget);
  });

  shellTest('a screen reader opens the profile from the avatar', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _open(tester);
    tester.semantics.performAction(
      find.semantics.byLabel(RegExp('^Profile|profile')).first,
      SemanticsAction.tap,
    );
    await _settle(tester);
    expect(find.byType(ProfilePage), findsOneWidget);
    semantics.dispose();
  });
}
