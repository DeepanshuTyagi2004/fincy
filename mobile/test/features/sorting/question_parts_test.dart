import 'package:fincy/features/sorting/question_parts.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/pump_fincy.dart';
import '../../support/questions.dart';

void main() {
  group('GuessBlock', () {
    testWidgets('shows the tag with the reason and the question', (t) async {
      await pumpFincy(t, Scaffold(body: GuessBlock(question: question())));
      expect(find.text("FINCY'S GUESS · NAME HAS “CAFE”"), findsOneWidget);
      expect(find.text('Food?'), findsOneWidget);
    });

    testWidgets('no guess says so', (t) async {
      await pumpFincy(
        t,
        Scaffold(body: GuessBlock(question: question(guess: null))),
      );
      expect(find.text('NO GUESS YET'), findsOneWidget);
      expect(find.text('What was it?'), findsOneWidget);
    });

    testWidgets('large uses the Full view circle', (t) async {
      await pumpFincy(
        t,
        Scaffold(body: GuessBlock(question: question(), large: true)),
      );
      final circle = t.getSize(
        find.ancestor(of: find.byType(Icon), matching: find.byType(Container)),
      );
      expect(circle.width, 46);
    });
  });

  group('GuessBlock sorted', () {
    testWidgets('says the category and who sorted it, with no guess tag', (
      t,
    ) async {
      await pumpFincy(
        t,
        Scaffold(
          body: Column(
            children: [
              GuessBlock(question: question(), sortedCategory: 'food'),
              GuessBlock(
                question: question(),
                sortedCategory: 'shopping',
                sortedByYou: true,
              ),
            ],
          ),
        ),
      );
      expect(find.text('Food · sorted by Fincy'), findsOneWidget);
      expect(find.text('Shopping · sorted by you'), findsOneWidget);
      expect(find.textContaining("FINCY'S GUESS"), findsNothing);
    });
  });

  group('AnswerPills', () {
    testWidgets('sorted: the Yes pill reads Looks right', (t) async {
      await pumpFincy(
        t,
        Scaffold(
          body: AnswerPills(
            hasGuess: true,
            sorted: true,
            onChange: () {},
            onYes: () {},
          ),
        ),
      );
      expect(find.text('Looks right'), findsOneWidget);
      expect(find.text('Yes'), findsNothing);
    });

    testWidgets('compact Change, Yes and Split share one row at 390 dp', (
      t,
    ) async {
      await pumpFincy(
        t,
        Scaffold(
          body: AnswerPills(
            hasGuess: true,
            onChange: () {},
            onYes: () {},
            onSplit: () {},
          ),
        ),
        size: const Size(390, 844),
      );
      final dy = [
        for (final k in ['pill-change', 'pill-yes', 'pill-split'])
          t.getTopLeft(find.byKey(ValueKey(k))).dy,
      ];
      expect(dy.toSet(), hasLength(1));
    });

    testWidgets('Change and Yes call back; 36 dp visual in a 48 dp target', (
      t,
    ) async {
      var changed = 0, yes = 0;
      await pumpFincy(
        t,
        Scaffold(
          body: AnswerPills(
            hasGuess: true,
            onChange: () => changed++,
            onYes: () => yes++,
          ),
        ),
      );
      expect(t.getSize(find.byKey(const ValueKey('pill-yes'))).height, 48);
      expect(
        t
            .getSize(
              find
                  .descendant(
                    of: find.byKey(const ValueKey('pill-yes')),
                    matching: find.byType(DecoratedBox),
                  )
                  .first,
            )
            .height,
        36,
      );
      await t.tap(find.text('Change'));
      await t.tap(find.text('Yes'));
      expect([changed, yes], [1, 1]);
    });

    testWidgets('no guess: one Pick a category pill calls onChange', (t) async {
      var changed = 0;
      await pumpFincy(
        t,
        Scaffold(
          body: AnswerPills(
            hasGuess: false,
            onChange: () => changed++,
            onYes: () => fail('no yes'),
          ),
        ),
      );
      expect(find.text('Yes'), findsNothing);
      await t.tap(find.text('Pick a category'));
      expect(changed, 1);
    });

    testWidgets('large: two equal 48 dp pills', (t) async {
      await pumpFincy(
        t,
        Scaffold(
          body: AnswerPills(
            hasGuess: true,
            onChange: () {},
            onYes: () {},
            large: true,
          ),
        ),
      );
      final a = t.getSize(find.byKey(const ValueKey('pill-change')));
      final b = t.getSize(find.byKey(const ValueKey('pill-yes')));
      expect(a, b);
      expect(a.height, 48);
    });

    testWidgets('fits 320 dp at 200% text', (t) async {
      await pumpFincy(
        t,
        Scaffold(
          body: AnswerPills(hasGuess: true, onChange: () {}, onYes: () {}),
        ),
        size: smallPhone,
        textScale: 2,
      );
      expect(t.takeException(), isNull);
    });
    testWidgets('compact Split: icon pill labelled "Split this"', (t) async {
      var split = 0;
      await pumpFincy(
        t,
        Scaffold(
          body: AnswerPills(
            hasGuess: true,
            onChange: () {},
            onYes: () {},
            onSplit: () => split++,
          ),
        ),
      );
      final pill = find.byKey(const ValueKey('pill-split'));
      expect(
        find.descendant(
          of: pill,
          matching: find.byIcon(Icons.call_split_rounded),
        ),
        findsOneWidget,
      );
      expect(find.text('Split'), findsNothing);
      expect(t.getSize(pill).height, 48);
      expect(find.bySemanticsLabel('Split this'), findsOneWidget);
      await t.tap(pill);
      expect(split, 1);
    });

    testWidgets('no onSplit: no Split pill', (t) async {
      await pumpFincy(
        t,
        Scaffold(
          body: AnswerPills(hasGuess: true, onChange: () {}, onYes: () {}),
        ),
      );
      expect(find.byKey(const ValueKey('pill-split')), findsNothing);
    });

    testWidgets('large: three equal 48 dp pills with a Split label', (t) async {
      var split = 0;
      await pumpFincy(
        t,
        Scaffold(
          body: AnswerPills(
            hasGuess: true,
            onChange: () {},
            onYes: () {},
            onSplit: () => split++,
            large: true,
          ),
        ),
      );
      final a = t.getSize(find.byKey(const ValueKey('pill-change')));
      final b = t.getSize(find.byKey(const ValueKey('pill-yes')));
      final c = t.getSize(find.byKey(const ValueKey('pill-split')));
      expect(a, b);
      expect(b, c);
      expect(c.height, 48);
      await t.tap(find.text('Split'));
      expect(split, 1);
    });

    testWidgets('large at 320 dp and 200% text: pills stack, no overflow', (
      t,
    ) async {
      await pumpFincy(
        t,
        Scaffold(
          body: AnswerPills(
            hasGuess: true,
            onChange: () {},
            onYes: () {},
            onSplit: () {},
            large: true,
          ),
        ),
        size: smallPhone,
        textScale: 2,
      );
      expect(t.takeException(), isNull);
      expect(
        t.getTopLeft(find.byKey(const ValueKey('pill-yes'))).dy,
        greaterThan(t.getTopLeft(find.byKey(const ValueKey('pill-change'))).dy),
      );
    });

    testWidgets('compact with Split fits 320 dp at 200% text', (t) async {
      await pumpFincy(
        t,
        Scaffold(
          body: AnswerPills(
            hasGuess: true,
            onChange: () {},
            onYes: () {},
            onSplit: () {},
          ),
        ),
        size: smallPhone,
        textScale: 2,
      );
      expect(t.takeException(), isNull);
    });
  });
}
