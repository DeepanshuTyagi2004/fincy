import 'package:fincy/app/theme/swipe_tokens.dart';
import 'package:fincy/widgets/deck_height.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

const _frame = Duration(milliseconds: 16);

void main() {
  final box = find
      .descendant(of: find.byType(DeckHeight), matching: find.byType(SizedBox))
      .first;

  /// Mounts a deck at 100, then asks for 300. [seen] collects the height
  /// the child is laid out at, once per layout builder call.
  Future<void> grow(
    WidgetTester tester,
    List<double> seen, {
    bool disableAnimations = false,
  }) async {
    final height = ValueNotifier<double>(100);
    addTearDown(height.dispose);
    await pumpFincy(
      tester,
      Scaffold(
        body: Align(
          alignment: Alignment.topCenter,
          child: ValueListenableBuilder<double>(
            valueListenable: height,
            builder: (context, h, _) => DeckHeight(
              height: h,
              child: LayoutBuilder(
                builder: (context, box) {
                  seen.add(box.maxHeight);
                  return const SizedBox.expand();
                },
              ),
            ),
          ),
        ),
      ),
      disableAnimations: disableAnimations,
    );
    height.value = 300;
    await tester.pump();
  }

  testWidgets(
    'the box animates, the child is laid out once at the new height',
    (tester) async {
      final seen = <double>[];
      await grow(tester, seen);
      expect(seen.last, 300);
      final laidOut = seen.length;
      var last = tester.getSize(box).height;
      for (var i = 0; i < 12; i++) {
        await tester.pump(_frame);
        final now = tester.getSize(box).height;
        expect(now, greaterThanOrEqualTo(last));
        last = now;
      }
      expect(last, greaterThan(100));
      await tester.pumpAndSettle();
      expect(tester.getSize(box).height, 300);
      expect(seen.length, laidOut); // never again while the box moved
    },
  );

  testWidgets('reduced motion resizes at once', (tester) async {
    await grow(tester, [], disableAnimations: true);
    await tester.pump();
    expect(tester.getSize(box).height, 300);
  });

  testWidgets('the clip is open to the sides and the top, shut below', (
    tester,
  ) async {
    await grow(tester, []);
    await tester.pump(_frame); // the box is moving
    final moving = tester.widget<ClipRect>(find.byType(ClipRect)).clipper!;
    final shut = moving.getClip(const Size(100, 50));
    expect(shut.bottom, 50);
    expect(shut.left, lessThan(0));
    expect(shut.top, lessThan(0));
    expect(shut.right, greaterThan(100));
    await tester.pumpAndSettle();
    // At rest the clip reaches the card's shadow below the box.
    final resting = tester.widget<ClipRect>(find.byType(ClipRect)).clipper!;
    expect(
      resting.getClip(const Size(100, 50)).bottom,
      50 + SwipeTokens.shadowReach,
    );
    expect(resting.shouldReclip(moving), isTrue);
    expect(resting.shouldReclip(resting), isFalse);
  });

  /// Mounts a [DeckHeight] driven by [height] and [footer]; [lag] gets the
  /// lag the deck inside reads.
  Future<void> mount(
    WidgetTester tester,
    ValueNotifier<(double?, double)> spec, {
    void Function(DeckLag? lag)? lag,
    List<double>? laidOut,
    bool disableAnimations = false,
  }) => pumpFincy(
    tester,
    Scaffold(
      body: Align(
        alignment: Alignment.topCenter,
        child: ValueListenableBuilder<(double?, double)>(
          valueListenable: spec,
          builder: (context, s, _) => DeckHeight(
            height: s.$1,
            footer: s.$2,
            fallback: 400,
            child: LayoutBuilder(
              builder: (context, box) {
                laidOut?.add(box.maxHeight);
                lag?.call(DeckHeight.lagOf(context));
                return const SizedBox.expand();
              },
            ),
          ),
        ),
      ),
    ),
    disableAnimations: disableAnimations,
  );

  double shown(WidgetTester tester) => tester.getSize(box).height;

  testWidgets('a new target mid-move carries the height and speed on', (
    tester,
  ) async {
    final spec = ValueNotifier<(double?, double)>((100, 0));
    addTearDown(spec.dispose);
    await mount(tester, spec);
    spec.value = (300, 0);
    await tester.pump();
    final heights = [shown(tester)];
    for (var i = 0; i < 40; i++) {
      // Back to 150 while it is still growing fast.
      if (i == 6) spec.value = (150, 0);
      await tester.pump(_frame);
      heights.add(shown(tester));
    }
    final steps = [
      for (var i = 1; i < heights.length; i++) heights[i] - heights[i - 1],
    ];
    // Starts gently: the first frame covers under a fifth of the change.
    expect(steps.first.abs(), lessThan(200 * .2));
    // The speed never jumps from one frame to the next, not even where the
    // target changes (a restart from rest would drop it to 0, a curve from
    // 0 would jump it up).
    for (var i = 1; i < steps.length; i++) {
      expect(
        (steps[i] - steps[i - 1]).abs(),
        lessThan(200 * .08),
        reason: 'frame $i',
      );
    }
    // It turned back toward the new target and rests exactly on it.
    expect(heights.reduce((a, b) => a > b ? a : b), lessThan(300));
    await tester.pumpAndSettle();
    expect(shown(tester), 150);
  });

  testWidgets('an unknown height holds; the first known one shows at once', (
    tester,
  ) async {
    final spec = ValueNotifier<(double?, double)>((null, 0));
    addTearDown(spec.dispose);
    final laidOut = <double>[];
    DeckLag? lag;
    await mount(tester, spec, laidOut: laidOut, lag: (l) => lag = l);
    // Nothing known yet: the deck is laid out at the fallback (so a card can
    // measure itself) in a box of no height, shut at the bottom.
    expect(shown(tester), 0);
    expect(laidOut.last, 400);
    expect(lag!.value, 0);
    final clip = tester.widget<ClipRect>(find.byType(ClipRect)).clipper!;
    expect(clip.getClip(const Size(100, 0)).bottom, 0);
    // The first real height shows at once: there was nothing to move from.
    spec.value = (120, 0);
    await tester.pump();
    expect(shown(tester), 120);
    expect(laidOut.last, 120);
    // Unknown again (a card that has not reported): the box holds.
    spec.value = (null, 0);
    await tester.pumpAndSettle();
    expect(shown(tester), 120);
    // Known: one move, to it.
    spec.value = (180, 0);
    await tester.pump();
    await tester.pump(_frame);
    expect(shown(tester), inExclusiveRange(120, 180));
    await tester.pumpAndSettle();
    expect(shown(tester), 180);
  });

  testWidgets('a new fallback moves only the layout of an unknown deck', (
    tester,
  ) async {
    final spec = ValueNotifier<(double?, double)>((null, 0));
    addTearDown(spec.dispose);
    final laidOut = <double>[];
    await pumpFincy(
      tester,
      Scaffold(
        body: Align(
          alignment: Alignment.topCenter,
          child: ValueListenableBuilder<(double?, double)>(
            valueListenable: spec,
            builder: (context, s, _) => DeckHeight(
              height: s.$1,
              fallback: s.$2,
              child: LayoutBuilder(
                builder: (context, box) {
                  laidOut.add(box.maxHeight);
                  return const SizedBox.expand();
                },
              ),
            ),
          ),
        ),
      ),
    );
    spec.value = (null, 250);
    await tester.pump();
    expect(laidOut.last, 250);
    expect(shown(tester), 0);
  });

  testWidgets('the footer opens under the cards; the cards keep their size', (
    tester,
  ) async {
    final spec = ValueNotifier<(double?, double)>((200, 0));
    addTearDown(spec.dispose);
    final laidOut = <double>[];
    DeckLag? lag;
    await mount(tester, spec, laidOut: laidOut, lag: (l) => lag = l);
    spec.value = (200, 48);
    await tester.pump();
    // The deck is laid out once with the room; the cards' lag stays 0 while
    // the box grows, so a resting card does not shrink and grow back.
    expect(laidOut.last, 248);
    var last = shown(tester);
    for (var i = 0; i < 12; i++) {
      await tester.pump(_frame);
      expect(lag!.value, 0);
      expect(shown(tester), greaterThanOrEqualTo(last));
      last = shown(tester);
    }
    await tester.pumpAndSettle();
    expect(shown(tester), 248);
    // And closes again.
    spec.value = (200, 0);
    await tester.pump();
    await tester.pump(_frame);
    expect(lag!.value, 0);
    expect(shown(tester), inExclusiveRange(200, 248));
    await tester.pumpAndSettle();
    expect(shown(tester), 200);
  });

  testWidgets('reduced motion opens the footer at once', (tester) async {
    final spec = ValueNotifier<(double?, double)>((200, 0));
    addTearDown(spec.dispose);
    await mount(tester, spec, disableAnimations: true);
    spec.value = (200, 48);
    await tester.pump();
    expect(shown(tester), 248);
  });
}
