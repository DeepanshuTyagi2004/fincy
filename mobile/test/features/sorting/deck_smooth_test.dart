import 'dart:async';

import 'package:fincy/app/clock.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/app/theme/fincy_theme.dart';
import 'package:fincy/features/sorting/just_paid_section.dart';
import 'package:fincy/features/sorting/question_card.dart';
import 'package:fincy/features/sorting/sorting_providers.dart';
import 'package:fincy/l10n/gen/app_localizations.dart';
import 'package:fincy/widgets/deck_height.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../../support/questions.dart';
import '../../support/shell_harness.dart';

/// Home "Just paid" in motion: frame by frame, a drag or a flight must not
/// rebuild the card or lay its content out again, even while the deck's
/// height animates to a taller card.

const _frame = Duration(milliseconds: 16);

/// Counts rebuilds of [QuestionCard] and layouts of its measured content
/// (`MeasureHeight`) while a test pumps frames.
class _Work {
  final _saved = debugPrint;
  int cardBuilds = 0;
  int contentLayouts = 0;

  void start() {
    debugOnRebuildDirtyWidget = (e, _) {
      if (e.widget is QuestionCard) cardBuilds++;
    };
    debugPrintLayouts = true;
    debugPrint = (message, {wrapWidth}) {
      if (message != null && message.contains('_RenderMeasureHeight')) {
        contentLayouts++;
      }
    };
  }

  void reset() {
    cardBuilds = 0;
    contentLayouts = 0;
  }

  void stop() {
    debugOnRebuildDirtyWidget = null;
    debugPrintLayouts = false;
    debugPrint = _saved;
  }
}

/// A size change seen frame by frame from [heights] (frame 0 first, at
/// rest at the old size): it starts gently (no frame covers more than a
/// fifth of the change), moves one way only and never passes [end].
void _expectSmooth(List<double> heights, double end) {
  final start = heights.first;
  final total = end - start;
  expect(total.abs(), greaterThan(20));
  for (var i = 1; i < heights.length; i++) {
    final step = heights[i] - heights[i - 1];
    expect(step.abs(), lessThanOrEqualTo(total.abs() * .2), reason: 'frame $i');
    // One way only: never back toward the old size.
    expect(step * total, greaterThanOrEqualTo(0), reason: 'frame $i');
    // Never past the new size, not even for a frame.
    expect((heights[i] - start) / total, lessThanOrEqualTo(1 + 1e-9));
  }
  expect(heights.last, moreOrLessEquals(end, epsilon: .5));
}

Future<void> _mount(
  WidgetTester t,
  FincyEngine engine,
  Stream<List<CategoryQuestion>> questions,
) async {
  t.view
    ..physicalSize = const Size(390, 1600)
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final overrides = <Override>[
    engineProvider.overrideWith((ref) => engine),
    clockSourceProvider.overrideWithValue(() => DateTime.utc(2026, 12, 10, 6)),
    settledProvider.overrideWithValue(const AsyncData(true)),
    firstReadProvider.overrideWithValue(false),
    categoryQuestionsProvider.overrideWith((ref) => questions),
  ];
  await t.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        theme: FincyTheme.dark(),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(
          body: SingleChildScrollView(child: JustPaidSection()),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  // A long guess reason makes the front of the second card much taller, so
  // the deck's height animates with the first card's flight.
  final tall = question(
    key: 'b',
    rulePattern: 'b',
    id: 2,
    word: List.filled(30, 'wordy').join(' '),
  );
  final short = question(key: 'a', rulePattern: 'a', id: 1);
  final topCard = find.byType(QuestionCard).last;

  Future<(StreamController<List<CategoryQuestion>>, _Work)> mountTwo(
    WidgetTester t, {
    bool tallFirst = false,
  }) async {
    final engine = await openEngine(t);
    final ctrl = StreamController<List<CategoryQuestion>>();
    addTearDown(ctrl.close);
    // Always reset the global debug hooks, even when a test fails.
    // (The binding checks the hooks before tear-downs run, so a passing test
    // also calls `stop` itself.)
    final work = _Work()..start();
    addTearDown(work.stop);
    await _mount(t, engine, ctrl.stream);
    ctrl.add(tallFirst ? [tall, short] : [short, tall]);
    await t.pumpAndSettle();
    return (ctrl, work);
  }

  Size sizeOf(WidgetTester t, String key) => t.getSize(
    find.byWidgetPredicate((w) => w is QuestionCard && w.question.key == key),
  );

  shellTest('a Yes flight builds the cards at its start and end only, and '
      'never lays the card out while the deck grows', (t) async {
    final (_, work) = await mountTwo(t);
    final box = find
        .descendant(
          of: find.byType(DeckHeight),
          matching: find.byType(SizedBox),
        )
        .first;
    final before = t.getSize(box).height;
    work.reset(); // counted from the tap on: frame 0 is in
    await t.tap(find.descendant(of: topCard, matching: find.text('Yes')));
    await t.pump(); // the flight and the deck's growth start here
    // The cards build when the flight starts (the host rebuilds) and not
    // again until it ends.
    final builtAtStart = work.cardBuilds;
    final laidOutAtStart = work.contentLayouts;
    expect(builtAtStart, lessThanOrEqualTo(2));
    final heights = [before];
    for (var i = 0; i < 30; i++) {
      await t.pump(_frame);
      heights.add(t.getSize(box).height);
    }
    expect(heights.last, greaterThan(before + 20));
    // Grows gently and never wobbles, to where the next card rests.
    _expectSmooth(
      heights,
      t.widget<DeckHeight>(find.byType(DeckHeight)).height!,
    );
    expect(work.cardBuilds, builtAtStart);
    expect(work.contentLayouts, laidOutAtStart);
    work.stop();
    await t.pumpAndSettle();
  });

  for (final tallFirst in [false, true]) {
    shellTest('the answered card keeps its size from flight frame 0 '
        '(next card ${tallFirst ? 'shorter' : 'taller'})', (t) async {
      final (_, work) = await mountTwo(t, tallFirst: tallFirst);
      work.stop();
      final answered = tallFirst ? 'b' : 'a';
      final next = tallFirst ? 'a' : 'b';
      final rest = sizeOf(t, answered);
      await t.tap(find.descendant(of: topCard, matching: find.text('Yes')));
      await t.pump(); // frame 0 of the flight; the deck retargets here
      expect(sizeOf(t, answered), rest);
      var frames = 0;
      while (find.byType(QuestionCard).evaluate().length > 1 && frames < 60) {
        await t.pump(_frame);
        if (find.byType(QuestionCard).evaluate().length > 1) {
          expect(sizeOf(t, answered), rest);
        }
        frames++;
      }
      expect(frames, greaterThan(3));
      await t.pumpAndSettle();
      // The deck did retarget: the next card rests at its own height.
      expect(
        sizeOf(t, next).height,
        tallFirst ? lessThan(rest.height) : greaterThan(rest.height),
      );
    });
  }

  for (final toBack in [true, false]) {
    shellTest('a flip ${toBack ? 'grows' : 'shrinks'} the card gently, one '
        'way, straight to the other face', (t) async {
      final (_, work) = await mountTwo(t);
      Finder inTop(Finder f) => find.descendant(of: topCard, matching: f);
      final change = inTop(find.text('Change'));
      final backButton = inTop(find.byKey(const ValueKey('back-button')));
      if (!toBack) {
        await t.tap(change);
        await t.pumpAndSettle();
      }
      final rest = sizeOf(t, 'a').height;
      // The card's first flip: its other face was measured before it, so
      // the deck goes straight to that height from frame 0, no guess first.
      await t.tap(toBack ? change : backButton);
      await t.pump(); // frame 0 of the flip: the deck retargets here
      final heights = [sizeOf(t, 'a').height];
      expect(heights.first, rest);
      work.reset(); // frame 0 rebuilds the cards (the host's flip state)
      for (var i = 0; i < 40; i++) {
        await t.pump(_frame);
        heights.add(sizeOf(t, 'a').height);
        // While the card turns and the deck still resizes (25 frames, past
        // the turn's end), nothing is built or laid out again: no face is
        // built at the edge, and a turned-away back is reset only once
        // everything is still.
        if (i == 24) {
          expect(work.cardBuilds, 0);
          expect(work.contentLayouts, 0);
        }
      }
      work.stop();
      await t.pumpAndSettle();
      _expectSmooth(heights, sizeOf(t, 'a').height);
      // It set off with the turn, not half a turn later when the other face
      // first showed.
      expect(heights[2], isNot(rest));
      expect(
        sizeOf(t, 'a').height,
        toBack ? greaterThan(rest) : lessThan(rest),
      );
    });
  }

  shellTest('a drag and its release build no card until the flight ends', (
    t,
  ) async {
    final (_, work) = await mountTwo(t);
    final g = await t.startGesture(t.getCenter(topCard));
    await g.moveBy(const Offset(10, 0)); // past the touch slop
    await t.pump(_frame);
    work.reset();
    for (var i = 0; i < 10; i++) {
      await g.moveBy(const Offset(12, 0));
      await t.pump(_frame);
    }
    expect(work.cardBuilds, 0);
    expect(work.contentLayouts, 0);
    work.stop();
    await g.up();
    await t.pumpAndSettle();
  });
}
