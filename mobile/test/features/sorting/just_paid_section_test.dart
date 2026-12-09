import 'dart:async';

import 'package:fincy/app/providers.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/app/theme/fincy_theme.dart';
import 'package:fincy/features/sorting/just_paid_section.dart';
import 'package:fincy/features/sorting/question_card.dart';
import 'package:fincy/features/sorting/sorting_providers.dart';
import 'package:fincy/l10n/gen/app_localizations.dart';
import 'package:fincy/widgets/swipe_deck.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/questions.dart';
import '../../support/shell_harness.dart';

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
}) async {
  t.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const Scaffold(
          body: SingleChildScrollView(child: JustPaidSection()),
        ),
      ),
      GoRoute(
        path: Routes.justPaid,
        builder: (_, _) => const Scaffold(body: Text('full view page')),
      ),
    ],
  );
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        engineProvider.overrideWith(
          (ref) => engine ?? (throw StateError('no engine')),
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
    expect(find.text('4 left'), findsOneWidget);
    expect(find.text('Swipe right for yes, left for later'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('just-paid-full-view')));
    await t.pumpAndSettle();
    expect(find.text('full view page'), findsOneWidget);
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
    expect(find.text('3 left'), findsOneWidget);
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
    expect(find.text('3 left'), findsOneWidget);
    expect((await t.runAsync(engine.rules))!, isEmpty);
  });

  shellTest('left swipe snoozes: the card goes to the back', (t) async {
    final engine = await openEngine(t, messages: unbrandedMessages);
    await _mount(t, engine);
    final first = t.widget<QuestionCard>(_top).question.key;
    await _swipe(t, -300);
    expect(t.widget<QuestionCard>(_top).question.key, isNot(first));
    expect(find.text('4 left'), findsOneWidget);
  });

  shellTest('swipe is disabled while flipped', (t) async {
    final engine = await openEngine(t, messages: unbrandedMessages);
    await _mount(t, engine);
    await t.tap(_inTop(find.text('Change')));
    await _settle(t);
    await _swipe(t, 300);
    expect(find.text('4 left'), findsOneWidget);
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
    expect(find.text('1 left'), findsOneWidget);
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
    expect(find.text('1 left'), findsOneWidget);
  });

  shellTest('the deck hugs the front and grows for the back', (t) async {
    final engine = await openEngine(t, messages: unbrandedMessages);
    await _mount(t, engine);
    final deck = find.byType(SwipeDeck<CategoryQuestion>);
    final front = t.getSize(deck).height;
    await t.tap(_inTop(find.text('Change')));
    await _settle(t);
    final back = t.getSize(deck).height;
    expect(front, lessThan(back - 40));
    await t.tap(_inTop(find.byKey(const ValueKey('back-button'))));
    await _settle(t);
    expect(t.getSize(deck).height, front);
  });

  shellTest('reduced motion resizes at once', (t) async {
    final engine = await openEngine(t, messages: unbrandedMessages);
    await _mount(t, engine, disableAnimations: true);
    final deck = find.byType(SwipeDeck<CategoryQuestion>);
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
    await g.moveBy(const Offset(250, 0));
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

  shellTest('fits 320 dp at 200% text, both faces', (t) async {
    final engine = await openEngine(t, messages: unbrandedMessages);
    await _mount(t, engine, size: const Size(320, 1600), textScale: 2);
    expect(t.takeException(), isNull);
    await t.tap(_inTop(find.text('Change')));
    await _settle(t);
    expect(t.takeException(), isNull);
  });
}
