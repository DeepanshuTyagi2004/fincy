import 'package:fincy/widgets/reveal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

const _frame = Duration(milliseconds: 16);
const _below = ValueKey('below');

/// A 200 dp section that shows while [shown] is true, with a box below it.
Future<void> _mount(
  WidgetTester tester,
  ValueNotifier<bool> shown, {
  bool disableAnimations = false,
  VoidCallback? onTap,
}) => pumpFincy(
  tester,
  Scaffold(
    body: ValueListenableBuilder<bool>(
      valueListenable: shown,
      builder: (context, s, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Reveal(
            child: s
                ? GestureDetector(
                    onTap: onTap,
                    child: const SizedBox(
                      width: 300,
                      height: 200,
                      child: Text('section'),
                    ),
                  )
                : null,
          ),
          const SizedBox(key: _below, width: 10, height: 10),
        ],
      ),
    ),
  ),
  disableAnimations: disableAnimations,
);

double _height(WidgetTester tester) =>
    tester.getSize(find.byType(Reveal)).height;

double _belowTop(WidgetTester tester) =>
    tester.getTopLeft(find.byKey(_below)).dy;

/// Per-frame heights from the frame of the change on, for [frames] frames.
Future<List<double>> _frames(WidgetTester tester, int frames) async {
  await tester.pump();
  final heights = [_height(tester)];
  for (var i = 0; i < frames; i++) {
    await tester.pump(_frame);
    heights.add(_height(tester));
  }
  return heights;
}

/// Gentle start, no frame over a fifth of the change, one way, never past
/// the end, and on it at last.
void _expectSmooth(List<double> heights, double from, double to) {
  final total = to - from;
  var last = from;
  for (final h in heights) {
    final step = h - last;
    expect(step.abs(), lessThanOrEqualTo(total.abs() * .2));
    expect(step * total, greaterThanOrEqualTo(0));
    expect((h - from) / total, lessThanOrEqualTo(1));
    last = h;
  }
  expect((heights[1] - from).abs(), lessThan(total.abs() * .1)); // gently
  expect(heights.last, moreOrLessEquals(to, epsilon: .5));
}

void main() {
  testWidgets('a section there from the start shows at once', (tester) async {
    final shown = ValueNotifier(true);
    addTearDown(shown.dispose);
    await _mount(tester, shown, disableAnimations: false);
    expect(_height(tester), 200);
    // At rest nothing is clipped (a card may fly past the edges).
    expect(
      tester.widget<ClipRect>(find.byType(ClipRect)).clipBehavior,
      Clip.none,
    );
  });

  testWidgets('a section that goes closes on the spring and fades; the box '
      'below glides up', (tester) async {
    final shown = ValueNotifier(true);
    addTearDown(shown.dispose);
    var taps = 0;
    await _mount(tester, shown, onTap: () => taps++);
    final top = _belowTop(tester);
    shown.value = false;
    final heights = await _frames(tester, 40);
    _expectSmooth(heights, 200, 0);
    await tester.pumpAndSettle();
    expect(find.text('section'), findsNothing);
    expect(_belowTop(tester), top - 200);
    expect(taps, 0);
  });

  testWidgets('while it closes it is clipped, faded and takes no taps', (
    tester,
  ) async {
    final shown = ValueNotifier(true);
    addTearDown(shown.dispose);
    var taps = 0;
    await _mount(tester, shown, onTap: () => taps++);
    shown.value = false;
    await tester.pump();
    await tester.pump(_frame * 4);
    expect(find.text('section'), findsOneWidget);
    expect(
      tester.widget<ClipRect>(find.byType(ClipRect)).clipBehavior,
      Clip.hardEdge,
    );
    final fade = tester.widget<FadeTransition>(
      find.descendant(
        of: find.byType(Reveal),
        matching: find.byType(FadeTransition),
      ),
    );
    expect(fade.opacity.value, inExclusiveRange(0, 1));
    await tester.tap(find.text('section'), warnIfMissed: false);
    expect(taps, 0);
    await tester.pumpAndSettle();
  });

  testWidgets('a section that appears grows in on the spring', (tester) async {
    final shown = ValueNotifier(false);
    addTearDown(shown.dispose);
    await _mount(tester, shown);
    expect(_height(tester), 0);
    shown.value = true;
    final heights = await _frames(tester, 40);
    _expectSmooth(heights, 0, 200);
    await tester.pumpAndSettle();
    expect(_height(tester), 200);
  });

  testWidgets('coming back mid-close turns around without a kink', (
    tester,
  ) async {
    final shown = ValueNotifier(true);
    addTearDown(shown.dispose);
    await _mount(tester, shown);
    shown.value = false;
    await tester.pump();
    final heights = [_height(tester)];
    for (var i = 0; i < 40; i++) {
      if (i == 8) shown.value = true;
      await tester.pump(_frame);
      heights.add(_height(tester));
    }
    for (var i = 2; i < heights.length; i++) {
      final step = heights[i] - heights[i - 1];
      final before = heights[i - 1] - heights[i - 2];
      expect((step - before).abs(), lessThan(200 * .08), reason: 'frame $i');
    }
    await tester.pumpAndSettle();
    expect(_height(tester), 200);
    expect(find.text('section'), findsOneWidget);
  });

  testWidgets('reduced motion shows and goes at once', (tester) async {
    final shown = ValueNotifier(true);
    addTearDown(shown.dispose);
    await _mount(tester, shown, disableAnimations: true);
    shown.value = false;
    await tester.pump();
    expect(_height(tester), 0);
    expect(find.text('section'), findsNothing);
    shown.value = true;
    await tester.pump();
    expect(_height(tester), 200);
  });
}
