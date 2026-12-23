import 'dart:async';

import 'package:fincy/app/clock.dart';
import 'package:fincy/app/mask_amounts.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/app/theme/fincy_motion.dart';
import 'package:fincy/app/theme/fincy_theme.dart';
import 'package:fincy/features/sorting/just_paid_section.dart';
import 'package:fincy/features/sorting/question_card.dart';
import 'package:fincy/features/transaction/txn_tile.dart';
import 'package:fincy/features/sorting/sorting_providers.dart';
import 'package:fincy/features/splits/split_form.dart';
import 'package:fincy/l10n/gen/app_localizations.dart';
import 'package:fincy/widgets/deck_height.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/entries.dart';
import '../../support/questions.dart';
import '../../support/shell_harness.dart';
import '../../support/pick_just.dart';

Future<void> _settle(WidgetTester t) async {
  await t.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await t.pumpAndSettle();
}

Future<void> _mount(
  WidgetTester t,
  FincyEngine? engine, {
  bool firstRead = false,
  List<Override> overrides = const [],
  bool disableAnimations = false,
  Size size = const Size(390, 1600),
  double textScale = 1,
  bool masked = false,
  void Function(Object? extra)? onSplitNew,
}) async {
  t.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => Scaffold(
          body: AmountMask(
            masked: masked,
            child: const SingleChildScrollView(child: JustPaidSection()),
          ),
        ),
      ),
      GoRoute(
        path: Routes.justPaid,
        builder: (_, state) =>
            Scaffold(body: Text('full view page ${state.uri}')),
      ),
      GoRoute(
        path: Routes.splitNew,
        builder: (_, state) {
          onSplitNew?.call(state.extra);
          return const Scaffold(body: Text('split page'));
        },
      ),
    ],
  );
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        engineProvider.overrideWith(
          (ref) => engine ?? (throw StateError('no engine')),
        ),
        // The fixtures are dated early Dec 2026: pin the Just paid window.
        clockSourceProvider.overrideWithValue(
          () => DateTime.utc(2026, 12, 10, 6),
        ),
        settledProvider.overrideWithValue(const AsyncData(true)),
        firstReadProvider.overrideWithValue(firstRead),
        ...overrides,
      ],
      child: MaterialApp.router(
        routerConfig: router,
        theme: FincyTheme.dark(),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, app) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: disableAnimations,
            textScaler: TextScaler.linear(textScale),
          ),
          child: app!,
        ),
      ),
    ),
  );
  await _settle(t);
}

Finder get _top => find.byType(QuestionCard).last;

Finder _inTop(Finder f) => find.descendant(of: _top, matching: f);

Future<void> _swipe(WidgetTester t, double dx) async {
  await t.drag(_top, Offset(dx, 0));
  await _settle(t);
}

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
  shellTest('hidden with no questions', (t) async {
    final engine = await openEngine(t);
    await _mount(t, engine);
    expect(find.text('Just paid'), findsNothing);
  });

  shellTest('hidden during the first read', (t) async {
    final engine = await openEngine(t, messages: unbrandedMessages);
    await _mount(t, engine, firstRead: true);
    expect(find.text('Just paid'), findsNothing);
  });

  shellTest('header, count, hint and Full view', (t) async {
    final engine = await openEngine(t, messages: unbrandedMessages);
    await _mount(t, engine);
    expect(find.text('Just paid'), findsOneWidget);
    expect(find.text('4 cards left'), findsOneWidget);
    expect(find.text('Swipe right for yes, left for later'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('just-paid-full-view')));
    await t.pumpAndSettle();
    expect(find.text('full view page /just-paid'), findsOneWidget);
  });

  shellTest('Split this pushes the split page with the payment', (t) async {
    final engine = await openEngine(t, messages: unbrandedMessages);
    await _mount(t, engine);
    final shown = t.widget<QuestionCard>(_top).question.shown;
    expect(
      find.descendant(of: _top, matching: find.bySemanticsLabel('Split this')),
      findsOneWidget,
    );
    await t.tap(_inTop(find.byKey(const ValueKey('pill-split'))));
    await t.pumpAndSettle();
    final args = t.widget<SplitForm>(find.byType(SplitForm)).args;
    expect(args.paise, shown.amount.value);
    expect(args.txnId, shown.id);
    expect(args.note, isNotEmpty);
  });

  shellTest('right swipe answers with the guess and the scope', (t) async {
    final engine = await openEngine(t, messages: unbrandedMessages);
    await _mount(t, engine);
    final first = t.widget<QuestionCard>(_top).question;
    final done = _swipe(t, 300);
    await done;
    final rules = (await t.runAsync(engine.rules))!;
    expect(rules.single.pattern, first.rulePattern);
    expect(rules.single.category, first.guess);
    expect(find.text('3 cards left'), findsOneWidget);
  });

  shellTest('the switch off answers just this payment', (t) async {
    final engine = await openEngine(t, messages: unbrandedMessages);
    await _mount(t, engine);
    await t.tap(_inTop(find.text('Change')));
    await _settle(t);
    await t.tap(_inTop(find.byKey(const ValueKey('back-scope'))));
    await t.pumpAndSettle();
    await t.tap(_inTop(find.text('Shopping')));
    await _settle(t);
    expect(find.text('3 cards left'), findsOneWidget);
    expect((await t.runAsync(engine.rules))!, isEmpty);
  });

  /// The top card's horizontal offset (its Transform.translate in the deck).
  double topDx(WidgetTester t) {
    final tr = t.widget<Transform>(
      find.ancestor(of: _top, matching: find.byType(Transform)).at(2),
    );
    return tr.transform.getTranslation().x;
  }

  /// The card stays in view for 4 frames (a button answer must be seen), the
  /// preview ramps up with it, then the card leaves to the right.
  Future<void> expectFliesRight(WidgetTester t) async {
    final width = t.getSize(_top).width;
    Finder preview() => find.byKey(const ValueKey('swipeDeckPreviewRight'));
    expect(t.widget<Opacity>(preview()).opacity, lessThan(1));
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 16));
      expect(topDx(t), lessThan(width / 2));
    }
    expect(t.widget<Opacity>(preview()).opacity, greaterThan(0));
    var left = false;
    for (var i = 0; i < 60 && !left; i++) {
      await t.pump(const Duration(milliseconds: 16));
      left = topDx(t) > width / 2;
    }
    expect(left, isTrue);
    await _settle(t);
  }

  shellTest('Yes flies the card off right like a swipe', (t) async {
    final engine = await openEngine(t, messages: unbrandedMessages);
    await _mount(t, engine);
    await t.tap(_inTop(find.text('Yes')));
    await expectFliesRight(t);
    expect((await t.runAsync(engine.rules))!, hasLength(1));
  });

  shellTest('a chip on the flipped back flies the card off right', (t) async {
    final engine = await openEngine(t, messages: unbrandedMessages);
    await _mount(t, engine);
    await t.tap(_inTop(find.text('Change')));
    await _settle(t);
    await t.tap(_inTop(find.byKey(const ValueKey('back-chip-shopping'))));
    await expectFliesRight(t);
    expect((await t.runAsync(engine.rules))!, hasLength(1));
  });

  for (final reduced in [false, true]) {
    final mode = reduced ? 'reduced motion' : 'normal motion';

    shellTest('$mode: a second chip tapped mid-flight is ignored', (t) async {
      final engine = await openEngine(t, messages: unbrandedMessages);
      await _mount(t, engine, disableAnimations: reduced);
      expect(t.widget<QuestionCard>(_top).question.guess, isNot('shopping'));
      await t.tap(_inTop(find.text('Change')));
      await _settle(t);
      await t.tap(_inTop(find.byKey(const ValueKey('back-chip-shopping'))));
      await t.pump(const Duration(milliseconds: 16));
      await t.tap(
        _inTop(find.byKey(const ValueKey('back-chip-groceries'))),
        warnIfMissed: false,
      );
      await _settle(t);
      final rules = (await t.runAsync(engine.rules))!;
      expect(rules.single.category, 'shopping');
      expect(find.text('3 cards left'), findsOneWidget);
    });

    shellTest('$mode: Yes tapped twice answers once', (t) async {
      final engine = await openEngine(t, messages: unbrandedMessages);
      await _mount(t, engine, disableAnimations: reduced);
      final first = t.widget<QuestionCard>(_top).question;
      await t.tap(_inTop(find.text('Yes')));
      await t.pump(const Duration(milliseconds: 16));
      await t.tap(_inTop(find.text('Yes')), warnIfMissed: false);
      await _settle(t);
      final rules = (await t.runAsync(engine.rules))!;
      expect(rules.single.category, first.guess);
      expect(find.text('3 cards left'), findsOneWidget);
    });
  }

  shellTest('the preview names the chip being answered, not the guess', (
    t,
  ) async {
    final engine = await openEngine(t, messages: unbrandedMessages);
    await _mount(t, engine);
    await t.tap(_inTop(find.text('Change')));
    await _settle(t);
    await t.tap(_inTop(find.byKey(const ValueKey('back-chip-shopping'))));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    final preview = find.byKey(const ValueKey('swipeDeckPreviewRight'));
    expect(
      find.descendant(of: preview, matching: find.text('Shopping')),
      findsOneWidget,
    );
    await _settle(t);
  });

  shellTest('a row in the More drawer flies the card off right', (t) async {
    final engine = await openEngine(t, messages: unbrandedMessages);
    await _mount(t, engine);
    await t.tap(_inTop(find.text('Change')));
    await _settle(t);
    await t.tap(_inTop(find.byKey(const ValueKey('back-more'))));
    await _settle(t);
    await pickJust(t, 'shopping');
    // The card waits for the sheet to finish closing, then flies.
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(topDx(t), 0);
    await t.pump(FincyDurations.sheetClose);
    await expectFliesRight(t);
    expect((await t.runAsync(engine.rules))!, hasLength(1));
  });

  shellTest('reduced motion: Yes fades the card in place, once answered', (
    t,
  ) async {
    final engine = await openEngine(t, messages: unbrandedMessages);
    await _mount(t, engine, disableAnimations: true);
    await t.tap(_inTop(find.text('Yes')));
    await t.pump(const Duration(milliseconds: 20));
    await t.pump(const Duration(milliseconds: 100));
    expect(topDx(t), 0);
    expect(find.text('4 cards left'), findsOneWidget);
    final preview = t.widget<Opacity>(
      find.byKey(const ValueKey('swipeDeckPreviewRight')),
    );
    expect(preview.opacity, 1);
    await _settle(t);
    expect(find.text('3 cards left'), findsOneWidget);
    expect((await t.runAsync(engine.rules))!, hasLength(1));
  });

  shellTest('left swipe snoozes: the card goes to the back', (t) async {
    final engine = await openEngine(t, messages: unbrandedMessages);
    await _mount(t, engine);
    final first = t.widget<QuestionCard>(_top).question.key;
    await _swipe(t, -300);
    expect(t.widget<QuestionCard>(_top).question.key, isNot(first));
    expect(find.text('4 cards left'), findsOneWidget);
  });

  shellTest('swipe is disabled while flipped', (t) async {
    final engine = await openEngine(t, messages: unbrandedMessages);
    await _mount(t, engine);
    await t.tap(_inTop(find.text('Change')));
    await _settle(t);
    await _swipe(t, 300);
    expect(find.text('4 cards left'), findsOneWidget);
    expect((await t.runAsync(engine.rules))!, isEmpty);
  });

  shellTest('right swipe without a guess says Pick a category first', (
    t,
  ) async {
    final engine = await openEngine(t);
    final ctrl = StreamController<List<CategoryQuestion>>();
    addTearDown(ctrl.close);
    await _mount(
      t,
      engine,
      overrides: [categoryQuestionsProvider.overrideWith((ref) => ctrl.stream)],
    );
    ctrl.add([question(guess: null)]);
    await t.pumpAndSettle();
    expect(find.text('Swipe right for yes, left for later'), findsNothing);
    await t.drag(_top, const Offset(300, 0));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('Pick a category first'), findsOneWidget);
    await t.pumpAndSettle(const Duration(seconds: 3));
    expect(find.text('1 card left'), findsOneWidget);
  });

  shellTest('the screen-reader right action flips a card with no guess', (
    t,
  ) async {
    final handle = t.ensureSemantics();
    final engine = await openEngine(t);
    final ctrl = StreamController<List<CategoryQuestion>>();
    addTearDown(ctrl.close);
    await _mount(
      t,
      engine,
      overrides: [categoryQuestionsProvider.overrideWith((ref) => ctrl.stream)],
    );
    ctrl.add([question(guess: null)]);
    await t.pumpAndSettle();
    expect(t.widget<QuestionCard>(_top).flipped, isFalse);
    int? id;
    final actions = find.semantics.byPredicate((n) {
      for (final i
          in n.getSemanticsData().customSemanticsActionIds ?? <int>[]) {
        if (CustomSemanticsAction.getAction(i)!.label == 'Pick a category') {
          id = i;
          return true;
        }
      }
      return false;
    });
    expect(actions, findsOneWidget);
    t.semantics.performAction(actions, SemanticsAction.customAction, args: id);
    await t.pumpAndSettle();
    expect(t.widget<QuestionCard>(_top).flipped, isTrue);
    handle.dispose();
  });

  shellTest('on a flipped card the screen-reader Later sends it back', (
    t,
  ) async {
    final handle = t.ensureSemantics();
    final engine = await openEngine(t);
    final ctrl = StreamController<List<CategoryQuestion>>();
    addTearDown(ctrl.close);
    await _mount(
      t,
      engine,
      overrides: [categoryQuestionsProvider.overrideWith((ref) => ctrl.stream)],
    );
    ctrl.add([
      question(key: 'a', rulePattern: 'a', id: 1),
      question(key: 'b', rulePattern: 'b', id: 2),
    ]);
    await t.pumpAndSettle();
    await t.tap(_inTop(find.byKey(const ValueKey('pill-change'))));
    await t.pumpAndSettle();
    _readerAct(t, 'Later');
    await _settle(t);
    expect(t.widget<QuestionCard>(_top).question.key, 'b');
    handle.dispose();
  });

  shellTest('on a flipped card with no guess the reader yes says pick first', (
    t,
  ) async {
    final handle = t.ensureSemantics();
    final engine = await openEngine(t);
    final ctrl = StreamController<List<CategoryQuestion>>();
    addTearDown(ctrl.close);
    await _mount(
      t,
      engine,
      overrides: [categoryQuestionsProvider.overrideWith((ref) => ctrl.stream)],
    );
    ctrl.add([question(guess: null)]);
    await t.pumpAndSettle();
    await t.tap(_inTop(find.byKey(const ValueKey('pill-change'))));
    await t.pumpAndSettle();
    _readerAct(t, 'Pick a category');
    await t.pump();
    expect(find.text('Pick a category first'), findsOneWidget);
    await t.pumpAndSettle();
    expect(t.widget<QuestionCard>(_top).flipped, isTrue);
    handle.dispose();
  });

  shellTest('list changes under the deck: nothing is answered twice', (
    t,
  ) async {
    final engine = await openEngine(t);
    final ctrl = StreamController<List<CategoryQuestion>>();
    addTearDown(ctrl.close);
    await _mount(
      t,
      engine,
      overrides: [categoryQuestionsProvider.overrideWith((ref) => ctrl.stream)],
    );
    final a = question(key: 'a', rulePattern: 'a', id: 1);
    final b = question(key: 'b', rulePattern: 'b', id: 2);
    ctrl.add([a, b]);
    await t.pumpAndSettle();
    // Mid-swipe the top question vanishes (answered elsewhere), then all.
    final g = await t.startGesture(t.getCenter(_top));
    await g.moveBy(const Offset(200, 0));
    await t.pump();
    ctrl.add([b]);
    await t.pump();
    await g.moveBy(const Offset(200, 0));
    await g.up();
    await _settle(t);
    ctrl.add(const []);
    await t.pumpAndSettle();
    expect(find.text('Just paid'), findsNothing);
    expect(t.takeException(), isNull);
    final rules = (await t.runAsync(engine.rules))!;
    expect(rules.length, lessThanOrEqualTo(1));
    expect(rules.where((r) => r.pattern == 'a'), isEmpty);
  });

  shellTest('Later on the only question brings it straight back', (t) async {
    final engine = await openEngine(t);
    final ctrl = StreamController<List<CategoryQuestion>>();
    addTearDown(ctrl.close);
    await _mount(
      t,
      engine,
      overrides: [categoryQuestionsProvider.overrideWith((ref) => ctrl.stream)],
    );
    ctrl.add([question()]);
    await t.pumpAndSettle();
    final done = _swipe(t, -300);
    await done;
    expect(find.byType(QuestionCard), findsOneWidget);
    expect(find.text('1 card left'), findsOneWidget);
  });

  shellTest('the deck hugs the front and grows for the back', (t) async {
    final engine = await openEngine(t, messages: unbrandedMessages);
    await _mount(t, engine, size: const Size(600, 1600));
    final deck = find
        .descendant(
          of: find.byType(DeckHeight),
          matching: find.byType(SizedBox),
        )
        .first;
    final front = t.getSize(deck).height;
    await t.tap(_inTop(find.text('Change')));
    await _settle(t);
    final back = t.getSize(deck).height;
    expect(front, lessThan(back - 40));
    await t.tap(_inTop(find.byKey(const ValueKey('back-button'))));
    await _settle(t);
    expect(t.getSize(deck).height, front);
  });

  group('a Yes moves the deck once, with the flight', () {
    // A long guess reason makes the front of this card much taller.
    final tall = question(
      key: 'b',
      rulePattern: 'b',
      id: 2,
      word: List.filled(30, 'wordy').join(' '),
    );
    final short = question(key: 'a', rulePattern: 'a', id: 1);
    final deck = find
        .descendant(
          of: find.byType(DeckHeight),
          matching: find.byType(SizedBox),
        )
        .first;

    Future<StreamController<List<CategoryQuestion>>> mountTwo(
      WidgetTester t,
      FincyEngine? engine,
    ) async {
      final ctrl = StreamController<List<CategoryQuestion>>();
      addTearDown(ctrl.close);
      await _mount(
        t,
        engine,
        overrides: [
          categoryQuestionsProvider.overrideWith((ref) => ctrl.stream),
        ],
      );
      ctrl.add([short, tall]);
      await t.pumpAndSettle();
      return ctrl;
    }

    shellTest('mid flight the deck is already moving to the next card', (
      t,
    ) async {
      final engine = await openEngine(t);
      await mountTwo(t, engine);
      final before = t.getSize(deck).height;
      await t.tap(_inTop(find.text('Yes')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 240)); // mid flight
      expect(t.getSize(deck).height, greaterThan(before + 20));
      await _settle(t);
    });

    shellTest('after the flight no frame draws the next card off place', (
      t,
    ) async {
      final engine = await openEngine(t);
      final ctrl = await mountTwo(t, engine);
      await t.tap(_inTop(find.text('Yes')));
      for (var i = 0; i < 40; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
      // The save is still running when the list drops the answered card.
      ctrl.add([tall]);
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 16));
        expect(t.widget<QuestionCard>(_top).question.key, 'b');
        expect(topDx(t), 0);
      }
      await t.pumpAndSettle();
    });

    shellTest('an unanswered card returns without the deck wobbling', (
      t,
    ) async {
      final ctrl = await mountTwo(t, null);
      double? target() => t
          .widget<DeckHeight>(
            find.ancestor(of: deck, matching: find.byType(DeckHeight)),
          )
          .height;
      final targets = [target()];
      final g = await t.startGesture(t.getCenter(_top));
      await g.moveBy(const Offset(40, 0));
      await g.moveBy(const Offset(210, 0));
      await t.pump();
      await g.up();
      await t.pump(const Duration(milliseconds: 100));
      // Fincy's guess changes while the card flies: nothing is answered.
      ctrl.add([
        question(key: 'a', rulePattern: 'a', id: 1, guess: 'travel'),
        tall,
      ]);
      for (var i = 0; i < 80; i++) {
        await t.pump(const Duration(milliseconds: 16));
        if (target() != targets.last) targets.add(target());
      }
      await t.pumpAndSettle();
      // Short, tall while it flies, short again: no second swing to the tall.
      expect(targets.length, 3);
      expect(targets.last, targets.first);
      expect(t.widget<QuestionCard>(_top).question.key, 'a');
    });

    shellTest('a failed save brings the card and the height back', (t) async {
      await mountTwo(t, null);
      final before = t.getSize(deck).height;
      await t.tap(_inTop(find.text('Yes')));
      await _settle(t);
      expect(t.takeException(), isNotNull);
      expect(t.widget<QuestionCard>(_top).question.key, 'a');
      expect(t.getSize(deck).height, before);
      // Usable again: a second Yes starts a flight (and fails the same way).
      await t.tap(_inTop(find.text('Yes')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(topDx(t), greaterThan(0));
      await _settle(t);
      expect(t.takeException(), isNotNull);
    });
  });

  shellTest('reduced motion resizes at once', (t) async {
    final engine = await openEngine(t, messages: unbrandedMessages);
    await _mount(
      t,
      engine,
      disableAnimations: true,
      size: const Size(600, 1600),
    );
    final deck = find
        .descendant(
          of: find.byType(DeckHeight),
          matching: find.byType(SizedBox),
        )
        .first;
    final front = t.getSize(deck).height;
    await t.tap(_inTop(find.text('Change')));
    await t.pump();
    await t.pump();
    expect(t.getSize(deck).height, greaterThan(front));
  });

  shellTest('a failed Later does not remount the card later', (t) async {
    final ctrl = StreamController<List<CategoryQuestion>>();
    addTearDown(ctrl.close);
    await _mount(
      t,
      null,
      overrides: [categoryQuestionsProvider.overrideWith((ref) => ctrl.stream)],
    );
    final a = question(key: 'a', rulePattern: 'a', id: 1);
    final b = question(key: 'b', rulePattern: 'b', id: 2);
    ctrl.add([a, b]);
    await t.pumpAndSettle();
    await _swipe(t, -300);
    expect(t.takeException(), isNotNull);
    // The order changes later (a new question arrives): a is still on top.
    ctrl.add([a, b, question(key: 'c', rulePattern: 'c', id: 3)]);
    await t.pumpAndSettle();
    expect(t.widget<QuestionCard>(_top).question.key, 'a');
  });

  shellTest('a guess that vanishes while the card flies answers nothing', (
    t,
  ) async {
    final engine = await openEngine(t);
    final ctrl = StreamController<List<CategoryQuestion>>();
    addTearDown(ctrl.close);
    await _mount(
      t,
      engine,
      overrides: [categoryQuestionsProvider.overrideWith((ref) => ctrl.stream)],
    );
    ctrl.add([question(), question(key: 'b', rulePattern: 'b', id: 2)]);
    await t.pumpAndSettle();
    final g = await t.startGesture(t.getCenter(_top));
    await g.moveBy(const Offset(40, 0));
    await g.moveBy(const Offset(210, 0));
    await t.pump();
    await g.up();
    await t.pump(const Duration(milliseconds: 100));
    ctrl.add([
      question(guess: null),
      question(key: 'b', rulePattern: 'b', id: 2),
    ]);
    await _settle(t);
    expect((await t.runAsync(engine.rules))!, isEmpty);
  });

  group('an answer applies only to the question the user saw', () {
    Future<Map<int, LedgerEntry>> ledger(
      WidgetTester t,
      FincyEngine e,
    ) async => {
      for (final x in (await t.runAsync(() => e.watchLedger().first))!) x.id: x,
    };

    // A card for a real payment [id] with no payee: "just this payment".
    CategoryQuestion seen(int id, {List<int>? ids, int? shownId}) =>
        CategoryQuestion(
          key: 'txn:$id',
          rulePattern: null,
          txnIds: ids ?? [id],
          shown: entry(id: shownId ?? id),
          count: (ids ?? [id]).length,
          totalPaise: 48600,
          guess: 'food',
          guessReason: GuessReason.shopWord,
          guessWord: 'cafe',
          likely: const ['food', 'groceries', 'shopping', 'transport'],
          snoozed: false,
        );

    Future<(FincyEngine, StreamController<List<CategoryQuestion>>, List<int>)>
    open(WidgetTester t) async {
      final engine = await openEngine(t, messages: unbrandedMessages);
      final ids = [
        for (final q in (await t.runAsync(
          () => engine.watchCategoryQuestions().first,
        ))!)
          q.shown.id,
      ];
      final ctrl = StreamController<List<CategoryQuestion>>();
      addTearDown(ctrl.close);
      await _mount(
        t,
        engine,
        overrides: [
          categoryQuestionsProvider.overrideWith((ref) => ctrl.stream),
        ],
      );
      return (engine, ctrl, ids);
    }

    shellTest('a newer payment mid-swipe: only the one seen is sorted', (
      t,
    ) async {
      final (engine, ctrl, ids) = await open(t);
      final seenId = ids[0];
      final newer = ids[1];
      ctrl.add([seen(seenId), seen(ids[2])]);
      await t.pumpAndSettle();
      final g = await t.startGesture(t.getCenter(_top));
      await g.moveBy(const Offset(40, 0));
      await g.moveBy(const Offset(210, 0));
      await t.pump();
      // The newer payment becomes the card's shown one while the finger is
      // down; the seen one is still waiting under it.
      ctrl.add([
        seen(seenId, ids: [newer, seenId], shownId: newer),
        seen(ids[2]),
      ]);
      await t.pump();
      await g.up();
      await _settle(t);
      final all = await ledger(t, engine);
      expect(all[seenId]!.category, 'food');
      expect(all[newer]!.categorySource, CategorySource.none);
    });

    shellTest('the seen payment got sorted meanwhile: nothing is written', (
      t,
    ) async {
      final (engine, ctrl, ids) = await open(t);
      ctrl.add([
        seen(ids[0], ids: [ids[0]]),
      ]);
      await t.pumpAndSettle();
      final g = await t.startGesture(t.getCenter(_top));
      await g.moveBy(const Offset(40, 0));
      await g.moveBy(const Offset(210, 0));
      await t.pump();
      // A name rule sorted the seen payment; an older one of the same key
      // is the question's shown payment now.
      ctrl.add([
        seen(ids[0], ids: [ids[1]], shownId: ids[1]),
      ]);
      await t.pump();
      await g.up();
      await _settle(t);
      final all = await ledger(t, engine);
      expect(all[ids[0]]!.categorySource, CategorySource.none);
      expect(all[ids[1]]!.categorySource, CategorySource.none);
      // The card is back, showing the live payment, to be asked again.
      expect(t.widget<QuestionCard>(_top).question.shown.id, ids[1]);
      expect(find.text('1 card left'), findsOneWidget);
    });

    shellTest('on a flipped card the screen-reader yes takes the guess', (
      t,
    ) async {
      final handle = t.ensureSemantics();
      final (engine, ctrl, ids) = await open(t);
      ctrl.add([seen(ids[0]), seen(ids[1])]);
      await t.pumpAndSettle();
      await t.tap(_inTop(find.byKey(const ValueKey('pill-change'))));
      await t.pumpAndSettle();
      _readerAct(t, 'Food');
      await _settle(t);
      final all = await ledger(t, engine);
      expect(all[ids[0]]!.category, 'food');
      handle.dispose();
    });

    shellTest('a stale pick after a reorder commits no other card', (t) async {
      final (engine, ctrl, ids) = await open(t);
      final a = seen(ids[0]);
      final b = seen(ids[1]);
      ctrl.add([a, b]);
      await t.pumpAndSettle();
      final pick = t.widget<QuestionCard>(_top).onAnswer;
      // The list reorders while the picker is open: b is on top.
      ctrl.add([b, a]);
      await t.pumpAndSettle();
      pick('shopping', false);
      await t.pump();
      // The top card did nothing wrong: no "pick first" for it.
      expect(find.text('Pick a category first'), findsNothing);
      await _settle(t);
      final all = await ledger(t, engine);
      expect(all[ids[0]]!.categorySource, CategorySource.none);
      expect(all[ids[1]]!.categorySource, CategorySource.none);
      expect(find.text('2 cards left'), findsOneWidget);
    });

    shellTest('a pick commits its own card even if the list reorders', (
      t,
    ) async {
      final (engine, ctrl, ids) = await open(t);
      final a = seen(ids[0]);
      final b = seen(ids[1]);
      ctrl.add([a, b]);
      await t.pumpAndSettle();
      final pick = t.widget<QuestionCard>(_top).onAnswer;
      pick('shopping', false);
      await t.pump(const Duration(milliseconds: 50));
      ctrl.add([b, a]);
      await _settle(t);
      final all = await ledger(t, engine);
      expect(all[ids[0]]!.category, 'shopping');
      expect(all[ids[1]]!.categorySource, CategorySource.none);
    });
  });

  for (final masked in [true, false]) {
    shellTest('card back amount, hidden amounts $masked', (t) async {
      final engine = await openEngine(t, messages: unbrandedMessages);
      await _mount(t, engine, masked: masked);
      await t.tap(_inTop(find.text('Change')));
      await _settle(t);
      final mask = _inTop(
        find.textContaining(maskedAmount, findRichText: true),
      );
      final rupees = _inTop(find.textContaining('₹', findRichText: true));
      expect(mask, masked ? findsOneWidget : findsNothing);
      expect(rupees, findsOneWidget);
    });
  }

  shellTest('a tap on the card front opens Full view for that question', (
    t,
  ) async {
    final engine = await openEngine(t, messages: unbrandedMessages);
    await _mount(t, engine);
    final key = t.widget<QuestionCard>(_top).question.key;
    await t.tap(_inTop(find.byType(TxnTile)));
    await t.pumpAndSettle();
    expect(
      find.text('full view page ${Routes.justPaidOf(key)}'),
      findsOneWidget,
    );
  });

  shellTest('a pill tap does not open Full view', (t) async {
    final engine = await openEngine(t, messages: unbrandedMessages);
    await _mount(t, engine);
    await t.tap(_inTop(find.text('Change')));
    await _settle(t);
    expect(find.textContaining('full view page'), findsNothing);
    expect(t.widget<QuestionCard>(_top).flipped, isTrue);
  });

  shellTest('a tap on the flipped back does not open Full view', (t) async {
    final engine = await openEngine(t, messages: unbrandedMessages);
    await _mount(t, engine);
    await t.tap(_inTop(find.text('Change')));
    await _settle(t);
    await t.tapAt(t.getCenter(_top) + const Offset(0, -150));
    await t.pumpAndSettle();
    expect(find.textContaining('full view page'), findsNothing);
  });

  shellTest('a drag on the card front swipes and does not open Full view', (
    t,
  ) async {
    final engine = await openEngine(t, messages: unbrandedMessages);
    await _mount(t, engine);
    await _swipe(t, -300);
    expect(find.textContaining('full view page'), findsNothing);
    expect(find.text('4 cards left'), findsOneWidget);
  });

  shellTest('the card front tells a screen reader it opens Full view', (
    t,
  ) async {
    final handle = t.ensureSemantics();
    final engine = await openEngine(t, messages: unbrandedMessages);
    await _mount(t, engine);
    expect(
      find.semantics.byPredicate(
        (n) => (n.getSemanticsData().customSemanticsActionIds ?? <int>[]).any(
          (i) =>
              CustomSemanticsAction.getAction(i)!.hint == 'Opens in Full view',
        ),
      ),
      findsOneWidget,
    );
    handle.dispose();
  });

  shellTest('fits 320 dp at 200% text, both faces', (t) async {
    final engine = await openEngine(t, messages: unbrandedMessages);
    await _mount(t, engine, size: const Size(320, 1600), textScale: 2);
    expect(t.takeException(), isNull);
    await t.tap(_inTop(find.text('Change')));
    await _settle(t);
    expect(t.takeException(), isNull);
  });
}
