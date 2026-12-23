import 'dart:async';

import 'package:fincy/app/format.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/features/home/home_page.dart';
import 'package:fincy/app/theme/home_tokens.dart';
import 'package:fincy/features/shell/fincy_snack.dart';
import 'package:fincy/features/sorting/just_paid_page.dart';
import 'package:fincy/features/sorting/question_parts.dart';
import 'package:fincy/widgets/fincy_card.dart';
import 'package:fincy/features/sorting/full_question_card.dart';
import 'package:fincy/features/sorting/sorting_providers.dart';
import 'package:fincy/features/splits/split_form.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:fincy/widgets/states.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/entries.dart';
import '../../support/profile_harness.dart';
import '../../support/pump_fincy.dart';
import '../../support/questions.dart';
import '../../support/shell_harness.dart';

Finder _labelled(String label) => find.byWidgetPredicate(
  (w) => w is Semantics && w.properties.label == label,
);

Finder _text(String t) => find.text(t, findRichText: true);

CategoryQuestion _q(
  int n, {
  String? guess = 'food',
  String? rulePattern,
  int count = 1,
}) => question(
  count: count,
  key: 'payee$n',
  rulePattern: rulePattern ?? 'payee$n',
  guess: guess,
  counterparty: 'Payee$n',
  id: n,
);

/// Opens `/just-paid` on a real engine, with the questions fed by [stream].
Future<FincyEngine> _open(
  WidgetTester tester,
  StreamController<List<CategoryQuestion>> stream, {
  double textScale = 1,
  bool dark = true,
  Size size = const Size(390, 844),
  String location = '/just-paid',
  bool settle = true,
  bool reducedMotion = false,
}) async {
  final engine = await openEngine(tester);
  await pumpApp(
    tester,
    engine,
    reducedMotion: reducedMotion,
    initialLocation: location,
    settle: settle,
    textScale: textScale,
    dark: dark,
    size: size,
    overrides: [categoryQuestionsProvider.overrideWith((ref) => stream.stream)],
  );
  if (settle) await settleReal(tester);
  return engine;
}

StreamController<List<CategoryQuestion>> _feed(List<CategoryQuestion> qs) {
  final c = StreamController<List<CategoryQuestion>>();
  c.add(qs);
  addTearDown(c.close);
  return c;
}

/// Lets the answer's engine write finish in real time, then settles frames.
Future<void> _after(WidgetTester tester, Future<void> Function() act) async {
  await act();
  await settleReal(tester);
}

Future<void> _swipe(WidgetTester tester, double dx) => _after(
  tester,
  () => tester.fling(
    find.byKey(const ValueKey('just-paid-deck')),
    Offset(dx, 0),
    2000,
  ),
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

void main() {
  shellTest('top bar has close, progress and the count left only', (
    tester,
  ) async {
    await _open(tester, _feed([_q(1), _q(2), _q(3)]));
    expect(find.byKey(const ValueKey('just-paid-close')), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const ValueKey('just-paid-close'))),
      const Size(48, 48),
    );
    expect(_text('3 cards left'), findsOneWidget);
    expect(_labelled('0 of 3 sorted'), findsOneWidget);
    expect(_text('Swipe right for yes, left for later'), findsOneWidget);
    expect(_text('Just paid'), findsNothing);
  });

  shellTest('close pops when pushed, else goes Home', (tester) async {
    await _open(tester, _feed([_q(1)]), location: '/home');
    GoRouter.of(tester.element(find.byType(HomePage))).push('/just-paid');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('just-paid-close')));
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);
  });

  shellTest('close goes Home when it is the only page', (tester) async {
    await _open(tester, _feed([_q(1)]));
    await tester.tap(find.byKey(const ValueKey('just-paid-close')));
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);
  });

  shellTest('the close button works for a screen reader', (tester) async {
    final handle = tester.ensureSemantics();
    await _open(tester, _feed([_q(1)]));
    tester.semantics.tap(find.semantics.byLabel('Close Just paid'));
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);
    handle.dispose();
  });

  shellTest('loading, then an error with Retry', (tester) async {
    final feed = StreamController<List<CategoryQuestion>>();
    addTearDown(feed.close);
    await _open(tester, feed, settle: false);
    expect(find.byType(LoadingState), findsOneWidget);
    feed.addError(StateError('boom'));
    await settleReal(tester);
    expect(find.byType(ErrorState), findsOneWidget);
    await tester.tap(find.byType(FincyButton));
    await settleReal(tester);
  });

  shellTest('the deck is a snapshot and answers do not reshuffle it', (
    tester,
  ) async {
    final feed = _feed([_q(1), _q(2)]);
    await _open(tester, feed);
    feed.add([_q(9), _q(1), _q(2)]);
    await settleReal(tester);
    expect(_text('2 cards left'), findsOneWidget);
    expect(_text('Payee1'), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('pill-yes')));
    await settleReal(tester);
    expect(_text('Payee2'), findsWidgets);
    expect(_text('Payee9'), findsNothing);
    expect(_text('1 card left'), findsOneWidget);
  });

  shellTest('the next card shows its payee from the first frame of the flight '
      'on, before the answer is written', (tester) async {
    await _open(tester, _feed([_q(1), _q(2)]));
    expect(_text('Payee2'), findsNothing); // an empty surface behind
    await tester.tap(find.byKey(const ValueKey('pill-yes')));
    await tester.pump(); // the flight starts
    expect(_text('Payee2'), findsWidgets);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(_text('Payee2'), findsWidgets);
    }
    expect(_text('Payee1'), findsWidgets); // still flying
    await settleReal(tester);
  });

  shellTest('progress counts answered of the snapshot', (tester) async {
    await _open(tester, _feed([_q(1), _q(2), _q(3)]));
    await tester.tap(find.byKey(const ValueKey('pill-yes')));
    await settleReal(tester);
    expect(_labelled('1 of 3 sorted'), findsOneWidget);
    expect(_text('2 cards left'), findsOneWidget);
    final bar = tester.getSize(
      find.byKey(const ValueKey('just-paid-progress')),
    );
    final track = tester.getSize(find.byKey(const ValueKey('just-paid-deck')));
    expect(bar.width, greaterThan(0));
    expect(bar.width, lessThan(track.width));
  });

  shellTest('Later moves the card to the end of the snapshot', (tester) async {
    await _open(tester, _feed([_q(1), _q(2)]));
    await _swipe(tester, -700);
    expect(find.byKey(const ValueKey('card-payee2')), findsOneWidget);
    expect(_text('2 cards left'), findsOneWidget);
    await _swipe(tester, -700);
    expect(find.byKey(const ValueKey('card-payee1')), findsOneWidget);
    expect(_labelled('0 of 2 sorted'), findsOneWidget);
  });

  shellTest('swiping right answers with the guess and says so', (tester) async {
    await _open(tester, _feed([_q(1), _q(2)]));
    await _swipe(tester, 700);
    expect(
      _text('Payee1 is Food. Every Payee1 payment from now on.'),
      findsOneWidget,
    );
    expect(_text('1 card left'), findsOneWidget);
  });

  shellTest('Undo brings the answered card back', (tester) async {
    await _open(tester, _feed([_q(1), _q(2)]));
    await _swipe(tester, 700);
    expect(_text('1 card left'), findsOneWidget);
    await _after(tester, () => tester.tap(find.text('Undo')));
    expect(_text('2 cards left'), findsOneWidget);
    expect(_labelled('0 of 2 sorted'), findsOneWidget);
    expect(find.byKey(const ValueKey('card-payee1')), findsOneWidget);
  });

  /// How far the top card has moved right of where it rests.
  double topDx(WidgetTester t) =>
      t.getCenter(find.byKey(const ValueKey('card-payee1'))).dx - 195;

  double previewOpacity(WidgetTester t) => t
      .widget<Opacity>(find.byKey(const ValueKey('swipeDeckPreviewRight')))
      .opacity;

  /// The card stays in view for 4 frames (a button answer must be seen), the
  /// preview ramps with it, then the card leaves to the right.
  Future<void> flyingRight(WidgetTester t) async {
    final width = t.getSize(find.byKey(const ValueKey('card-payee1'))).width;
    expect(previewOpacity(t), lessThan(1));
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 16));
      expect(topDx(t), lessThan(width / 2));
    }
    expect(previewOpacity(t), greaterThan(0));
    var left = false;
    for (var i = 0; i < 60 && !left; i++) {
      await t.pump(const Duration(milliseconds: 16));
      left = topDx(t) > width / 2;
    }
    expect(left, isTrue);
    await settleReal(t);
  }

  /// Reduced motion: no travel, the card fades where it is, preview shown.
  Future<void> fadingOut(WidgetTester t) async {
    await t.pump(const Duration(milliseconds: 20));
    await t.pump(const Duration(milliseconds: 100));
    expect(topDx(t), 0);
    expect(previewOpacity(t), 1);
    expect(find.byKey(const ValueKey('card-payee1')), findsOneWidget);
    await settleReal(t);
  }

  for (final reduced in [false, true]) {
    final tag = reduced ? 'reduced motion' : 'motion';
    final check = reduced ? fadingOut : flyingRight;

    shellTest('Yes flies the card off ($tag)', (tester) async {
      await _open(tester, _feed([_q(1), _q(2)]), reducedMotion: reduced);
      await tester.tap(find.byKey(const ValueKey('pill-yes')));
      await check(tester);
      expect(find.byKey(const ValueKey('card-payee1')), findsNothing);
      expect(_text('1 card left'), findsOneWidget);
    });

    shellTest('a category row on the back flies the card off ($tag)', (
      tester,
    ) async {
      await _open(tester, _feed([_q(1), _q(2)]), reducedMotion: reduced);
      await tester.tap(find.byKey(const ValueKey('pill-change')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('cat-groceries')));
      await check(tester);
      expect(find.byKey(const ValueKey('card-payee1')), findsNothing);
      expect(_text('1 card left'), findsOneWidget);
    });
  }

  for (final reduced in [false, true]) {
    final tag = reduced ? 'reduced motion' : 'motion';

    shellTest('a second row tapped mid-flight is ignored ($tag)', (
      tester,
    ) async {
      final engine = await _open(
        tester,
        _feed([_q(1), _q(2)]),
        reducedMotion: reduced,
      );
      await tester.tap(find.byKey(const ValueKey('pill-change')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('cat-groceries')));
      await tester.pump(const Duration(milliseconds: 16));
      await tester.tap(
        find.byKey(const ValueKey('cat-transport')).last,
        warnIfMissed: false,
      );
      await settleReal(tester);
      final rules = (await tester.runAsync(engine.rules))!;
      expect(rules.map((r) => r.category), ['groceries']);
      expect(_text('1 card left'), findsOneWidget);
    });

    shellTest('Yes tapped twice answers once ($tag)', (tester) async {
      final engine = await _open(
        tester,
        _feed([_q(1), _q(2)]),
        reducedMotion: reduced,
      );
      await tester.tap(find.byKey(const ValueKey('pill-yes')));
      await tester.pump(const Duration(milliseconds: 16));
      // The next card is built too; the card in flight is the top one.
      await tester.tap(
        find.byKey(const ValueKey('pill-yes')).last,
        warnIfMissed: false,
      );
      await settleReal(tester);
      expect((await tester.runAsync(engine.rules))!, hasLength(1));
      expect(_text('1 card left'), findsOneWidget);
    });
  }

  group('the deck eases when a snack comes and goes', () {
    for (final reduced in [false, true]) {
      shellTest(reduced ? 'reduced motion: at once' : 'in motion: eased', (
        tester,
      ) async {
        await _open(tester, _feed([_q(1)]), reducedMotion: reduced);
        addTearDown(() => fincySnackClearance.value = 0);
        final deck = find.byKey(const ValueKey('just-paid-deck'));
        final before = tester.getRect(deck).bottom;
        fincySnackClearance.value = 100;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 16));
        final mid = tester.getRect(deck).bottom;
        if (reduced) {
          expect(mid, before - 100);
        } else {
          expect(mid, lessThan(before));
          expect(mid, greaterThan(before - 100));
        }
        await tester.pumpAndSettle();
        expect(tester.getRect(deck).bottom, before - 100);
      });
    }
  });

  shellTest('flip to the full back and answer from the list', (tester) async {
    await _open(tester, _feed([_q(1), _q(2)]));
    await tester.tap(find.byKey(const ValueKey('pill-change')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('full-scope-1')));
    await tester.pumpAndSettle();
    await _after(
      tester,
      () => tester.tap(find.byKey(const ValueKey('cat-groceries'))),
    );
    expect(_text('This Payee1 payment is Groceries.'), findsOneWidget);
    expect(find.byKey(const ValueKey('card-payee2')), findsOneWidget);
    expect(_text('1 card left'), findsOneWidget);
    // One answer was for one payment only: no promise about new ones.
    await _swipe(tester, 700);
    expect(_text('2 payments sorted.'), findsOneWidget);
  });

  shellTest('the back button flips back; a flipped card does not swipe', (
    tester,
  ) async {
    await _open(tester, _feed([_q(1), _q(2)]));
    await tester.tap(find.byKey(const ValueKey('pill-change')));
    await tester.pumpAndSettle();
    await _swipe(tester, 700);
    expect(find.byKey(const ValueKey('cat-search')), findsOneWidget);
    expect(_text('2 cards left'), findsOneWidget);
    await _swipe(tester, -700);
    expect(_text('2 cards left'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('full-back-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('cat-search')), findsNothing);
  });

  shellTest('a card with no guess does not swipe right', (tester) async {
    await _open(tester, _feed([_q(1, guess: null), _q(2)]));
    await _swipe(tester, 700);
    expect(_text('2 cards left'), findsOneWidget);
    expect(find.byKey(const ValueKey('card-payee1')), findsOneWidget);
    // Picking from the back answers it.
    await tester.tap(find.byKey(const ValueKey('pill-change')));
    await tester.pumpAndSettle();
    final row = find.byKey(const ValueKey('cat-shopping'));
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await _after(tester, () => tester.tap(row));
    expect(
      _text('Payee1 is Shopping. Every Payee1 payment from now on.'),
      findsOneWidget,
    );
  });

  shellTest('the screen-reader right action flips a card with no guess', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _open(tester, _feed([_q(1, guess: null), _q(2)]));
    expect(find.byKey(const ValueKey('cat-search')), findsNothing);
    final actions = find.semantics.byPredicate(
      (n) => n.getSemanticsData().customSemanticsActionIds?.isNotEmpty ?? false,
    );
    final id = actions
        .evaluate()
        .single
        .getSemanticsData()
        .customSemanticsActionIds!
        .firstWhere(
          (i) => CustomSemanticsAction.getAction(i)!.label == 'Pick a category',
        );
    tester.semantics.performAction(
      actions,
      SemanticsAction.customAction,
      args: id,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('cat-search')), findsOneWidget);
    expect(_text('2 cards left'), findsOneWidget);
    handle.dispose();
  });

  group('screen-reader actions on a flipped card', () {
    shellTest('Later sends it to the back', (tester) async {
      final handle = tester.ensureSemantics();
      await _open(tester, _feed([_q(1), _q(2)]));
      await tester.tap(find.byKey(const ValueKey('pill-change')));
      await tester.pumpAndSettle();
      _readerAct(tester, 'Later');
      await settleReal(tester);
      expect(
        tester
            .widget<FullQuestionCard>(find.byType(FullQuestionCard))
            .question
            .key,
        'payee2',
      );
      expect(_text('2 cards left'), findsOneWidget);
      handle.dispose();
    });

    shellTest('yes takes the guess', (tester) async {
      final handle = tester.ensureSemantics();
      await _open(tester, _feed([_q(1), _q(2)]));
      await tester.tap(find.byKey(const ValueKey('pill-change')));
      await tester.pumpAndSettle();
      _readerAct(tester, 'Food');
      await settleReal(tester);
      expect(
        _text('Payee1 is Food. Every Payee1 payment from now on.'),
        findsOneWidget,
      );
      expect(_text('1 card left'), findsOneWidget);
      handle.dispose();
    });

    shellTest('yes with no guess says to pick first', (tester) async {
      final handle = tester.ensureSemantics();
      await _open(tester, _feed([_q(1, guess: null), _q(2)]));
      await tester.tap(find.byKey(const ValueKey('pill-change')));
      await tester.pumpAndSettle();
      _readerAct(tester, 'Pick a category');
      await tester.pump();
      expect(_text('Pick a category first'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('cat-search')), findsOneWidget);
      expect(_text('2 cards left'), findsOneWidget);
      handle.dispose();
    });
  });

  for (final dx in [-700.0, 700.0]) {
    shellTest('a blocked drag ($dx) on a turned guessed card shows no hint', (
      tester,
    ) async {
      await _open(tester, _feed([_q(1), _q(2)]));
      await tester.tap(find.byKey(const ValueKey('pill-change')));
      await tester.pumpAndSettle();
      await tester.fling(
        find.byKey(const ValueKey('just-paid-deck')),
        Offset(dx, 0),
        2000,
      );
      await tester.pump();
      expect(_text('Pick a category first'), findsNothing);
      await tester.pumpAndSettle();
      expect(_text('2 cards left'), findsOneWidget);
    });
  }

  shellTest('a payee-less question answers just this payment', (tester) async {
    final q = question(key: 'p', rulePattern: null, counterparty: 'Payee1');
    await _open(tester, _feed([q]));
    await _after(
      tester,
      () => tester.tap(find.byKey(const ValueKey('pill-yes'))),
    );
    expect(_text('This Payee1 payment is Food.'), findsOneWidget);
  });

  shellTest('edge previews show the category on a right drag', (tester) async {
    await _open(tester, _feed([_q(1), _q(2)]));
    final deck = find.byKey(const ValueKey('just-paid-deck'));
    final g = await tester.startGesture(tester.getCenter(deck));
    await g.moveBy(const Offset(120, 0));
    await tester.pump();
    expect(_text('Food'), findsWidgets);
    expect(_text('Every Payee1 payment'), findsOneWidget);
    await g.moveBy(const Offset(-240, 0));
    await tester.pump();
    expect(_text('Later'), findsWidgets);
    expect(_text('Back of the stack'), findsOneWidget);
    await g.up();
    await tester.pumpAndSettle();
  });

  shellTest('the preview says Just this payment after the scope changes', (
    tester,
  ) async {
    await _open(tester, _feed([_q(1)]));
    await tester.tap(find.byKey(const ValueKey('pill-change')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('full-scope-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('full-back-button')));
    await tester.pumpAndSettle();
    final deck = find.byKey(const ValueKey('just-paid-deck'));
    final g = await tester.startGesture(tester.getCenter(deck));
    await g.moveBy(const Offset(120, 0));
    await tester.pump();
    expect(_text('Just this payment'), findsOneWidget);
    await g.up();
    await tester.pumpAndSettle();
  });

  shellTest('New category from search answers with the new category', (
    tester,
  ) async {
    await _open(tester, _feed([_q(1), _q(2)]));
    await tester.tap(find.byKey(const ValueKey('pill-change')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('cat-search')), 'gym');
    await tester.pumpAndSettle();
    final create = find.byKey(const ValueKey('cat-create'));
    await tester.ensureVisible(create);
    await tester.pumpAndSettle();
    await tester.tap(create);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('category-name')))
          .controller!
          .text,
      'gym',
    );
    final save = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.text('Save'),
    );
    await tester.ensureVisible(save);
    await tester.pump();
    await tester.tap(save);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    // The card flies off only once the editor sheet has closed.
    expect(topDx(tester), 0);
    expect(find.byType(BottomSheet), findsOneWidget);
    await settleReal(tester);
    expect(
      _text('Payee1 is gym. Every Payee1 payment from now on.'),
      findsOneWidget,
    );
    expect(_text('1 card left'), findsOneWidget);
  });

  shellTest('closing the editor answers nothing', (tester) async {
    await _open(tester, _feed([_q(1)]));
    await tester.tap(find.byKey(const ValueKey('pill-change')));
    await tester.pumpAndSettle();
    final add = find.byKey(const ValueKey('cat-new'));
    await tester.ensureVisible(add);
    await tester.pumpAndSettle();
    await tester.tap(add);
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(_text('1 card left'), findsOneWidget);
    expect(find.byKey(const ValueKey('cat-search')), findsOneWidget);
  });

  shellTest('done state: All caught up and Back to Home goes Home', (
    tester,
  ) async {
    await _open(tester, _feed([_q(1)]));
    await _after(
      tester,
      () => tester.tap(find.byKey(const ValueKey('pill-yes'))),
    );
    expect(_text('All caught up'), findsOneWidget);
    expect(
      _text(
        '1 payment sorted. Fincy will sort new payments to these payees the same way.',
      ),
      findsOneWidget,
    );
    expect(_text('0 cards left'), findsOneWidget);
    expect(_text('Swipe right for yes, left for later'), findsNothing);
    await tester.tap(_text('Back to Home'));
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);
  });

  shellTest('done state: Back to Home pops when pushed', (tester) async {
    await _open(tester, _feed([_q(1)]), location: '/home');
    GoRouter.of(tester.element(find.byType(HomePage))).push('/just-paid');
    await tester.pumpAndSettle();
    await _after(
      tester,
      () => tester.tap(find.byKey(const ValueKey('pill-yes'))),
    );
    await tester.tap(_text('Back to Home'));
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);
    expect(_text('All caught up'), findsNothing);
  });

  group('opened on a question (q)', () {
    String loc(CategoryQuestion q) => Routes.justPaidOf(q.key);
    String topKey(WidgetTester t) =>
        t.widget<FullQuestionCard>(find.byType(FullQuestionCard)).question.key;

    shellTest('that card is first, all are counted', (tester) async {
      await _open(tester, _feed([_q(1), _q(2), _q(3)]), location: loc(_q(2)));
      expect(topKey(tester), 'payee2');
      expect(_text('3 cards left'), findsOneWidget);
      expect(_labelled('0 of 3 sorted'), findsOneWidget);
    });

    shellTest('after it is answered the next card in order shows', (
      tester,
    ) async {
      await _open(tester, _feed([_q(1), _q(2)]), location: loc(_q(2)));
      await _after(
        tester,
        () => tester.tap(find.byKey(const ValueKey('pill-yes'))),
      );
      expect(find.byType(HomePage), findsNothing);
      expect(topKey(tester), 'payee1');
      expect(_text('1 card left'), findsOneWidget);
    });

    shellTest('a key that is not in the list opens the normal deck', (
      tester,
    ) async {
      await _open(tester, _feed([_q(1), _q(2)]), location: loc(_q(9)));
      expect(topKey(tester), 'payee1');
      expect(_text('2 cards left'), findsOneWidget);
    });
  });

  shellTest('no questions at open shows All caught up', (tester) async {
    await _open(tester, _feed(const []));
    expect(_text('All caught up'), findsOneWidget);
    expect(_labelled('0 of 0 sorted'), findsOneWidget);
  });

  shellTest('a card whose payee got sorted meanwhile leaves the deck', (
    tester,
  ) async {
    final feed = _feed([_q(1), _q(2), _q(3)]);
    await _open(tester, feed);
    feed.add([_q(1), _q(3)]);
    await settleReal(tester);
    expect(_text('2 cards left'), findsOneWidget);
    expect(_labelled('0 of 2 sorted'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('pill-yes')));
    await settleReal(tester);
    expect(find.byKey(const ValueKey('card-payee3')), findsOneWidget);
    expect(find.byKey(const ValueKey('card-payee2')), findsNothing);
  });

  shellTest('an answered card gone from the list still counts', (tester) async {
    final feed = _feed([_q(1), _q(2)]);
    await _open(tester, feed);
    await tester.tap(find.byKey(const ValueKey('pill-yes')));
    await settleReal(tester);
    feed.add([_q(2)]);
    await settleReal(tester);
    expect(_labelled('1 of 2 sorted'), findsOneWidget);
    expect(_text('1 card left'), findsOneWidget);
  });

  shellTest('a failed answer forgets the pick from the back', (tester) async {
    final engine = await _open(tester, _feed([_q(1)]));
    await tester.runAsync(engine.close);
    await tester.tap(find.byKey(const ValueKey('pill-change')));
    await tester.pumpAndSettle();
    final row = find.byKey(const ValueKey('cat-groceries'));
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await _after(tester, () => tester.tap(row));
    expect(tester.takeException(), isNotNull);
    final back = find.byKey(const ValueKey('full-back-button'));
    await tester.ensureVisible(back);
    await tester.pumpAndSettle();
    await tester.tap(back);
    await tester.pumpAndSettle();
    final deck = find.byKey(const ValueKey('just-paid-deck'));
    final g = await tester.startGesture(tester.getCenter(deck));
    await g.moveBy(const Offset(120, 0));
    await tester.pump();
    expect(_text('Food'), findsWidgets);
    expect(_text('Groceries'), findsNothing);
    await g.up();
    await tester.pumpAndSettle();
  });

  shellTest('All caught up counts payments, not cards', (tester) async {
    final big = question(key: 'big', rulePattern: 'big', count: 4, id: 1);
    await _open(
      tester,
      _feed([big, question(key: 'p', rulePattern: null, id: 2)]),
    );
    await _after(
      tester,
      () => tester.tap(find.byKey(const ValueKey('pill-yes'))),
    );
    // The first snack covers the pills: swipe the second card.
    await _swipe(tester, 700);
    expect(
      // The payee-less answer wrote no rule, so nothing is promised.
      _text('5 payments sorted.'),
      findsOneWidget,
    );
  });

  group('an answer applies only to the question the user saw', () {
    // Payee [n] with these payments, [shown] the newest.
    CategoryQuestion qOf(int n, List<int> ids) => CategoryQuestion(
      key: 'payee$n',
      rulePattern: null,
      txnIds: ids,
      shown: entry(id: ids.first, counterparty: 'Payee$n'),
      count: ids.length,
      totalPaise: 48600,
      guess: 'food',
      guessReason: GuessReason.shopWord,
      guessWord: 'cafe',
      likely: const ['food', 'groceries', 'shopping', 'transport'],
      snoozed: false,
    );

    int shownId(WidgetTester tester) => tester
        .widget<FullQuestionCard>(find.byType(FullQuestionCard))
        .question
        .shown
        .id;

    shellTest('survivors show the live payment, in snapshot order', (
      tester,
    ) async {
      final feed = _feed([
        qOf(1, [1]),
        qOf(2, [2]),
      ]);
      await _open(tester, feed);
      // A name rule sorted payment 1; payment 11 is the card's newest now.
      feed.add([
        qOf(2, [2]),
        qOf(1, [11]),
      ]);
      await settleReal(tester);
      expect(shownId(tester), 11);
      expect(_text('Payee1'), findsWidgets);
    });

    shellTest('the shown payment sorted mid-swipe: no write, asked again', (
      tester,
    ) async {
      final feed = _feed([
        qOf(1, [1, 5]),
      ]);
      final engine = await _open(tester, feed);
      final deck = find.byKey(const ValueKey('just-paid-deck'));
      final g = await tester.startGesture(tester.getCenter(deck));
      await g.moveBy(const Offset(200, 0));
      await tester.pump();
      feed.add([
        qOf(1, [5]),
      ]);
      await tester.pump();
      await g.moveBy(const Offset(200, 0));
      await g.up();
      await settleReal(tester);
      expect(find.byType(SnackBar), findsNothing);
      expect(_labelled('0 of 1 sorted'), findsOneWidget);
      expect(shownId(tester), 5);
      expect(find.byKey(const ValueKey('pill-yes')), findsOneWidget);
      expect((await tester.runAsync(engine.rules))!, isEmpty);
    });

    shellTest('the question vanishing mid-swipe answers nothing', (
      tester,
    ) async {
      final feed = _feed([
        qOf(1, [1]),
        qOf(2, [2]),
      ]);
      await _open(tester, feed);
      final deck = find.byKey(const ValueKey('just-paid-deck'));
      final g = await tester.startGesture(tester.getCenter(deck));
      await g.moveBy(const Offset(200, 0));
      await tester.pump();
      feed.add([
        qOf(2, [2]),
      ]);
      await tester.pump();
      await g.moveBy(const Offset(200, 0));
      await g.up();
      await settleReal(tester);
      expect(find.byType(SnackBar), findsNothing);
    });

    shellTest('a stale pick for a vanished card blocks no other card', (
      tester,
    ) async {
      final feed = _feed([
        qOf(1, [1]),
        qOf(2, [2]),
      ]);
      await _open(tester, feed);
      final stale = tester
          .widget<FullQuestionCard>(find.byType(FullQuestionCard))
          .onAnswer;
      feed.add([
        qOf(2, [2]),
      ]);
      await settleReal(tester);
      stale('shopping', false);
      await tester.pump();
      // The top card did nothing wrong: no "pick first" for it.
      expect(_text('Pick a category first'), findsNothing);
      await settleReal(tester);
      expect(_text('1 card left'), findsOneWidget);
      // The card on top still answers with its own guess.
      await _swipe(tester, 700);
      expect(_text('This Payee2 payment is Food.'), findsOneWidget);
    });
  });

  shellTest('Full view shows three equal pills; Split opens the split page', (
    tester,
  ) async {
    await _open(tester, _feed([_q(1), _q(2)]));
    final change = tester.getSize(find.byKey(const ValueKey('pill-change')));
    final yes = tester.getSize(find.byKey(const ValueKey('pill-yes')));
    final split = tester.getSize(find.byKey(const ValueKey('pill-split')));
    expect(change, yes);
    expect(yes, split);
    expect(_text('Split'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('pill-split')));
    await tester.pumpAndSettle();
    final form = tester.widget<SplitForm>(find.byType(SplitForm));
    expect(form.args.txnId, 1);
    expect(form.args.note, 'Payee1');
  });

  for (final dark in [true, false]) {
    shellTest('fits 320 dp at 200% text (dark $dark)', (tester) async {
      final q = question(
        key: 'long',
        counterparty: 'A very long payee name for a small phone',
        count: 999,
        totalPaise: 9999999900,
      );
      await _open(
        tester,
        _feed([q, _q(2)]),
        textScale: 2,
        dark: dark,
        size: smallPhone,
      );
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('pill-split')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('pill-change')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  group('an Undo snack in Full view leaves the pills uncovered', () {
    for (final c in <(String, Size, double)>[
      ('390x844', const Size(390, 844), 1.0),
      ('360x780', const Size(360, 780), 1.0),
      ('360x780 at large text', const Size(360, 780), 2.0),
    ]) {
      shellTest(c.$1, (tester) async {
        await _open(tester, _feed([_q(1), _q(2)]), size: c.$2, textScale: c.$3);
        final pills = find.byType(AnswerPills);
        final before = tester.getRect(pills);
        showFincySnack(
          ScaffoldMessenger.of(tester.element(find.byType(JustPaidPage))),
          'Marked Payee1 as Food. This is the longer Undo line',
          actionLabel: 'Undo',
        );
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 1));
        final snack = tester.getRect(
          find.descendant(
            of: find.byType(SnackBar),
            matching: find.byType(FincyCard),
          ),
        );
        final after = tester.getRect(pills);
        // The deck (it clips the card) ends above the snack. At large text
        // the pills scroll with the card, so the deck is the bound.
        final deck = tester.getRect(
          find.byKey(const ValueKey('just-paid-deck')),
        );
        expect(deck.bottom, lessThanOrEqualTo(snack.top));
        if (c.$3 == 1.0) {
          expect(after.bottom, lessThanOrEqualTo(snack.top));
          expect(after.bottom, lessThanOrEqualTo(before.bottom));
        }
        // It sits the token gap above the home indicator (34 dp).
        expect(snack.bottom, c.$2.height - 34 - ShellTokens.snackGap);
        // The pills come back when the snack goes.
        await tester.pump(ShellTokens.snackActionDuration);
        await tester.pumpAndSettle();
        expect(tester.getRect(pills), before);
      });
    }
  });

  group('a period (the month warning)', () {
    QuestionPeriod nov2026() => (
      fromUtc: istDayStartUtc(2026, 11, 1),
      toUtc: istDayStartUtc(2026, 12, 1),
    );

    /// `/just-paid` with the Home window showing [home] and Nov 2026 showing
    /// [inPeriod].
    Future<void> openPeriod(
      WidgetTester tester, {
      required List<CategoryQuestion> home,
      required List<CategoryQuestion> inPeriod,
      required String location,
    }) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: location,
        overrides: [
          categoryQuestionsProvider.overrideWith((ref) => Stream.value(home)),
          periodQuestionsProvider(
            nov2026(),
          ).overrideWith((ref) => Stream.value(inPeriod)),
        ],
      );
      await settleReal(tester);
    }

    shellTest("only that period's cards show, with its title", (tester) async {
      await openPeriod(
        tester,
        home: [_q(1)],
        inPeriod: [_q(7, count: 3), _q(8, count: 2)],
        location: Routes.justPaidIn(nov2026()),
      );
      expect(_text('Categorise Nov 2026'), findsOneWidget);
      // 2 cards; the uncategorised line counts their 3 + 2 payments.
      expect(_text('2 cards left'), findsOneWidget);
      expect(
        ProviderScope.containerOf(
          tester.element(find.byType(Scaffold).first),
        ).read(uncategorisedCountProvider(nov2026())).value,
        5,
      );
      expect(find.byKey(const ValueKey('card-payee7')), findsOneWidget);
      expect(find.byKey(const ValueKey('card-payee1')), findsNothing);
    });

    shellTest('a bad date opens the Home window, with no period title', (
      tester,
    ) async {
      await openPeriod(
        tester,
        home: [_q(1)],
        inPeriod: [_q(7)],
        location: '/just-paid?from=nope&to=2026-12-01',
      );
      expect(
        find.byKey(const ValueKey('just-paid-period-title')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('card-payee1')), findsOneWidget);
    });

    shellTest('an answer reads the live question from the period', (
      tester,
    ) async {
      await openPeriod(
        tester,
        home: const [],
        inPeriod: [_q(7)],
        location: Routes.justPaidIn(nov2026()),
      );
      await _swipe(tester, 700);
      expect(
        _text('Payee7 is Food. Every Payee7 payment from now on.'),
        findsOneWidget,
      );
    });

    shellTest('a failed read retries the period list', (tester) async {
      final engine = await openEngine(tester);
      var reads = 0;
      await pumpApp(
        tester,
        engine,
        initialLocation: Routes.justPaidIn(nov2026()),
        overrides: [
          periodQuestionsProvider(nov2026()).overrideWith((ref) {
            reads++;
            return reads == 1
                ? Stream<List<CategoryQuestion>>.error(StateError('x'))
                : Stream.value([_q(7)]);
          }),
        ],
      );
      await settleReal(tester);
      await tester.tap(find.byType(FincyButton));
      await settleReal(tester);
      expect(find.byKey(const ValueKey('card-payee7')), findsOneWidget);
    });
  });
}
