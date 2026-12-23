import 'package:fincy/app/categories.dart';
import 'package:fincy/app/category_order.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/app/subcategories.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy/features/sorting/full_question_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/pump_fincy.dart';
import '../../support/questions.dart';
import '../../support/pick_just.dart';
import '../../support/shell_harness.dart';
import '../today/today_harness.dart' show settleReal;

const _small = Size(320, 640);

/// Mounts a card holding its own flip and scope state, as the page does.
Future<List<(String, bool)>> _mount(
  WidgetTester t,
  CategoryQuestion q, {
  bool flipped = false,
  bool always = true,
  List<bool>? scopes,
  List<bool>? flips,
  double textScale = 1,
  bool dark = true,
  Size size = const Size(390, 844),
  List<Override> overrides = const [],
}) async {
  final answers = <(String, bool)>[];
  var isFlipped = flipped;
  var isAlways = always;
  await pumpFincy(
    t,
    ProviderScope(
      overrides: overrides,
      child: Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) => FullQuestionCard(
            question: q,
            flipped: isFlipped,
            always: isAlways,
            onFlip: (f) {
              flips?.add(f);
              setState(() => isFlipped = f);
            },
            onScope: (a) {
              scopes?.add(a);
              setState(() => isAlways = a);
            },
            onAnswer: (c, a) => answers.add((c, a)),
          ),
        ),
      ),
    ),
    textScale: textScale,
    dark: dark,
    size: size,
  );
  return answers;
}

void main() {
  setUp(CustomCategories.clear);
  tearDown(CustomCategories.clear);

  group('front', () {
    testWidgets('shows the payment in full with the guess pinned', (t) async {
      await _mount(t, question());
      expect(find.text('Swiggy'), findsWidgets);
      expect(find.text('Food?'), findsOneWidget);
      expect(find.text('Change'), findsOneWidget);
      expect(find.text('Yes'), findsOneWidget);
      expect(
        t.getSize(find.byKey(const ValueKey('pill-change'))),
        t.getSize(find.byKey(const ValueKey('pill-yes'))),
      );
      expect(t.getSize(find.byKey(const ValueKey('pill-yes'))).height, 48);
    });

    testWidgets('Yes answers with the guess and the scope', (t) async {
      final answers = await _mount(t, question());
      await t.tap(find.byKey(const ValueKey('pill-yes')));
      await t.pumpAndSettle();
      expect(answers, [('food', true)]);
    });

    testWidgets('a payment with no payee still builds', (t) async {
      await _mount(t, question(counterparty: null, rulePattern: null));
      expect(t.takeException(), isNull);
      expect(find.byKey(const ValueKey('pill-yes')), findsOneWidget);
    });

    testWidgets('no payee: Yes is a single payment', (t) async {
      final answers = await _mount(t, question(rulePattern: null));
      await t.tap(find.byKey(const ValueKey('pill-yes')));
      expect(answers, [('food', false)]);
    });

    testWidgets('no guess: one pill, Pick a category flips', (t) async {
      final flips = <bool>[];
      await _mount(t, question(guess: null), flips: flips);
      expect(find.text('No guess yet'.toUpperCase()), findsOneWidget);
      expect(find.byKey(const ValueKey('pill-yes')), findsNothing);
      await t.tap(find.text('Pick a category'));
      await t.pumpAndSettle();
      expect(flips, [true]);
      expect(find.byKey(const ValueKey('cat-search')), findsOneWidget);
    });
  });

  group('back', () {
    testWidgets('Change flips to the picker with every category', (t) async {
      final flips = <bool>[];
      await _mount(t, question(), flips: flips);
      await t.tap(find.byKey(const ValueKey('pill-change')));
      await t.pumpAndSettle();
      expect(find.text('What was Swiggy?'), findsOneWidget);
      expect(find.text('Search or create a category'), findsOneWidget);
      expect(find.text('Always for Swiggy'), findsOneWidget);
      expect(find.text('Just this payment'), findsOneWidget);
      expect(find.byKey(const ValueKey('cat-food')), findsOneWidget);
      expect(find.byKey(const ValueKey('cat-new')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('cat-food')),
          matching: find.text("Fincy's guess"),
        ),
        findsOneWidget,
      );
      await t.tap(find.byKey(const ValueKey('full-back-button')));
      await t.pumpAndSettle();
      expect(flips, [true, false]);
      expect(find.byKey(const ValueKey('cat-search')), findsNothing);
    });

    testWidgets('a row answers with the scope; the scope switch reports', (
      t,
    ) async {
      final scopes = <bool>[];
      final answers = await _mount(
        t,
        question(),
        flipped: true,
        scopes: scopes,
      );
      await t.tap(find.byKey(const ValueKey('full-scope-1')));
      await t.pumpAndSettle();
      expect(scopes, [false]);
      expect(
        find.text(
          'Only this payment changes. Others to the same payee keep their category.',
        ),
        findsOneWidget,
      );
      await pickJust(t, 'groceries');
      expect(answers, [('groceries', false)]);
    });

    testWidgets('no payee hides the scope', (t) async {
      final answers = await _mount(
        t,
        question(rulePattern: null),
        flipped: true,
      );
      expect(find.byKey(const ValueKey('full-scope-0')), findsNothing);
      expect(
        find.text('This payment has no payee, so only this payment changes.'),
        findsOneWidget,
      );
      await pickJust(t, 'food');
      expect(answers, [('food', false)]);
    });

    testWidgets('search filters and offers Create', (t) async {
      await _mount(t, question(), flipped: true);
      await t.enterText(find.byKey(const ValueKey('cat-search')), 'groc');
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('cat-groceries')), findsOneWidget);
      expect(find.byKey(const ValueKey('cat-food')), findsNothing);
      expect(find.byKey(const ValueKey('cat-new')), findsNothing);
      expect(find.text('Create “groc”'), findsOneWidget);
      await t.enterText(find.byKey(const ValueKey('cat-search')), 'FOOD');
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('cat-create')), findsNothing);
    });
  });

  for (final dark in [true, false]) {
    for (final flipped in [false, true]) {
      testWidgets('fits 320 dp at 200% text (dark $dark, flipped $flipped)', (
        t,
      ) async {
        await _mount(
          t,
          question(
            counterparty: 'A very long payee name for a small phone',
            count: 999,
            totalPaise: 9999999900,
          ),
          flipped: flipped,
          textScale: 2,
          dark: dark,
          size: _small,
        );
        expect(t.takeException(), isNull);
      });
    }
  }

  shellTest('a made subcategory answers only after its sheet has closed', (
    t,
  ) async {
    final engine = await openEngine(t);
    addTearDown(CustomSubcategories.clear);
    final answers = await _mount(
      t,
      question(),
      flipped: true,
      overrides: [
        engineProvider.overrideWithValue(engine),
        // Live engine streams would outlast the engine at teardown.
        categoryRankProvider.overrideWith((ref) => Stream.value(const [])),
        customSubcategoriesProvider.overrideWith(
          (ref) => Stream.value(const []),
        ),
      ],
    );
    Future<void> tap(Finder finder) async {
      await t.ensureVisible(finder);
      await t.pumpAndSettle();
      await t.tap(finder);
    }

    await tap(find.byKey(const ValueKey('cat-transport')));
    await t.pumpAndSettle();
    await tap(find.byKey(const ValueKey('sub-add-transport')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const ValueKey('subcategory-name')), 'Pool');
    await tap(find.byKey(const ValueKey('subcategory-save')));
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(answers, isEmpty);
    await settleReal(t);
    await settleReal(t);
    expect(answers.single.$1, startsWith('transport/custom:'));
  });
}
