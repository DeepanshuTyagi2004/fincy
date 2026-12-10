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
}
