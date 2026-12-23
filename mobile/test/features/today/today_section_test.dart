import 'dart:async';

import 'package:fincy/app/mask_amounts.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/splits/split_form.dart';
import 'package:fincy/app/theme/swipe_tokens.dart';
import 'package:fincy/app/theme/tokens.dart';
import 'package:fincy/features/sorting/just_paid_section.dart';
import 'package:fincy/features/sorting/question_card.dart';
import 'package:fincy/features/sorting/sorting_providers.dart';
import 'package:fincy/features/today/today_providers.dart';
import 'package:fincy/features/today/today_section.dart';
import 'package:fincy/widgets/deck_height.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/entries.dart';
import '../../support/questions.dart';
import '../../support/shell_harness.dart';
import 'today_harness.dart';

Finder get _top => find.byType(QuestionCard).last;

Finder _inTop(Finder f) => find.descendant(of: _top, matching: f);

Future<void> _swipe(WidgetTester t, double dx) async {
  await t.drag(_top, Offset(dx, 0));
  await settleReal(t);
}

TodayPayment _payment(
  int id, {
  String? payee = 'Swiggy',
  int paise = 48600,
  String? guess = 'food',
  CategorySource source = CategorySource.none,
  String category = 'other',
}) {
  final e = entry(
    id: id,
    paise: paise,
    counterparty: payee,
    category: category,
    categorySource: source,
  );
  return TodayPayment(
    question: CategoryQuestion(
      key: 'txn:$id',
      rulePattern: payee?.toLowerCase(),
      txnIds: [id],
      shown: e,
      count: 1,
      totalPaise: paise,
      guess: source == CategorySource.none ? guess : null,
      guessReason: guess == null ? GuessReason.none : GuessReason.shopWord,
      guessWord: 'cafe',
      likely: const ['food', 'groceries', 'shopping', 'transport'],
      snoozed: false,
    ),
    source: source,
    category: category,
    notified: false,
    snoozed: false,
  );
}

Future<void> _mountFixed(
  WidgetTester t,
  List<TodayPayment> payments, {
  Size size = const Size(390, 1600),
  double textScale = 1,
  bool dark = true,
  bool masked = false,
}) => mountToday(
  t,
  const TodaySection(),
  size: size,
  textScale: textScale,
  dark: dark,
  masked: masked,
  engine: null,
  overrides: [
    todayPaymentsProvider.overrideWith((ref) => Stream.value(payments)),
  ],
);

/// Runs the screen-reader action [label] on the node that offers it.
void _readerAct(WidgetTester t, String label) {
  int? id;
  final node = find.semantics.byPredicate((n) {
    for (final i in n.getSemanticsData().customSemanticsActionIds ?? <int>[]) {
      if (CustomSemanticsAction.getAction(i)!.label == label) {
        id = i;
        return true;
      }
    }
    return false;
  });
  expect(node, findsOneWidget);
  t.semantics.performAction(node, SemanticsAction.customAction, args: id);
}

Future<StreamController<List<TodayPayment>>> _fed(
  WidgetTester t,
  FincyEngine? engine,
  List<TodayPayment> first,
) async {
  final ctrl = StreamController<List<TodayPayment>>();
  addTearDown(ctrl.close);
  await mountToday(
    t,
    const TodaySection(),
    engine: engine,
    overrides: [todayPaymentsProvider.overrideWith((ref) => ctrl.stream)],
  );
  ctrl.add(first);
  await t.pumpAndSettle();
  return ctrl;
}

void main() {
  shellTest('hidden with no payments today', (t) async {
    final engine = await openEngine(t);
    await mountToday(t, const TodaySection(), engine: engine);
    expect(find.text("Today's transactions"), findsNothing);
  });

  shellTest('hidden during the first read', (t) async {
    final engine = await openEngine(t, messages: [guessed()]);
    await mountToday(t, const TodaySection(), engine: engine, firstRead: true);
    expect(find.text("Today's transactions"), findsNothing);
  });

  shellTest('header shows the count and the total, masked when hidden', (
    t,
  ) async {
    await _mountFixed(t, [_payment(1), _payment(2, paise: 150000)]);
    expect(find.text("Today's transactions"), findsOneWidget);
    expect(find.text('2 left · ₹1,986'), findsOneWidget);
    expect(find.text('Full view'), findsOneWidget);
  });

  shellTest('masked amounts hide the total', (t) async {
    await _mountFixed(t, [_payment(1)], masked: true);
    expect(find.text('1 left · $maskedAmount'), findsOneWidget);
    expect(find.textContaining('486'), findsNothing);
  });

  shellTest('Yes on a guess writes a rule that marks it handled', (t) async {
    final engine = await openEngine(t, messages: [guessed()]);
    await mountToday(t, const TodaySection(), engine: engine);
    final p = (await todayOf(t, engine)).single;
    expect(p.question.guess, 'groceries');
    await t.tap(_inTop(find.byKey(const ValueKey('pill-yes'))));
    await settleReal(t);
    final rules = (await t.runAsync(engine.rules))!;
    expect(rules.single.pattern, p.question.rulePattern);
    expect(rules.single.category, 'groceries');
    expect(await todayOf(t, engine), isEmpty);
    expect(find.text("Today's transactions"), findsNothing);
  });

  shellTest('Undo removes the rule and brings the card back', (t) async {
    final engine = await openEngine(t, messages: [guessed()]);
    await mountToday(t, const TodaySection(), engine: engine);
    await t.tap(_inTop(find.byKey(const ValueKey('pill-yes'))));
    await settleReal(t);
    await t.tap(find.text('Undo'));
    await settleReal(t);
    expect((await t.runAsync(engine.rules))!, isEmpty);
    expect(await todayOf(t, engine), hasLength(1));
    expect(find.text("Today's transactions"), findsOneWidget);
  });

  shellTest('a right swipe is Yes to the guess', (t) async {
    final engine = await openEngine(t, messages: [guessed()]);
    await mountToday(t, const TodaySection(), engine: engine);
    await _swipe(t, 300);
    expect((await t.runAsync(engine.rules))!.single.category, 'groceries');
    expect(await todayOf(t, engine), isEmpty);
  });

  shellTest('Yes on a sorted payment only marks it handled', (t) async {
    final engine = await openEngine(t, messages: [known()]);
    await mountToday(t, const TodaySection(), engine: engine);
    final p = (await todayOf(t, engine)).single;
    expect(p.sorted, isTrue);
    expect(find.textContaining('sorted by Fincy'), findsOneWidget);
    expect(find.text('Looks right'), findsWidgets);
    await t.tap(_inTop(find.byKey(const ValueKey('pill-yes'))));
    await settleReal(t);
    expect((await t.runAsync(engine.rules))!, isEmpty);
    expect(await todayOf(t, engine), isEmpty);
    // Undo makes it a today payment again.
    await t.tap(find.text('Undo'));
    await settleReal(t);
    expect(await todayOf(t, engine), hasLength(1));
  });

  shellTest('a sorted-by-you payment says so', (t) async {
    final engine = await openEngine(t, messages: [noGuess()]);
    final id = (await todayOf(t, engine)).single.entry.id;
    await t.runAsync(() => engine.setCategory(id, 'shopping'));
    // setCategory handles it: undo that so it is a sorted today payment.
    await t.runAsync(() => engine.clearHandled(id));
    await mountToday(t, const TodaySection(), engine: engine);
    expect(find.textContaining('Shopping · sorted by you'), findsOneWidget);
  });

  shellTest('left swipe snoozes the payment', (t) async {
    final engine = await openEngine(
      t,
      messages: [guessed(hour: 5), noGuess(hour: 4)],
    );
    await mountToday(t, const TodaySection(), engine: engine);
    final first = t.widget<QuestionCard>(_top).question.key;
    await _swipe(t, -300);
    final after = await todayOf(t, engine);
    expect(after.last.snoozed, isTrue);
    expect('txn:${after.last.entry.id}', first);
    expect(t.widget<QuestionCard>(_top).question.key, isNot(first));
  });

  shellTest('a right swipe without a guess says Pick a category first', (
    t,
  ) async {
    final engine = await openEngine(t, messages: [noGuess()]);
    await mountToday(t, const TodaySection(), engine: engine);
    await t.drag(_top, const Offset(300, 0));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('Pick a category first'), findsOneWidget);
    await t.pumpAndSettle(const Duration(seconds: 3));
    expect(await todayOf(t, engine), hasLength(1));
  });

  shellTest('no empty space under a single card; a hint makes room only '
      'while it shows', (t) async {
    await _mountFixed(t, [_payment(1, guess: null)]);
    final box = find
        .descendant(
          of: find.byType(DeckHeight),
          matching: find.byType(SizedBox),
        )
        .first;
    final card = t.getSize(_top).height;
    // The deck hugs the card: no hint row reserved under it.
    expect(t.getSize(box).height, card);
    await t.drag(_top, const Offset(300, 0));
    await t.pump();
    expect(find.text('Pick a category first'), findsOneWidget);
    // The room opens under the card; the card keeps its size meanwhile.
    var last = t.getSize(box).height;
    for (var i = 0; i < 30; i++) {
      await t.pump(const Duration(milliseconds: 16));
      expect(t.getSize(_top).height, card);
      expect(t.getSize(box).height, greaterThanOrEqualTo(last));
      last = t.getSize(box).height;
    }
    await t.pumpAndSettle();
    expect(t.getSize(box).height, card + Space.minTarget);
    // Once the hint goes the deck hugs the card again.
    await t.pump(SwipeTokens.hintHold);
    await t.pumpAndSettle();
    expect(find.text('Pick a category first'), findsNothing);
    expect(t.getSize(box).height, card);
    expect(t.getSize(_top).height, card);
  });

  shellTest('when the last payment goes the section closes smoothly', (
    t,
  ) async {
    final ctrl = await _fed(t, null, [_payment(1)]);
    final section = find.byType(TodaySection);
    final open = t.getSize(section).height;
    expect(open, greaterThan(100));
    ctrl.add([]);
    await t.pump();
    final heights = [t.getSize(section).height];
    for (var i = 0; i < 40; i++) {
      await t.pump(const Duration(milliseconds: 16));
      heights.add(t.getSize(section).height);
    }
    // Starts gently, no frame over a fifth of the change, never grows back.
    var last = open;
    for (final h in heights) {
      expect(last - h, inInclusiveRange(0, open * .2));
      last = h;
    }
    expect(open - heights[1], lessThan(open * .1));
    await t.pumpAndSettle();
    expect(t.getSize(section).height, 0);
    expect(find.text("Today's transactions"), findsNothing);
  });

  shellTest('the first payments show at once, not growing in', (t) async {
    final ctrl = StreamController<List<TodayPayment>>();
    addTearDown(ctrl.close);
    await mountToday(
      t,
      const TodaySection(),
      engine: null,
      overrides: [todayPaymentsProvider.overrideWith((ref) => ctrl.stream)],
    );
    final section = find.byType(TodaySection);
    expect(t.getSize(section).height, 0); // loading: nothing yet
    ctrl.add([_payment(1)]);
    // The data frame, then the card reports its height after it.
    await t.pump();
    await t.pump();
    await t.pump();
    final shown = t.getSize(section).height;
    await t.pumpAndSettle();
    expect(shown, t.getSize(section).height);
    expect(shown, greaterThan(100));
  });

  shellTest('a hint left open when the last card goes leaves no gap for the '
      'next card', (t) async {
    final ctrl = await _fed(t, null, [_payment(1, guess: null)]);
    await t.drag(_top, const Offset(300, 0));
    await t.pumpAndSettle();
    expect(find.text('Pick a category first'), findsOneWidget);
    // The list empties while the hint shows: the section closes and its
    // deck goes.
    ctrl.add([]);
    await t.pumpAndSettle();
    expect(find.byType(QuestionCard), findsNothing);
    ctrl.add([_payment(2)]);
    await t.pumpAndSettle();
    final box = find
        .descendant(
          of: find.byType(DeckHeight),
          matching: find.byType(SizedBox),
        )
        .first;
    expect(t.getSize(box).height, t.getSize(_top).height);
    await t.pump(SwipeTokens.hintHold);
  });

  shellTest('a drag still running when the list empties answers nothing', (
    t,
  ) async {
    // No engine: a snooze or an answer that got through would throw.
    final ctrl = await _fed(t, null, [_payment(1)]);
    final g = await t.startGesture(t.getCenter(_top));
    await g.moveBy(const Offset(-40, 0));
    await t.pump();
    ctrl.add([]);
    await t.pump();
    await g.moveBy(const Offset(-260, 0));
    await t.pump();
    await g.up();
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(find.text("Today's transactions"), findsNothing);
  });

  shellTest('reduced motion: the section goes at once', (t) async {
    final ctrl = StreamController<List<TodayPayment>>();
    addTearDown(ctrl.close);
    await mountToday(
      t,
      const TodaySection(),
      engine: null,
      disableAnimations: true,
      overrides: [todayPaymentsProvider.overrideWith((ref) => ctrl.stream)],
    );
    ctrl.add([_payment(1)]);
    await t.pumpAndSettle();
    expect(find.text("Today's transactions"), findsOneWidget);
    ctrl.add([]);
    await t.pump();
    await t.pump();
    expect(find.text("Today's transactions"), findsNothing);
    expect(t.getSize(find.byType(TodaySection)).height, 0);
  });

  shellTest('Change flips, a category answers just this payment', (t) async {
    final engine = await openEngine(t, messages: [noGuess()]);
    await mountToday(t, const TodaySection(), engine: engine);
    final id = (await todayOf(t, engine)).single.entry.id;
    await t.tap(_inTop(find.byKey(const ValueKey('pill-change'))));
    await settleReal(t);
    await t.tap(_inTop(find.byKey(const ValueKey('back-scope'))));
    await t.pumpAndSettle();
    // No history: the chips follow the default order (#152).
    await t.tap(_inTop(find.text('Transport')));
    await settleReal(t);
    expect((await t.runAsync(engine.rules))!, isEmpty);
    expect(await todayOf(t, engine), isEmpty);
    // Undo clears the category and the handled mark.
    await t.tap(find.text('Undo'));
    await settleReal(t);
    final back = (await todayOf(t, engine)).single;
    expect(back.entry.id, id);
    expect(back.sorted, isFalse);
  });

  shellTest('a category with the scope on writes a rule; Undo removes it', (
    t,
  ) async {
    final engine = await openEngine(t, messages: [noGuess()]);
    await mountToday(t, const TodaySection(), engine: engine);
    await t.tap(_inTop(find.byKey(const ValueKey('pill-change'))));
    await settleReal(t);
    // No history: the chips follow the default order (#152).
    await t.tap(_inTop(find.text('Transport')));
    await settleReal(t);
    expect((await t.runAsync(engine.rules))!.single.category, 'transport');
    expect(await todayOf(t, engine), isEmpty);
    await t.tap(find.text('Undo'));
    await settleReal(t);
    expect((await t.runAsync(engine.rules))!, isEmpty);
    expect(await todayOf(t, engine), hasLength(1));
  });

  Future<void> pickThenUndo(WidgetTester t, {required bool always}) async {
    await t.tap(_inTop(find.byKey(const ValueKey('pill-change'))));
    await settleReal(t);
    if (!always) {
      await t.tap(_inTop(find.byKey(const ValueKey('back-scope'))));
      await t.pumpAndSettle();
    }
    await t.tap(_inTop(find.text('Transport')));
    // Several real writes: a single settle can end before they do.
    for (var i = 0; i < 2; i++) {
      for (var round = 0; round < 20; round++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await t.pump(const Duration(milliseconds: 100));
      }
      await t.pumpAndSettle();
      if (i == 0) await t.tap(find.text('Undo'));
    }
  }

  shellTest('Undo brings back the earlier rule', (t) async {
    final engine = await openEngine(t, messages: [noGuess()]);
    final payee = (await todayOf(t, engine)).single.question.rulePattern!;
    await t.runAsync(() => engine.upsertRule(payee, 'shopping'));
    await mountToday(t, const TodaySection(), engine: engine);
    await pickThenUndo(t, always: true);
    expect((await t.runAsync(engine.rules))!.single.category, 'shopping');
    expect((await todayOf(t, engine)).single.category, 'shopping');
  });

  for (final always in [true, false]) {
    shellTest('Undo brings back the earlier choice (always: $always)', (
      t,
    ) async {
      final engine = await openEngine(t, messages: [noGuess()]);
      final id = (await todayOf(t, engine)).single.entry.id;
      await t.runAsync(() => engine.setCategory(id, 'shopping'));
      await t.runAsync(() => engine.clearHandled(id));
      await mountToday(t, const TodaySection(), engine: engine);
      await pickThenUndo(t, always: always);
      expect((await t.runAsync(engine.rules))!, isEmpty);
      final back = (await todayOf(t, engine)).single;
      expect(back.category, 'shopping');
      expect(back.source, CategorySource.userTxn);
    });
  }

  shellTest('Split opens the split drawer with the payment id', (t) async {
    final engine = await openEngine(t, messages: [guessed()]);
    await mountToday(t, const TodaySection(), engine: engine);
    final p = (await todayOf(t, engine)).single;
    await t.tap(_inTop(find.byKey(const ValueKey('pill-split'))));
    await t.pumpAndSettle();
    final args = t.widget<SplitForm>(find.byType(SplitForm)).args;
    expect(args.txnId, p.entry.id);
    expect(args.paise, p.entry.amount.value);
  });

  shellTest('a tap on the card opens /today at that payment', (t) async {
    final engine = await openEngine(t, messages: [guessed()]);
    Object? extra;
    await mountToday(
      t,
      const TodaySection(),
      engine: engine,
      onToday: (e) => extra = e,
    );
    final id = (await todayOf(t, engine)).single.entry.id;
    await t.tapAt(t.getTopLeft(_top) + const Offset(20, 20));
    await t.pumpAndSettle();
    expect(find.text('today page'), findsOneWidget);
    expect(extra, id);
  });

  shellTest('Full view opens /today', (t) async {
    final engine = await openEngine(t, messages: [guessed()]);
    await mountToday(t, const TodaySection(), engine: engine);
    await t.tap(find.byKey(const ValueKey('today-full-view')));
    await t.pumpAndSettle();
    expect(find.text('today page'), findsOneWidget);
  });

  shellTest('an answer for a payment that is gone writes nothing', (t) async {
    final engine = await openEngine(t);
    final ctrl = StreamController<List<TodayPayment>>();
    addTearDown(ctrl.close);
    await mountToday(
      t,
      const TodaySection(),
      engine: engine,
      overrides: [todayPaymentsProvider.overrideWith((ref) => ctrl.stream)],
    );
    ctrl.add([_payment(1)]);
    await t.pumpAndSettle();
    await t.tap(_inTop(find.byKey(const ValueKey('pill-yes'))));
    ctrl.add([]);
    await settleReal(t);
    expect((await t.runAsync(engine.rules))!, isEmpty);
  });

  shellTest('Today comes before Just paid on Home', (t) async {
    final engine = await openEngine(t);
    await mountToday(
      t,
      const Column(children: [TodaySection(), JustPaidSection()]),
      engine: engine,
      overrides: [
        todayPaymentsProvider.overrideWith(
          (ref) => Stream.value([_payment(1)]),
        ),
        categoryQuestionsProvider.overrideWith(
          (ref) => Stream.value([question(key: 'x', id: 9)]),
        ),
      ],
    );
    expect(
      t.getTopLeft(find.text("Today's transactions")).dy,
      lessThan(t.getTopLeft(find.text('Just paid')).dy),
    );
  });

  shellTest('at IST midnight an unsorted card moves to Just paid', (t) async {
    final engine = await openEngine(t);
    // 23:30 IST: thirty minutes to the new day.
    final now = DateTime.utc(2026, 12, 10, 18);
    var midnightPassed = false;
    await mountToday(
      t,
      Consumer(
        builder: (context, ref, _) {
          ref.watch(todayRolloverProvider);
          return const Column(children: [TodaySection(), JustPaidSection()]);
        },
      ),
      engine: engine,
      now: now,
      overrides: [
        todayPaymentsProvider.overrideWith(
          (ref) => Stream.value(midnightPassed ? [] : [_payment(1)]),
        ),
        categoryQuestionsProvider.overrideWith(
          (ref) => Stream.value(
            midnightPassed ? [question(key: 'txn:1', id: 1)] : [],
          ),
        ),
      ],
    );
    expect(find.text("Today's transactions"), findsOneWidget);
    expect(find.text('Just paid'), findsNothing);
    midnightPassed = true;
    await t.pump(const Duration(minutes: 29));
    expect(find.text("Today's transactions"), findsOneWidget);
    await t.pump(const Duration(minutes: 2));
    await t.pumpAndSettle();
    expect(find.text("Today's transactions"), findsNothing);
    expect(find.text('Just paid'), findsOneWidget);
  });

  group('layout', () {
    shellTest('fits 320 dp at 200% text, light, with a long payee', (t) async {
      await _mountFixed(
        t,
        [
          _payment(
            1,
            payee: 'A very long payee name that keeps going and going on',
            paise: 99999999900,
          ),
        ],
        size: const Size(320, 1600),
        textScale: 2,
        dark: false,
      );
      expect(t.takeException(), isNull);
      await t.tap(_inTop(find.byKey(const ValueKey('pill-change'))));
      await settleReal(t);
      expect(t.takeException(), isNull);
    });

    shellTest('shows ₹99,99,99,999 whole', (t) async {
      await _mountFixed(t, [_payment(1, paise: 99999999900)]);
      expect(
        find.textContaining('₹99,99,99,999', findRichText: true),
        findsWidgets,
      );
      expect(t.takeException(), isNull);
    });
  });

  shellTest('Later on the only payment brings it straight back', (t) async {
    final engine = await openEngine(t, messages: [guessed()]);
    await mountToday(t, const TodaySection(), engine: engine);
    await _swipe(t, -300);
    expect(find.byType(QuestionCard), findsOneWidget);
    expect((await todayOf(t, engine)).single.snoozed, isTrue);
  });

  shellTest('a failed Later does not remount the card later', (t) async {
    final ctrl = await _fed(t, null, [_payment(1), _payment(2)]);
    await _swipe(t, -300);
    expect(t.takeException(), isNotNull);
    ctrl.add([_payment(1), _payment(2), _payment(3)]);
    await t.pumpAndSettle();
    expect(t.widget<QuestionCard>(_top).question.key, 'txn:1');
  });

  shellTest('a payment that vanishes mid swipe is not answered', (t) async {
    final engine = await openEngine(t);
    final ctrl = await _fed(t, engine, [_payment(1), _payment(2)]);
    await t.fling(_top, const Offset(300, 0), 2000);
    ctrl.add([_payment(2)]);
    await settleReal(t);
    ctrl.add(const []);
    await t.pumpAndSettle();
    expect(find.text("Today's transactions"), findsNothing);
    expect(t.takeException(), isNull);
    expect((await t.runAsync(engine.rules))!, isEmpty);
  });

  shellTest('an answer that changed while the card flies answers nothing', (
    t,
  ) async {
    final engine = await openEngine(t);
    final ctrl = await _fed(t, engine, [_payment(1), _payment(2)]);
    await t.fling(_top, const Offset(300, 0), 2000);
    ctrl.add([_payment(1, guess: 'groceries'), _payment(2)]);
    await settleReal(t);
    expect((await t.runAsync(engine.rules))!, isEmpty);
    expect(find.byType(QuestionCard), findsWidgets);
  });

  shellTest('a payment gone when its answer lands comes back', (t) async {
    final engine = await openEngine(t);
    // Not in the provider's list when the answer is written.
    final ctrl = await _fed(t, engine, [_payment(1), _payment(2)]);
    await t.tap(_inTop(find.byKey(const ValueKey('pill-yes'))));
    ctrl.add([_payment(2)]);
    await settleReal(t);
    expect((await t.runAsync(engine.rules))!, isEmpty);
  });

  shellTest('the screen-reader yes flips a card with no guess', (t) async {
    final handle = t.ensureSemantics();
    final engine = await openEngine(t);
    await _fed(t, engine, [_payment(1, guess: null)]);
    expect(t.widget<QuestionCard>(_top).flipped, isFalse);
    _readerAct(t, 'Pick a category');
    await t.pumpAndSettle();
    expect(t.widget<QuestionCard>(_top).flipped, isTrue);
    // Turned over, Yes has nothing to say yes to: it says pick first.
    _readerAct(t, 'Pick a category');
    await t.pump();
    expect(find.text('Pick a category first'), findsOneWidget);
    await t.pumpAndSettle();
    expect(t.widget<QuestionCard>(_top).flipped, isTrue);
    handle.dispose();
  });

  shellTest('on a flipped card the screen-reader Later sends it back', (
    t,
  ) async {
    final handle = t.ensureSemantics();
    final engine = await openEngine(t, messages: [guessed(), noGuess(hour: 4)]);
    await mountToday(t, const TodaySection(), engine: engine);
    await t.tap(_inTop(find.byKey(const ValueKey('pill-change'))));
    await t.pumpAndSettle();
    final first = t.widget<QuestionCard>(_top).question.key;
    _readerAct(t, 'Later');
    await settleReal(t);
    expect(t.widget<QuestionCard>(_top).question.key, isNot(first));
    handle.dispose();
  });

  shellTest('the provider reads again once the ledger settles', (t) async {
    final engine = await openEngine(t, messages: [guessed()]);
    final settled = StreamController<bool>();
    addTearDown(settled.close);
    await mountToday(
      t,
      const TodaySection(),
      engine: engine,
      settled: false,
      overrides: [settledProvider.overrideWith((ref) => settled.stream)],
    );
    settled.add(false);
    await settleReal(t);
    expect(find.text("Today's transactions"), findsNothing);
    settled.add(true);
    await settleReal(t);
    await settleReal(t);
    expect(find.text("Today's transactions"), findsOneWidget);
  });

  shellTest('a payment that is still live is answered even if it changed', (
    t,
  ) async {
    final engine = await openEngine(t);
    final ctrl = await _fed(t, engine, [_payment(1), _payment(2)]);
    await t.fling(_top, const Offset(300, 0), 2000);
    // Same payment, new amount, same guess: it is live, so it is answered.
    ctrl.add([_payment(1, paise: 99900), _payment(2)]);
    await settleReal(t);
    final rules = (await t.runAsync(engine.rules))!;
    expect(rules.single.pattern, 'swiggy');
    expect(rules.single.category, 'food');
  });
}
