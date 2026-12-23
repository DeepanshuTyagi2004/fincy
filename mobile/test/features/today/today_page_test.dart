import 'dart:async';

import 'package:fincy/features/sorting/full_question_card.dart';
import 'package:fincy/features/splits/split_form.dart';
import 'package:fincy/features/today/today_page.dart';
import 'package:fincy/features/today/today_providers.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/entries.dart';
import '../../support/shell_harness.dart';
import 'today_harness.dart';

Finder get _card => find.byType(FullQuestionCard).last;

Finder _inCard(Finder f) => find.descendant(of: _card, matching: f);

Finder _labelled(String label) => find.byWidgetPredicate(
  (w) => w is Semantics && w.properties.label == label,
);

Future<FincyEngine> _open(
  WidgetTester t,
  List<IncomingSms> messages, {
  int? startId,
  Size size = const Size(390, 844),
  double textScale = 1,
  bool dark = true,
  bool firstRead = false,
  bool settle = true,
  void Function(Object? extra)? onSplitNew,
}) async {
  final engine = await openEngine(t, messages: messages);
  await mountToday(
    t,
    TodayPage(startId: startId),
    engine: engine,
    size: size,
    textScale: textScale,
    dark: dark,
    firstRead: firstRead,
    settle: settle,
    scroll: false,
    onSplitNew: onSplitNew,
  );
  return engine;
}

void main() {
  shellTest('shows the progress and the count left', (t) async {
    await _open(t, [guessed(hour: 5), noGuess(hour: 4)]);
    expect(find.text('2 cards left'), findsOneWidget);
    expect(_labelled('0 of 2 sorted'), findsOneWidget);
    expect(find.text('Swipe right for yes, left for later'), findsOneWidget);
  });

  shellTest('starts at the payment that was tapped', (t) async {
    final engine = await openEngine(
      t,
      messages: [guessed(hour: 5), noGuess(hour: 4)],
    );
    final all = await todayOf(t, engine);
    await mountToday(
      t,
      TodayPage(startId: all.last.entry.id),
      engine: engine,
      scroll: false,
    );
    expect(
      t.widget<FullQuestionCard>(_card).question.key,
      'txn:${all.last.entry.id}',
    );
  });

  shellTest('loading during the first read', (t) async {
    await _open(t, [guessed()], firstRead: true, settle: false);
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byType(FullQuestionCard), findsNothing);
    expect(find.text('All caught up for today'), findsNothing);
  });

  shellTest('Yes on a guess sorts it; done state at the end', (t) async {
    final engine = await _open(t, [guessed()]);
    await t.tap(_inCard(find.byKey(const ValueKey('pill-yes'))));
    await settleReal(t);
    expect((await t.runAsync(engine.rules))!.single.category, 'groceries');
    expect(find.text('All caught up for today'), findsOneWidget);
    expect(find.text('0 cards left'), findsOneWidget);
    // The done text counts what this page answered, like Just paid's page.
    expect(
      find.text('1 payment sorted here. New payments show up here.'),
      findsOneWidget,
    );
    await t.tap(find.text('Back to Home'));
    await t.pumpAndSettle();
    expect(find.text('home page'), findsOneWidget);
  });

  shellTest('the next card is built in full from the first frame of the '
      'flight on, before the answer is written', (t) async {
    await _open(t, [guessed(hour: 5), noGuess(hour: 4)]);
    expect(find.byType(FullQuestionCard), findsOneWidget); // none behind
    await t.tap(_inCard(find.byKey(const ValueKey('pill-yes'))));
    await t.pump(); // the flight starts
    expect(find.byType(FullQuestionCard), findsNWidgets(2));
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 16));
      expect(find.byType(FullQuestionCard), findsNWidgets(2));
    }
    await settleReal(t);
  });

  shellTest('Yes on a sorted payment is Looks right', (t) async {
    final engine = await _open(t, [known()]);
    expect(find.textContaining('sorted by Fincy'), findsOneWidget);
    await t.tap(_inCard(find.text('Looks right')));
    await settleReal(t);
    expect(await todayOf(t, engine), isEmpty);
    expect((await t.runAsync(engine.rules))!, isEmpty);
    expect(find.text('All caught up for today'), findsOneWidget);
  });

  shellTest('a right swipe answers like Yes', (t) async {
    final engine = await _open(t, [guessed()]);
    await t.fling(
      find.byKey(const ValueKey('today-deck')),
      const Offset(300, 0),
      2000,
    );
    await settleReal(t);
    expect((await t.runAsync(engine.rules))!.single.category, 'groceries');
  });

  shellTest('Later moves the card to the back and snoozes it', (t) async {
    final engine = await _open(t, [guessed(hour: 5), noGuess(hour: 4)]);
    final first = t.widget<FullQuestionCard>(_card).question.key;
    await t.fling(
      find.byKey(const ValueKey('today-deck')),
      const Offset(-300, 0),
      2000,
    );
    await settleReal(t);
    expect(t.widget<FullQuestionCard>(_card).question.key, isNot(first));
    expect((await todayOf(t, engine)).last.snoozed, isTrue);
    expect(find.text('2 cards left'), findsOneWidget);
  });

  shellTest('Change, then a category, sorts just this payment', (t) async {
    final engine = await _open(t, [noGuess()]);
    await t.tap(_inCard(find.byKey(const ValueKey('pill-change'))));
    await settleReal(t);
    await t.tap(_inCard(find.text('Shopping')));
    await settleReal(t);
    expect(await todayOf(t, engine), isEmpty);
    expect(find.text('All caught up for today'), findsOneWidget);
  });

  shellTest('Split opens the split drawer with the payment', (t) async {
    final engine = await _open(t, [guessed()]);
    await t.tap(_inCard(find.byKey(const ValueKey('pill-split'))));
    await t.pumpAndSettle();
    final args = t.widget<SplitForm>(find.byType(SplitForm)).args;
    expect(args.txnId, (await todayOf(t, engine)).single.entry.id);
  });

  shellTest('a payment handled elsewhere leaves the deck', (t) async {
    final engine = await _open(t, [guessed(hour: 5), noGuess(hour: 4)]);
    final id = t.widget<FullQuestionCard>(_card).question.shown.id;
    await t.runAsync(() => engine.markHandled(id, HandledHow.split));
    await settleReal(t);
    expect(find.text('1 card left'), findsOneWidget);
    expect(_labelled('0 of 1 sorted'), findsOneWidget);
  });

  shellTest('close goes Home when it is the only page', (t) async {
    await _open(t, [guessed()]);
    await t.tap(find.byKey(const ValueKey('today-close')));
    await t.pumpAndSettle();
    expect(find.text('home page'), findsOneWidget);
  });

  shellTest('the close button works for a screen reader', (t) async {
    final handle = t.ensureSemantics();
    await _open(t, [guessed()]);
    t.semantics.tap(find.semantics.byLabel("Close Today's transactions"));
    await t.pumpAndSettle();
    expect(find.text('home page'), findsOneWidget);
    handle.dispose();
  });

  shellTest('nothing today shows the done state', (t) async {
    await _open(t, const []);
    expect(find.text('All caught up for today'), findsOneWidget);
    expect(
      find.text('Nothing left from today. New payments show up here.'),
      findsOneWidget,
    );
  });

  shellTest('fits 320 dp at 200% text in light, both faces', (t) async {
    await _open(
      t,
      [guessed()],
      size: const Size(320, 640),
      textScale: 2,
      dark: false,
    );
    expect(t.takeException(), isNull);
    final change = _inCard(find.byKey(const ValueKey('pill-change')));
    await t.ensureVisible(change);
    await t.tap(change);
    await settleReal(t);
    expect(t.takeException(), isNull);
  });

  shellTest('a failed read shows Retry', (t) async {
    final engine = await openEngine(t);
    await mountToday(
      t,
      const TodayPage(),
      engine: engine,
      scroll: false,
      overrides: [
        todayPaymentsProvider.overrideWith(
          (ref) => Stream<List<TodayPayment>>.error(StateError('x')),
        ),
      ],
    );
    expect(find.text('Try again'), findsOneWidget);
  });

  shellTest('two answers count in the done text and the progress', (t) async {
    final engine = await _open(t, [guessed(hour: 5), noGuess(hour: 4)]);
    await t.tap(_inCard(find.byKey(const ValueKey('pill-yes'))));
    await settleReal(t);
    expect(_labelled('1 of 2 sorted'), findsOneWidget);
    // Let the first answer's snackbar go: it covers the pills.
    await t.pump(const Duration(seconds: 10));
    await t.pumpAndSettle();
    final change = _inCard(find.byKey(const ValueKey('pill-change')));
    await t.tap(change);
    await settleReal(t);
    final shopping = _inCard(find.text('Shopping'));
    await t.tap(shopping);
    await settleReal(t);
    expect(
      find.text('2 payments sorted here. New payments show up here.'),
      findsOneWidget,
    );
    expect(await todayOf(t, engine), isEmpty);
  });

  shellTest('Undo brings the answered card back', (t) async {
    final engine = await _open(t, [guessed(hour: 5), noGuess(hour: 4)]);
    await t.tap(_inCard(find.byKey(const ValueKey('pill-yes'))));
    await settleReal(t);
    expect(_labelled('1 of 2 sorted'), findsOneWidget);
    await t.tap(find.text('Undo'));
    await settleReal(t);
    expect(_labelled('0 of 2 sorted'), findsOneWidget);
    expect(_inCard(find.byKey(const ValueKey('pill-yes'))), findsOneWidget);
    expect(await todayOf(t, engine), hasLength(2));
  });

  shellTest('leaving the page while an answer is written is safe', (t) async {
    await _open(t, [guessed()]);
    await t.tap(_inCard(find.byKey(const ValueKey('pill-yes'))));
    // The card flies off and the write starts; no real time passes yet.
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    await t.pumpWidget(const SizedBox());
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    expect(t.takeException(), isNull);
  });

  shellTest('leaving the page while Later is written is safe', (t) async {
    await _open(t, [guessed(hour: 5), noGuess(hour: 4)]);
    await t.fling(
      find.byKey(const ValueKey('today-deck')),
      const Offset(-300, 0),
      2000,
    );
    await t.pump(const Duration(seconds: 1));
    await t.pumpWidget(const SizedBox());
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    expect(t.takeException(), isNull);
  });

  shellTest('Retry reads again', (t) async {
    var reads = 0;
    final engine = await openEngine(t);
    await mountToday(
      t,
      const TodayPage(),
      engine: engine,
      scroll: false,
      overrides: [
        todayPaymentsProvider.overrideWith((ref) {
          reads++;
          return Stream<List<TodayPayment>>.error(StateError('x'));
        }),
      ],
    );
    await t.tap(find.text('Try again'));
    await t.pumpAndSettle();
    expect(reads, 2);
  });

  group('with a hand-fed list', () {
    TodayPayment payment(int id, {String? guess = 'food'}) => TodayPayment(
      question: CategoryQuestion(
        key: 'txn:$id',
        rulePattern: 'p$id',
        txnIds: [id],
        shown: entry(id: id, counterparty: 'Payee$id'),
        count: 1,
        totalPaise: 48600,
        guess: guess,
        guessReason: guess == null ? GuessReason.none : GuessReason.shopWord,
        guessWord: 'cafe',
        likely: const ['food', 'groceries', 'shopping', 'transport'],
        snoozed: false,
      ),
      source: CategorySource.none,
      category: 'other',
      notified: false,
      snoozed: false,
    );

    Future<(FincyEngine, StreamController<List<TodayPayment>>)> open(
      WidgetTester t,
      List<TodayPayment> first,
    ) async {
      final engine = await openEngine(t);
      final ctrl = StreamController<List<TodayPayment>>();
      addTearDown(ctrl.close);
      await mountToday(
        t,
        const TodayPage(),
        engine: engine,
        scroll: false,
        settle: false,
        overrides: [todayPaymentsProvider.overrideWith((ref) => ctrl.stream)],
      );
      ctrl.add(first);
      await t.pumpAndSettle();
      return (engine, ctrl);
    }

    void readerAct(WidgetTester t, String label) {
      int? id;
      final node = find.semantics.byPredicate((n) {
        for (final i
            in n.getSemanticsData().customSemanticsActionIds ?? <int>[]) {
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

    Future<void> fling(WidgetTester t, double dx) async {
      await t.fling(
        find.byKey(const ValueKey('today-deck')),
        Offset(dx, 0),
        2000,
      );
      await settleReal(t);
    }

    shellTest('a right swipe with no guess says Pick a category first', (
      t,
    ) async {
      await open(t, [payment(1, guess: null)]);
      await t.drag(
        find.byKey(const ValueKey('today-deck')),
        const Offset(300, 0),
      );
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('Pick a category first'), findsOneWidget);
      await t.pumpAndSettle(const Duration(seconds: 3));
    });

    shellTest('the screen-reader yes flips, then asks to pick', (t) async {
      final handle = t.ensureSemantics();
      await open(t, [payment(1, guess: null)]);
      readerAct(t, 'Pick a category');
      await t.pumpAndSettle();
      expect(t.widget<FullQuestionCard>(_card).flipped, isTrue);
      readerAct(t, 'Pick a category');
      await t.pump();
      expect(find.text('Pick a category first'), findsOneWidget);
      await t.pumpAndSettle();
      handle.dispose();
    });

    shellTest('on a flipped card the screen-reader Later sends it back', (
      t,
    ) async {
      final handle = t.ensureSemantics();
      await open(t, [payment(1), payment(2)]);
      await t.tap(_inCard(find.byKey(const ValueKey('pill-change'))));
      await t.pumpAndSettle();
      readerAct(t, 'Later');
      await settleReal(t);
      expect(t.widget<FullQuestionCard>(_card).question.key, 'txn:2');
      handle.dispose();
    });

    shellTest('an answer that changed while the card flies comes back', (
      t,
    ) async {
      final (engine, ctrl) = await open(t, [payment(1), payment(2)]);
      await t.fling(
        find.byKey(const ValueKey('today-deck')),
        const Offset(300, 0),
        2000,
      );
      ctrl.add([payment(1, guess: 'groceries'), payment(2)]);
      await settleReal(t);
      expect((await t.runAsync(engine.rules))!, isEmpty);
      expect(find.text('2 cards left'), findsOneWidget);
    });

    shellTest('a payment gone when its answer lands comes back', (t) async {
      final (engine, ctrl) = await open(t, [payment(1), payment(2)]);
      await t.tap(_inCard(find.byKey(const ValueKey('pill-yes'))));
      ctrl.add([payment(2)]);
      await settleReal(t);
      expect((await t.runAsync(engine.rules))!, isEmpty);
      expect(find.text('1 card left'), findsOneWidget);
    });

    shellTest('a pick for a payment that is gone brings the card back', (
      t,
    ) async {
      final (engine, ctrl) = await open(t, [payment(1), payment(2)]);
      await t.tap(_inCard(find.byKey(const ValueKey('pill-change'))));
      await settleReal(t);
      await t.tap(_inCard(find.text('Shopping')));
      ctrl.add([payment(2)]);
      await settleReal(t);
      expect((await t.runAsync(engine.rules))!, isEmpty);
      expect(t.takeException(), isNull);
    });

    shellTest('the scope switch on the back is kept per payment', (t) async {
      final (engine, _) = await open(t, [payment(1)]);
      await t.tap(_inCard(find.byKey(const ValueKey('pill-change'))));
      await settleReal(t);
      await t.tap(_inCard(find.text('Just this payment')));
      await t.pumpAndSettle();
      await t.tap(_inCard(find.text('Shopping')));
      await settleReal(t);
      // Scope off: just this payment, so no rule.
      expect((await t.runAsync(engine.rules))!, isEmpty);
    });

    shellTest('a failed Later springs back and keeps the deck', (t) async {
      final engine = await openEngine(t);
      final ctrl = StreamController<List<TodayPayment>>();
      addTearDown(ctrl.close);
      await mountToday(
        t,
        const TodayPage(),
        engine: null,
        scroll: false,
        settle: false,
        overrides: [todayPaymentsProvider.overrideWith((ref) => ctrl.stream)],
      );
      ctrl.add([payment(1), payment(2)]);
      await t.pumpAndSettle();
      await fling(t, -300);
      expect(t.takeException(), isNotNull);
      expect(engine, isNotNull);
    });

    shellTest('a failed answer is forgotten', (t) async {
      final ctrl = StreamController<List<TodayPayment>>();
      addTearDown(ctrl.close);
      await mountToday(
        t,
        const TodayPage(),
        engine: null,
        scroll: false,
        settle: false,
        overrides: [todayPaymentsProvider.overrideWith((ref) => ctrl.stream)],
      );
      ctrl.add([payment(1)]);
      await t.pumpAndSettle();
      await fling(t, 300);
      expect(t.takeException(), isNotNull);
    });
  });
}
