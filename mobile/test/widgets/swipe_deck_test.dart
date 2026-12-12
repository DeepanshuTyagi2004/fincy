import 'dart:async';
import 'dart:math' as math;

import 'package:fincy/app/theme/fincy_colors.dart';
import 'package:fincy/app/theme/swipe_tokens.dart';
import 'package:fincy/widgets/swipe_deck.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

const _previewRight = ValueKey('swipeDeckPreviewRight'); // shown on the left
const _previewLeft = ValueKey('swipeDeckPreviewLeft'); // shown on the right
const _glowLeft = ValueKey('swipeDeckGlowLeft');
const _glowRight = ValueKey('swipeDeckGlowRight');
const _tilt = ValueKey('swipeDeckTilt');

class _Harness {
  final swiped = <(String, SwipeDirection)>[];
  Future<void> Function(String, SwipeDirection)? override;

  Future<void> onSwiped(String item, SwipeDirection dir) async {
    swiped.add((item, dir));
    await override?.call(item, dir);
  }
}

Widget _deck(
  _Harness h, {
  List<String> items = const ['A', 'B', 'C'],
  bool Function(String, SwipeDirection)? canSwipe,
  String Function(String, SwipeDirection)? blockedHint,
  void Function(String, SwipeDirection)? onBlockedAction,
  SwipeDeckController? controller,
  String left = 'Keep separate',
  String right = 'Club',
  Widget Function(BuildContext)? onEmpty,
  Widget Function(BuildContext, String)? card,
  String Function(String)? rightSub,
  String Function(String)? leftSub,
  IconData? rightIcon,
  String Function(String)? rightLabelOf,
  IconData Function(String)? rightIconOf,
  SwipeTone rightTone = SwipeTone.linked,
  ValueChanged<bool>? onHintChanged,
}) {
  return Scaffold(
    body: SwipeDeck<String>(
      items: items,
      itemKey: (i) => i,
      cardBuilder:
          card ??
          (context, i) =>
              Container(alignment: Alignment.center, child: Text(i)),
      onSwiped: h.onSwiped,
      leftLabel: left,
      rightLabel: right,
      canSwipe: canSwipe,
      blockedHint: blockedHint,
      onBlockedAction: onBlockedAction,
      onEmpty: onEmpty,
      controller: controller,
      rightSubLabel: rightSub,
      leftSubLabel: leftSub,
      rightIcon: rightIcon,
      rightLabelOf: rightLabelOf,
      rightIconOf: rightIconOf,
      rightTone: rightTone,
      onHintChanged: onHintChanged,
    ),
  );
}

/// An item whose [label] can change while its [key] stays.
class _Item {
  const _Item(this.key, this.label);
  final String key;
  final String label;
}

Widget _dataDeck(
  ValueNotifier<List<_Item>> items, {
  SwipeDeckController? controller,
}) => Scaffold(
  body: ValueListenableBuilder<List<_Item>>(
    valueListenable: items,
    builder: (context, list, _) => SwipeDeck<_Item>(
      items: list,
      itemKey: (i) => i.key,
      cardBuilder: (context, i) =>
          Container(alignment: Alignment.center, child: Text(i.label)),
      onSwiped: (i, d) async {},
      leftLabel: 'Later',
      rightLabel: 'Yes',
      controller: controller,
    ),
  ),
);

double _scale(WidgetTester tester, Key preview) => tester
    .widget<Transform>(
      find.byKey(ValueKey('${(preview as ValueKey).value}Ring')),
    )
    .transform
    .storage[0];

double _opacity(WidgetTester tester, Key key) =>
    tester.widget<Opacity>(find.byKey(key).last).opacity;

double _tiltSin(WidgetTester tester) =>
    tester.widget<Transform>(find.byKey(_tilt).last).transform.storage[1];

Future<void> _dragBy(WidgetTester tester, double dx) async {
  await tester.drag(find.text('A'), Offset(dx, 0));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('drag right past the threshold swipes right, next card on top', (
    tester,
  ) async {
    final h = _Harness();
    await pumpFincy(tester, _deck(h));
    await _dragBy(tester, 250);
    expect(h.swiped, [('A', SwipeDirection.right)]);
    expect(find.text('A'), findsNothing);
    expect(tester.getCenter(find.text('B')).dx, 195);
  });

  testWidgets('drag left past the threshold swipes left', (tester) async {
    final h = _Harness();
    await pumpFincy(tester, _deck(h));
    await _dragBy(tester, -250);
    expect(h.swiped, [('A', SwipeDirection.left)]);
  });

  testWidgets('a short slow drag springs back and calls nothing', (
    tester,
  ) async {
    final h = _Harness();
    await pumpFincy(tester, _deck(h));
    final g = await tester.startGesture(tester.getCenter(find.text('A')));
    await g.moveBy(const Offset(60, 0));
    await tester.pump();
    await g.up(); // zero velocity: no fling
    await tester.pumpAndSettle();
    expect(h.swiped, isEmpty);
    expect(tester.getCenter(find.text('A')).dx, 195);
  });

  testWidgets('a drag cancelled past the threshold springs back, no answer', (
    tester,
  ) async {
    final h = _Harness();
    await pumpFincy(tester, _deck(h));
    final g = await tester.startGesture(tester.getCenter(find.text('A')));
    await g.moveBy(const Offset(50, 0));
    await g.moveBy(const Offset(150, 0));
    await tester.pump();
    expect(_opacity(tester, _previewRight), greaterThan(0));
    await g.cancel();
    await tester.pumpAndSettle();
    expect(h.swiped, isEmpty);
    expect(tester.getCenter(find.text('A')).dx, 195);
    expect(_opacity(tester, _previewRight), 0);
    expect(_opacity(tester, _glowLeft), 0);
    expect(_tiltSin(tester), 0);
  });

  testWidgets('a fast fling over a short distance swipes both ways', (
    tester,
  ) async {
    final h = _Harness();
    await pumpFincy(tester, _deck(h));
    await tester.fling(find.text('A'), const Offset(60, 0), 2000);
    await tester.pumpAndSettle();
    await tester.fling(find.text('B'), const Offset(-60, 0), 2000);
    await tester.pumpAndSettle();
    expect(h.swiped, [('A', SwipeDirection.right), ('B', SwipeDirection.left)]);
  });

  testWidgets('a fling against the drag direction springs back', (
    tester,
  ) async {
    final h = _Harness();
    await pumpFincy(tester, _deck(h));
    final g = await tester.startGesture(tester.getCenter(find.text('A')));
    await g.moveBy(const Offset(40, 0));
    await g.moveBy(const Offset(-5, 0));
    await g.moveBy(const Offset(-5, 0));
    await g.up();
    await tester.pumpAndSettle();
    expect(h.swiped, isEmpty);
  });

  testWidgets('nothing about the action is drawn on the card', (tester) async {
    final h = _Harness();
    await pumpFincy(tester, _deck(h));
    final g = await tester.startGesture(tester.getCenter(find.text('A')));
    await g.moveBy(const Offset(100, 0));
    await tester.pump();
    final card = find.ancestor(
      of: find.text('A'),
      matching: find.byType(Transform),
    );
    expect(
      find.descendant(of: card.last, matching: find.byType(Opacity)),
      findsNothing,
    );
    expect(
      find.descendant(of: card.last, matching: find.text('Club')),
      findsNothing,
    );
    await g.up();
    await tester.pumpAndSettle();
  });

  testWidgets('previews and glow: only the revealed side shows', (
    tester,
  ) async {
    final h = _Harness();
    await pumpFincy(tester, _deck(h));
    for (final k in [_previewRight, _previewLeft, _glowLeft, _glowRight]) {
      expect(_opacity(tester, k), 0);
    }
    final g = await tester.startGesture(tester.getCenter(find.text('A')));
    await g.moveBy(const Offset(100, 0));
    await tester.pump();
    expect(_opacity(tester, _previewRight), greaterThan(0));
    expect(_opacity(tester, _previewLeft), 0);
    expect(_opacity(tester, _glowLeft), greaterThan(0));
    expect(_opacity(tester, _glowRight), 0);
    // The right-swipe preview sits on the left, the left-swipe one on the right.
    expect(
      tester.getCenter(find.byKey(_previewRight)).dx,
      lessThan(tester.getCenter(find.byKey(_previewLeft)).dx),
    );

    await g.moveBy(const Offset(-200, 0));
    await tester.pump();
    expect(_opacity(tester, _previewLeft), greaterThan(0));
    expect(_opacity(tester, _previewRight), 0);
    expect(_opacity(tester, _glowRight), greaterThan(0));
    expect(_opacity(tester, _glowLeft), 0);
    await g.up();
    await tester.pumpAndSettle();
  });

  testWidgets('the ring grows past the threshold', (tester) async {
    final h = _Harness();
    await pumpFincy(tester, _deck(h));
    final g = await tester.startGesture(tester.getCenter(find.text('A')));
    await g.moveBy(const Offset(60, 0));
    await tester.pump();
    expect(_scale(tester, _previewRight), 1);
    await g.moveBy(const Offset(120, 0));
    await tester.pump();
    expect(_scale(tester, _previewRight), SwipeTokens.lockScale);
    expect(_opacity(tester, _previewRight), 1);
    await g.moveBy(const Offset(-400, 0));
    await tester.pump();
    expect(_scale(tester, _previewLeft), SwipeTokens.lockScale);
    await g.up();
    await tester.pumpAndSettle();
  });

  testWidgets('previews and glow reset after spring-back and next card', (
    tester,
  ) async {
    final h = _Harness();
    await pumpFincy(tester, _deck(h));
    var g = await tester.startGesture(tester.getCenter(find.text('A')));
    await g.moveBy(const Offset(60, 0));
    await tester.pump();
    await g.up();
    await tester.pumpAndSettle();
    expect(_opacity(tester, _previewRight), 0);
    expect(_opacity(tester, _glowLeft), 0);

    g = await tester.startGesture(tester.getCenter(find.text('A')));
    await g.moveBy(const Offset(250, 0));
    await tester.pump();
    await g.up();
    await tester.pumpAndSettle();
    expect(find.text('B'), findsOneWidget);
    for (final k in [_previewRight, _previewLeft, _glowLeft, _glowRight]) {
      expect(_opacity(tester, k), 0);
    }
    expect(_scale(tester, _previewRight), 1);
  });

  testWidgets('controller.swipe shows the full-strength preview and glow', (
    tester,
  ) async {
    final controller = SwipeDeckController();
    final h = _Harness();
    final done = Completer<void>();
    h.override = (i, d) => done.future;
    await pumpFincy(tester, _deck(h, controller: controller));
    unawaited(controller.swipe(SwipeDirection.right));
    await tester.pump();
    // From rest the preview rides with the card instead of jumping to full.
    expect(_opacity(tester, _previewRight), lessThan(1));
    await tester.pump(const Duration(milliseconds: 200));
    expect(_opacity(tester, _previewRight), 1);
    expect(_opacity(tester, _glowLeft), 1);
    expect(_opacity(tester, _previewLeft), 0);
    expect(_scale(tester, _previewRight), SwipeTokens.lockScale);
    done.complete();
    await tester.pumpAndSettle();
    expect(_opacity(tester, _previewRight), 0);
    expect(_opacity(tester, _glowLeft), 0);

    unawaited(controller.swipe(SwipeDirection.left));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(_opacity(tester, _previewLeft), 1);
    expect(_opacity(tester, _glowRight), 1);
    await tester.pumpAndSettle();
  });

  testWidgets('sub-labels and icons come from the builders', (tester) async {
    final h = _Harness();
    await pumpFincy(
      tester,
      _deck(
        h,
        rightSub: (i) => 'sub-r $i',
        leftSub: (i) => 'sub-l $i',
        rightIcon: Icons.star,
      ),
    );
    expect(find.text('sub-r A'), findsOneWidget);
    expect(find.text('sub-l A'), findsOneWidget);
    expect(find.byIcon(Icons.star), findsOneWidget);
    expect(find.byIcon(Icons.close_rounded), findsOneWidget);
    await pumpFincy(tester, _deck(h));
    expect(find.byIcon(Icons.link_rounded), findsOneWidget);
    expect(find.textContaining('sub-'), findsNothing);
  });

  testWidgets('per-item right label and icon show in the preview', (
    tester,
  ) async {
    final h = _Harness();
    await pumpFincy(
      tester,
      _deck(
        h,
        rightLabelOf: (i) => 'Cat $i',
        rightIconOf: (i) => i == 'A' ? Icons.star : Icons.home,
      ),
    );
    expect(find.text('Cat A'), findsOneWidget);
    expect(find.text('Club'), findsNothing);
    expect(find.byIcon(Icons.star), findsOneWidget);
    await _dragBy(tester, 250);
    expect(find.text('Cat B'), findsOneWidget);
    expect(find.byIcon(Icons.home), findsOneWidget);
  });

  testWidgets('accent tone colours the right ring with the accent', (
    tester,
  ) async {
    final h = _Harness();
    await pumpFincy(tester, _deck(h, rightTone: SwipeTone.accent));
    final colors = tester.element(find.text('A')).fincyColors;
    expect(
      tester.widget<Icon>(find.byIcon(Icons.link_rounded)).color,
      colors.accent,
    );
    await pumpFincy(tester, _deck(h));
    expect(
      tester.widget<Icon>(find.byIcon(Icons.link_rounded)).color,
      colors.txn.linked,
    );
  });

  testWidgets('canSwipe false keeps the card still and shows the hint', (
    tester,
  ) async {
    final h = _Harness();
    await pumpFincy(
      tester,
      _deck(
        h,
        canSwipe: (i, d) => false,
        blockedHint: (i, d) => 'Flipped',
        rightLabelOf: (i) => 'Cat $i',
      ),
    );
    await _dragBy(tester, 250);
    expect(h.swiped, isEmpty);
    expect(find.text('A'), findsOneWidget);
    expect(find.text('Flipped'), findsOneWidget);
    await tester.pump(SwipeTokens.hintHold);
  });

  testWidgets('semantics action uses the per-item label', (tester) async {
    final h = _Harness();
    final handle = tester.ensureSemantics();
    await pumpFincy(tester, _deck(h, rightLabelOf: (i) => 'Cat $i'));
    final data = tester.getSemantics(find.text('A')).getSemanticsData();
    expect(
      data.customSemanticsActionIds!
          .map(CustomSemanticsAction.getAction)
          .map((a) => a!.label),
      contains('Cat A'),
    );
    handle.dispose();
  });

  testWidgets('rotation follows the drag direction', (tester) async {
    final h = _Harness();
    await pumpFincy(tester, _deck(h));
    expect(_tiltSin(tester), 0);
    final g = await tester.startGesture(tester.getCenter(find.text('A')));
    await g.moveBy(const Offset(100, 0));
    await tester.pump();
    expect(_tiltSin(tester), greaterThan(0));
    await g.moveBy(const Offset(-200, 0));
    await tester.pump();
    expect(_tiltSin(tester), lessThan(0));
    await g.up();
    await tester.pumpAndSettle();
  });

  testWidgets('one haptic per threshold crossing', (tester) async {
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          calls.add(call.arguments as String);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final h = _Harness();
    await pumpFincy(tester, _deck(h));
    final g = await tester.startGesture(tester.getCenter(find.text('A')));
    await g.moveBy(const Offset(60, 0));
    await tester.pump();
    expect(calls, isEmpty);
    await g.moveBy(const Offset(150, 0)); // crosses right
    await tester.pump();
    await g.moveBy(const Offset(20, 0)); // still past: no second tick
    await tester.pump();
    expect(calls, ['HapticFeedbackType.lightImpact']);
    await g.moveBy(const Offset(-150, 0)); // back inside
    await tester.pump();
    await g.moveBy(const Offset(-250, 0)); // crosses left
    await tester.pump();
    expect(calls.length, 2);
    await g.up();
    await tester.pumpAndSettle();
  });

  testWidgets('blocked: springs back, hint shows, no callback, no haptic', (
    tester,
  ) async {
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        calls.add(call.method);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final h = _Harness();
    await pumpFincy(
      tester,
      _deck(
        h,
        canSwipe: (i, d) => d != SwipeDirection.right,
        blockedHint: (i, d) => 'Pick 2 or more',
      ),
    );
    final g = await tester.startGesture(tester.getCenter(find.text('A')));
    await g.moveBy(const Offset(250, 0));
    await tester.pump();
    final dim = _opacity(tester, _previewRight);
    expect(dim, greaterThan(0));
    expect(dim, lessThanOrEqualTo(SwipeTokens.blockedPreview));
    expect(
      _opacity(tester, _glowLeft),
      lessThanOrEqualTo(SwipeTokens.blockedGlow),
    );
    expect(_scale(tester, _previewRight), 1); // blocked never locks
    await g.up();
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(h.swiped, isEmpty);
    expect(find.text('Pick 2 or more'), findsOneWidget);
    expect(tester.getCenter(find.text('A')).dx, 195);
    expect(calls, isNot(contains('HapticFeedback.vibrate')));
    await tester.pump(SwipeTokens.hintHold);
    await tester.pump();
    expect(find.text('Pick 2 or more'), findsNothing);
  });

  testWidgets('controller swipes, reports remaining, respects canSwipe', (
    tester,
  ) async {
    final controller = SwipeDeckController();
    expect(controller.remaining, 0);
    await controller.swipe(SwipeDirection.right); // not attached: no-op
    final h = _Harness();
    await pumpFincy(
      tester,
      _deck(h, controller: controller, canSwipe: (i, d) => i != 'B'),
    );
    expect(controller.remaining, 3);
    var notified = 0;
    controller.addListener(() => notified++);
    unawaited(controller.swipe(SwipeDirection.left));
    await tester.pumpAndSettle();
    expect(h.swiped, [('A', SwipeDirection.left)]);
    expect(controller.remaining, 2);
    expect(notified, greaterThan(0));
    await controller.swipe(SwipeDirection.right); // B blocked, no hint text
    await tester.pumpAndSettle();
    expect(h.swiped.length, 1);
  });

  testWidgets('swapping the controller re-attaches it', (tester) async {
    final a = SwipeDeckController();
    final b = SwipeDeckController();
    final h = _Harness();
    await pumpFincy(tester, _deck(h, controller: a));
    await pumpFincy(tester, _deck(h, controller: b));
    expect(a.remaining, 0);
    expect(b.remaining, 3);
    await pumpFincy(tester, _deck(h));
    expect(b.remaining, 0);
  });

  testWidgets('a vertical ListView inside the card still scrolls', (
    tester,
  ) async {
    final h = _Harness();
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await pumpFincy(
      tester,
      _deck(
        h,
        card: (context, i) => ListView(
          controller: i == 'A' ? scroll : null,
          children: [
            for (var n = 0; n < 40; n++)
              SizedBox(height: 60, child: Text('row $n $i')),
          ],
        ),
      ),
    );
    await tester.drag(find.text('row 1 A'), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(scroll.offset, greaterThan(0));
    expect(h.swiped, isEmpty);
  });

  testWidgets(
    'reduced motion: no tilt or travel, a fade, previews still show',
    (tester) async {
      final h = _Harness();
      await pumpFincy(tester, _deck(h), disableAnimations: true);
      var g = await tester.startGesture(tester.getCenter(find.text('A')));
      await g.moveBy(const Offset(100, 0));
      await tester.pump();
      expect(_tiltSin(tester), 0);
      expect(_opacity(tester, _previewRight), greaterThan(0));
      expect(_opacity(tester, _glowLeft), greaterThan(0));
      await g.up();
      await tester.pump();
      expect(h.swiped, isEmpty);
      expect(tester.getCenter(find.text('A')).dx, 195);

      g = await tester.startGesture(tester.getCenter(find.text('A')));
      await g.moveBy(const Offset(300, 0));
      await g.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      // No travel, but the answer is seen: the card fades where it is.
      expect(h.swiped, isEmpty);
      expect(_opacity(tester, _previewRight), 1);
      expect(tester.getCenter(find.text('A')).dx, 495);
      await tester.pumpAndSettle();
      expect(h.swiped, [('A', SwipeDirection.right)]);
      expect(tester.getCenter(find.text('B')).dx, 195);
    },
  );

  testWidgets('semantics actions swipe without dragging', (tester) async {
    final handle = tester.ensureSemantics();
    final h = _Harness();
    await pumpFincy(tester, _deck(h));
    final actions = find.semantics.byPredicate(
      (n) => n.getSemanticsData().customSemanticsActionIds?.isNotEmpty ?? false,
    );
    void act(String label) {
      final node = actions.evaluate().single;
      final id = node.getSemanticsData().customSemanticsActionIds!.firstWhere(
        (i) => CustomSemanticsAction.getAction(i)!.label == label,
      );
      tester.semantics.performAction(
        actions,
        SemanticsAction.customAction,
        args: id,
      );
    }

    act('Club');
    await tester.pumpAndSettle();
    expect(h.swiped, [('A', SwipeDirection.right)]);
    act('Keep separate');
    await tester.pumpAndSettle();
    expect(h.swiped.last, ('B', SwipeDirection.left));
    handle.dispose();
  });

  testWidgets('a blocked screen-reader action runs onBlockedAction', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final h = _Harness();
    final blocked = <(String, SwipeDirection)>[];
    await pumpFincy(
      tester,
      _deck(
        h,
        canSwipe: (item, dir) => dir == SwipeDirection.left,
        onBlockedAction: (item, dir) => blocked.add((item, dir)),
      ),
    );
    final actions = find.semantics.byPredicate(
      (n) => n.getSemanticsData().customSemanticsActionIds?.isNotEmpty ?? false,
    );
    void act(String label) {
      final id = actions
          .evaluate()
          .single
          .getSemanticsData()
          .customSemanticsActionIds!
          .firstWhere(
            (i) => CustomSemanticsAction.getAction(i)!.label == label,
          );
      tester.semantics.performAction(
        actions,
        SemanticsAction.customAction,
        args: id,
      );
    }

    act('Club');
    await tester.pumpAndSettle();
    expect(blocked, [('A', SwipeDirection.right)]);
    expect(h.swiped, isEmpty);
    act('Keep separate');
    await tester.pumpAndSettle();
    expect(h.swiped, [('A', SwipeDirection.left)]);
    handle.dispose();
  });

  testWidgets('onEmpty shows once every card is swiped', (tester) async {
    final h = _Harness();
    await pumpFincy(
      tester,
      _deck(
        h,
        items: ['A'],
        onEmpty: (c) => const Center(child: Text('Done')),
      ),
    );
    await _dragBy(tester, 250);
    expect(find.text('Done'), findsOneWidget);
  });

  testWidgets('empty list without onEmpty is empty', (tester) async {
    final h = _Harness();
    await pumpFincy(tester, _deck(h, items: const []));
    expect(find.byType(SwipeDeck<String>), findsOneWidget);
    expect(find.text('A'), findsNothing);
  });

  testWidgets('a throwing onSwiped brings the card back and reports', (
    tester,
  ) async {
    final h = _Harness()..override = (i, d) async => throw StateError('boom');
    await pumpFincy(tester, _deck(h));
    await _dragBy(tester, 250);
    expect(tester.takeException(), isA<StateError>());
    expect(tester.getCenter(find.text('A')).dx, 195);
    h.override = null;
    await _dragBy(tester, 250); // not stuck busy
    expect(find.text('A'), findsNothing);
  });

  testWidgets('drags are ignored while onSwiped runs', (tester) async {
    final done = Completer<void>();
    final h = _Harness()..override = (i, d) => done.future;
    await pumpFincy(tester, _deck(h));
    await _dragBy(tester, 250);
    expect(h.swiped.length, 1);
    final g = await tester.startGesture(const Offset(195, 400));
    await g.moveBy(const Offset(250, 0));
    await tester.pump();
    await g.up();
    await tester.pump();
    expect(h.swiped.length, 1);
    done.complete();
    await tester.pumpAndSettle();
    expect(find.text('B'), findsOneWidget);
  });

  testWidgets('a removed then re-added item shows again', (tester) async {
    final h = _Harness();
    await pumpFincy(tester, _deck(h, items: ['A', 'B']));
    await _dragBy(tester, 250);
    await pumpFincy(tester, _deck(h, items: ['B']));
    await pumpFincy(tester, _deck(h, items: ['A', 'B']));
    expect(find.text('A'), findsOneWidget);
  });

  testWidgets('320 dp at text scale 2.0 shows long previews without overflow', (
    tester,
  ) async {
    final h = _Harness();
    await pumpFincy(
      tester,
      _deck(
        h,
        left: 'Keep these payments separate for now',
        right: 'Club all of these payments together',
        blockedHint: (i, d) => 'Pick two or more payments first',
        canSwipe: (i, d) => false,
      ),
      size: smallPhone,
      textScale: 2,
    );
    final g = await tester.startGesture(tester.getCenter(find.text('A')));
    await g.moveBy(const Offset(120, 0));
    await tester.pump();
    await g.moveBy(const Offset(-240, 0));
    await tester.pump();
    expect(tester.takeException(), isNull);
    await g.up();
    await tester.pumpAndSettle();
    expect(find.text('Pick two or more payments first'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('after the flight', () {
    testWidgets('the next card rests at once, even if the list drops first', (
      tester,
    ) async {
      final items = ValueNotifier(['A', 'B', 'C']);
      final saved = Completer<void>();
      final h = _Harness()..override = (i, d) => saved.future;
      final controller = SwipeDeckController();
      await pumpFincy(
        tester,
        ValueListenableBuilder(
          valueListenable: items,
          builder: (_, list, _) =>
              _deck(h, items: list, controller: controller),
        ),
      );
      unawaited(controller.swipe(SwipeDirection.right));
      for (var i = 0; i < 80 && h.swiped.isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(h.swiped, [('A', SwipeDirection.right)]);
      // The save is still running; the answered card is gone and the stack
      // rests: B at the centre, C at the behind scale.
      expect(find.text('A'), findsNothing);
      expect(tester.getCenter(find.text('B')).dx, 195);
      expect(controller.leavingKey, 'A');
      items.value = ['B', 'C']; // the list drops A under the busy deck
      await tester.pump();
      expect(tester.getCenter(find.text('B')).dx, 195);
      final behind = tester.widget<Transform>(
        find
            .ancestor(of: find.text('C'), matching: find.byType(Transform))
            .first,
      );
      expect(behind.transform.storage[0], SwipeTokens.behindScale);
      saved.complete();
      await tester.pumpAndSettle();
      expect(controller.remaining, 2);
    });

    testWidgets(
      'the shown card moves to the next card when the flight starts',
      (tester) async {
        final saved = Completer<void>();
        final h = _Harness()..override = (i, d) => saved.future;
        final controller = SwipeDeckController();
        final shown = <Object?>[];
        await pumpFincy(
          tester,
          Scaffold(
            body: SwipeDeck<String>(
              items: const ['A', 'B'],
              itemKey: (i) => i,
              cardBuilder: (_, i) => Text(i),
              onSwiped: h.onSwiped,
              leftLabel: 'L',
              rightLabel: 'R',
              controller: controller,
              onShownChanged: () => shown.add(
                controller.shownOf<String>(const ['A', 'B'], (i) => i),
              ),
            ),
          ),
        );
        expect(controller.leavingKey, isNull);
        unawaited(controller.swipe(SwipeDirection.right));
        await tester.pump();
        expect(shown, ['B']); // the flight began: B is on show
        saved.complete();
        await tester.pumpAndSettle();
        expect(shown, ['B', 'B']); // the card was hidden at the flight's end
      },
    );

    testWidgets('a list that drops the card mid flight shows the next one', (
      tester,
    ) async {
      final items = ValueNotifier(['A', 'B', 'C']);
      final saved = Completer<void>();
      final h = _Harness()..override = (i, d) => saved.future;
      final controller = SwipeDeckController();
      await pumpFincy(
        tester,
        ValueListenableBuilder(
          valueListenable: items,
          builder: (_, list, _) =>
              _deck(h, items: list, controller: controller),
        ),
      );
      unawaited(controller.swipe(SwipeDirection.right));
      await tester.pump();
      expect(controller.shownOf(['A', 'B', 'C'], (i) => i), 'B');
      items.value = ['B', 'C']; // A is gone before its flight ends
      await tester.pump();
      expect(controller.shownOf(['B', 'C'], (i) => i), 'B');
      saved.complete();
      await tester.pumpAndSettle();
      expect(controller.leavingKey, isNull);
      expect(controller.remaining, 2);
    });

    testWidgets('the only card keeps its own key while it flies', (
      tester,
    ) async {
      final controller = SwipeDeckController();
      expect(controller.leavingKey, isNull);
      await pumpFincy(
        tester,
        _deck(_Harness(), items: ['A'], controller: controller),
      );
      unawaited(controller.swipe(SwipeDirection.right));
      await tester.pump();
      expect(controller.shownOf(const ['A'], (i) => i), 'A');
      await tester.pumpAndSettle();
      // Still listed until the host drops it: it stays the one leaving.
      expect(controller.leavingKey, 'A');
    });

    testWidgets('a failed save puts the card back on show', (tester) async {
      final h = _Harness()..override = (i, d) async => throw StateError('boom');
      final controller = SwipeDeckController();
      final shown = <Object?>[];
      await pumpFincy(
        tester,
        Scaffold(
          body: SwipeDeck<String>(
            items: const ['A', 'B'],
            itemKey: (i) => i,
            cardBuilder: (_, i) => Text(i),
            onSwiped: h.onSwiped,
            leftLabel: 'L',
            rightLabel: 'R',
            controller: controller,
            onShownChanged: () => shown.add(
              controller.shownOf<String>(const ['A', 'B'], (i) => i),
            ),
          ),
        ),
      );
      unawaited(controller.swipe(SwipeDirection.right));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isA<StateError>());
      expect(shown, ['B', 'B', 'A']);
      expect(controller.leavingKey, isNull);
      expect(tester.getCenter(find.text('A')).dx, 195);
    });
  });

  group('a flight', () {
    testWidgets('from rest starts gently: on screen 4 frames, then leaves', (
      tester,
    ) async {
      final controller = SwipeDeckController();
      final h = _Harness();
      await pumpFincy(tester, _deck(h, controller: controller));
      unawaited(controller.swipe(SwipeDirection.right));
      await tester.pump();
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(tester.getCenter(find.text('A')).dx, lessThan(195 + 195));
      }
      var left = false;
      for (var i = 0; i < 60 && !left; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        left = tester.getCenter(find.text('A')).dx > 195 + 195;
      }
      expect(left, isTrue);
      await tester.pumpAndSettle();
      expect(h.swiped, [('A', SwipeDirection.right)]);
    });

    testWidgets('after a drag past the threshold it keeps the fast finish', (
      tester,
    ) async {
      final h = _Harness();
      await pumpFincy(tester, _deck(h));
      final g = await tester.startGesture(tester.getCenter(find.text('A')));
      await g.moveBy(const Offset(250, 0));
      await tester.pump();
      await g.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      // Let go at a stop: it eases up from the finger's speed, no jump.
      expect(tester.getCenter(find.text('A')).dx, greaterThan(195 + 250 + 20));
      await tester.pumpAndSettle();
    });

    testWidgets('the busy card takes no touches', (tester) async {
      final controller = SwipeDeckController();
      final h = _Harness();
      final done = Completer<void>();
      h.override = (i, d) => done.future;
      var taps = 0;
      await pumpFincy(
        tester,
        _deck(
          h,
          controller: controller,
          card: (context, i) => GestureDetector(
            onTap: () => taps++,
            child: Container(
              color: Colors.transparent,
              alignment: Alignment.center,
              child: Text(i),
            ),
          ),
        ),
      );
      await tester.tapAt(tester.getCenter(find.text('A')));
      expect(taps, 1);
      unawaited(controller.swipe(SwipeDirection.right));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      await tester.tapAt(tester.getCenter(find.text('A')));
      expect(taps, 1);
      done.complete();
      await tester.pumpAndSettle();
    });
  });

  group('smooth motion', () {
    const frame = Duration(milliseconds: 16);
    double x(WidgetTester tester) => tester.getCenter(find.text('A')).dx;

    /// A deck whose card builder counts its calls.
    Future<List<String>> counted(
      WidgetTester tester,
      _Harness h,
      SwipeDeckController controller,
    ) async {
      final builds = <String>[];
      await pumpFincy(
        tester,
        _deck(
          h,
          controller: controller,
          card: (context, i) {
            builds.add(i);
            return Container(alignment: Alignment.center, child: Text(i));
          },
        ),
      );
      return builds;
    }

    testWidgets('a drag builds no card while the finger moves', (tester) async {
      final builds = await counted(tester, _Harness(), SwipeDeckController());
      final before = builds.length;
      final g = await tester.startGesture(tester.getCenter(find.text('A')));
      for (var i = 0; i < 10; i++) {
        await g.moveBy(const Offset(12, 0));
        await tester.pump(frame);
      }
      expect(x(tester), greaterThan(195 + 100));
      expect(builds.length, before);
      await g.up();
      await tester.pumpAndSettle();
    });

    testWidgets('a flight builds no card between its first and last frame', (
      tester,
    ) async {
      final controller = SwipeDeckController();
      final builds = await counted(tester, _Harness(), controller);
      unawaited(controller.swipe(SwipeDirection.right));
      await tester.pump(); // the flight starts: the cards build once
      final started = builds.length;
      for (var i = 0; i < 25; i++) {
        await tester.pump(frame);
      }
      expect(x(tester), greaterThan(195 + 100)); // still flying
      expect(builds.length, started);
      await tester.pumpAndSettle();
    });

    testWidgets('a button flight moves forward in bounded steps', (
      tester,
    ) async {
      final controller = SwipeDeckController();
      await pumpFincy(tester, _deck(_Harness(), controller: controller));
      unawaited(controller.swipe(SwipeDirection.right));
      await tester.pump();
      var last = x(tester);
      var biggest = 0.0;
      for (var i = 0; i < 40 && find.text('A').evaluate().isNotEmpty; i++) {
        await tester.pump(frame);
        if (find.text('A').evaluate().isEmpty) break;
        final step = x(tester) - last;
        expect(step, greaterThanOrEqualTo(0));
        biggest = math.max(biggest, step);
        last = x(tester);
      }
      expect(biggest, lessThan(100));
      await tester.pumpAndSettle();
    });

    /// Drags A by [steps] (dp per frame), lets go, and returns how far A
    /// moves in the first frame after the release, in dp, positive to the
    /// right. The last steps are the release velocity.
    Future<double> springFirstFrame(
      WidgetTester tester,
      List<double> steps,
    ) async {
      await pumpFincy(tester, _deck(_Harness()));
      final g = await tester.startGesture(tester.getCenter(find.text('A')));
      var at = Duration.zero; // a drag needs timestamps to have a velocity
      for (final step in steps) {
        at += frame;
        await g.moveBy(Offset(step, 0), timeStamp: at);
        await tester.pump(frame);
      }
      await g.up();
      await tester.pump(); // the spring starts
      final before = x(tester);
      await tester.pump(frame);
      return x(tester) - before;
    }

    testWidgets('a let-go card carries its speed toward rest, no pause', (
      tester,
    ) async {
      // Out to about 72 dp, then back at about 500 dp/s.
      final moved = await springFirstFrame(tester, [
        ...List.filled(5, 24),
        ...List.filled(6, -8),
      ]);
      expect(moved, lessThan(-4)); // at least half of 500 dp/s * 16 ms
      await tester.pumpAndSettle();
      expect(x(tester), 195); // settles exactly at rest
    });

    testWidgets('let go past the threshold moving back: eases up, then goes', (
      tester,
    ) async {
      // Out to about 232 dp, then back at about 375 dp/s: a drag that still
      // counts as a swipe, with no speed to carry on from.
      final moved = await springFirstFrame(tester, [
        ...List.filled(5, 50),
        ...List.filled(3, -6),
      ]);
      expect(moved, inInclusiveRange(0, 12)); // from a stop: no jump
      await tester.pumpAndSettle();
      expect(find.text('A'), findsNothing);
    });

    testWidgets('a let-go card moving outward keeps going, then returns', (
      tester,
    ) async {
      // Out to about 96 dp at about 500 dp/s, under the fling speed.
      final moved = await springFirstFrame(tester, List.filled(12, 8));
      expect(moved, greaterThan(0)); // no pause, no sudden turn
      var farthest = x(tester);
      for (var i = 0; i < 40; i++) {
        await tester.pump(frame);
        farthest = math.max(farthest, x(tester));
      }
      expect(farthest, lessThan(195 + 96 + 30)); // a small excursion
      await tester.pumpAndSettle();
      expect(x(tester), 195);
    });

    /// Drags A by [steps] (dp per frame), lets go, and returns the card's
    /// offset from rest after the release and on each frame until it stops.
    Future<List<double>> springOffsets(
      WidgetTester tester,
      List<double> steps, {
      bool Function(String, SwipeDirection)? canSwipe,
    }) async {
      await pumpFincy(tester, _deck(_Harness(), canSwipe: canSwipe));
      final g = await tester.startGesture(tester.getCenter(find.text('A')));
      var at = Duration.zero;
      for (final step in steps) {
        at += frame;
        await g.moveBy(Offset(step, 0), timeStamp: at);
        await tester.pump(frame);
      }
      await g.up();
      await tester.pump();
      final offsets = [x(tester) - 195];
      for (var i = 0; i < 60; i++) {
        await tester.pump(frame);
        offsets.add(x(tester) - 195);
      }
      await tester.pumpAndSettle();
      return offsets;
    }

    for (final speed in [24.0, 40.0]) {
      testWidgets('a fast release toward rest ($speed dp per frame) never '
          'crosses rest', (tester) async {
        // Out to 80 dp, then back to about 30 dp at the speed (1500 dp/s and
        // more): an uncapped spring would swing about 20 dp past rest.
        final offsets = await springOffsets(tester, [
          ...List.filled(4, 20),
          -speed,
          -speed * .9,
        ]);
        expect(offsets.first, greaterThan(0));
        for (final dx in offsets) {
          expect(dx, greaterThanOrEqualTo(-.01)); // never the other side
        }
        expect(offsets.last, closeTo(0, .01));
      });
    }

    testWidgets('a blocked swipe springs back carrying the release speed', (
      tester,
    ) async {
      // Past the threshold, then back at about 375 dp/s, the right side
      // blocked: it must not start from a standstill.
      final offsets = await springOffsets(tester, [
        ...List.filled(5, 50),
        ...List.filled(3, -6),
      ], canSwipe: (_, dir) => dir == SwipeDirection.left);
      expect(offsets[1] - offsets[0], lessThan(-8)); // a standstill moves ~5
      expect(offsets.last, closeTo(0, .01));
    });

    testWidgets('a drag rebuilds no preview content, only its opacity', (
      tester,
    ) async {
      var rebuilds = 0;
      addTearDown(() => debugOnRebuildDirtyWidget = null);
      await pumpFincy(tester, _deck(_Harness()));
      final g = await tester.startGesture(tester.getCenter(find.text('A')));
      await g.moveBy(const Offset(10, 0)); // past the touch slop
      await tester.pump(frame);
      debugOnRebuildDirtyWidget = (e, _) {
        final w = e.widget;
        // The preview labels are only in the previews.
        if (w is Text && (w.data == 'Club' || w.data == 'Keep separate')) {
          rebuilds++;
        }
      };
      for (var i = 0; i < 10; i++) {
        await g.moveBy(const Offset(12, 0));
        await tester.pump(frame);
      }
      debugOnRebuildDirtyWidget = null;
      expect(rebuilds, 0);
      expect(_scale(tester, _previewRight), 1);
      await g.moveBy(const Offset(100, 0)); // past the threshold: locks
      await tester.pump(frame);
      expect(_scale(tester, _previewRight), SwipeTokens.lockScale);
      await g.up();
      await tester.pumpAndSettle();
    });

    /// The card's x after each of the first frames of a flight that follows
    /// a release at [velocity] past the threshold; element 0 is the release.
    Future<List<double>> flightXs(WidgetTester tester, double velocity) async {
      await pumpFincy(tester, _deck(_Harness()));
      await tester.fling(find.text('A'), const Offset(200, 0), velocity);
      await tester.pump(); // the flight starts
      final xs = [x(tester)];
      for (var i = 0; i < 40 && find.text('A').evaluate().isNotEmpty; i++) {
        await tester.pump(frame);
        if (find.text('A').evaluate().isNotEmpty) xs.add(x(tester));
      }
      await tester.pumpAndSettle();
      return xs;
    }

    for (final velocity in [200.0, 800.0, 3000.0, 6000.0]) {
      testWidgets('a flight starts at the release speed ($velocity dp/s)', (
        tester,
      ) async {
        final xs = await flightXs(tester, velocity);
        final steps = [for (var i = 1; i < xs.length; i++) xs[i] - xs[i - 1]];
        // The first frame covers about what the finger would: no stall, no
        // jump. (A slow release speeds up over the frame, so it covers a
        // little more.)
        final finger = velocity * frame.inMicroseconds / 1e6;
        expect(
          steps.first,
          closeTo(finger, finger * (velocity < 600 ? .4 : .15)),
        );
        // No speed-up above 1.5x from one frame to the next, at the start.
        for (var i = 1; i < 3; i++) {
          expect(steps[i], lessThanOrEqualTo(steps[i - 1] * 1.5));
        }
        // Forward all the way off screen.
        for (final step in steps) {
          expect(step, greaterThanOrEqualTo(0));
        }
      });
    }

    /// Frames until A has left, after a fling of [velocity] from a short drag.
    Future<int> framesToLeave(WidgetTester tester, double velocity) async {
      await pumpFincy(tester, _deck(_Harness()));
      await tester.fling(find.text('A'), const Offset(100, 0), velocity);
      var frames = 0;
      while (find.text('A').evaluate().isNotEmpty && frames < 100) {
        await tester.pump(frame);
        frames++;
      }
      return frames;
    }

    // The flight lasts about 2 * distance / speed (the card slows down from
    // the release speed), kept between 120 ms and 480 ms.
    for (final (velocity, ms) in [
      (3000.0, 300),
      (6000.0, 150),
      (40000.0, 120), // the least
      (800.0, 480), // the most
    ]) {
      testWidgets('a $velocity dp/s fling flies for about $ms ms', (
        tester,
      ) async {
        expect(await framesToLeave(tester, velocity) * 16, closeTo(ms, 45));
        await tester.pumpAndSettle();
      });
    }

    testWidgets('a card changed while it is dragged shows the change', (
      tester,
    ) async {
      final items = ValueNotifier([
        const _Item('a', 'A1'),
        const _Item('b', 'B1'),
      ]);
      addTearDown(items.dispose);
      await pumpFincy(tester, _dataDeck(items));
      final g = await tester.startGesture(tester.getCenter(find.text('A1')));
      await g.moveBy(const Offset(60, 0));
      await tester.pump(frame);
      items.value = [const _Item('a', 'A2'), const _Item('b', 'B2')];
      await tester.pump(frame);
      expect(find.text('A2'), findsOneWidget); // the top card
      expect(find.text('B2'), findsOneWidget); // the card behind it
      expect(find.text('A1'), findsNothing);
      expect(find.text('B1'), findsNothing);
      await g.up();
      await tester.pumpAndSettle();
    });

    testWidgets('a card changed while it flies shows the change', (
      tester,
    ) async {
      final controller = SwipeDeckController();
      final items = ValueNotifier([
        const _Item('a', 'A1'),
        const _Item('b', 'B1'),
      ]);
      addTearDown(items.dispose);
      await pumpFincy(tester, _dataDeck(items, controller: controller));
      unawaited(controller.swipe(SwipeDirection.right));
      await tester.pump();
      for (var i = 0; i < 5; i++) {
        await tester.pump(frame);
      }
      items.value = [const _Item('a', 'A2'), const _Item('b', 'B2')];
      await tester.pump(frame);
      expect(find.text('A2'), findsOneWidget);
      expect(find.text('B2'), findsOneWidget);
      await tester.pumpAndSettle();
    });
  });

  group('the hint row', () {
    double cardHeight(WidgetTester tester) => tester
        .getSize(
          find.ancestor(of: find.text('A'), matching: find.byType(Container)),
        )
        .height;

    testWidgets('a deck that fills its space always keeps the row', (
      tester,
    ) async {
      await pumpFincy(
        tester,
        _deck(
          _Harness(),
          canSwipe: (i, d) => false,
          blockedHint: (i, d) => 'Pick 2 or more',
        ),
      );
      final rest = cardHeight(tester);
      expect(rest, tester.getSize(find.byType(SwipeDeck<String>)).height - 48);
      await _dragBy(tester, 300);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Pick 2 or more'), findsOneWidget);
      // The hint takes the row that was there: the cards never resize.
      expect(cardHeight(tester), rest);
      await tester.pumpAndSettle(SwipeTokens.hintHold);
    });

    testWidgets('with onHintChanged the row is there only while a hint shows', (
      tester,
    ) async {
      final changes = <bool>[];
      await pumpFincy(
        tester,
        _deck(
          _Harness(),
          canSwipe: (i, d) => false,
          blockedHint: (i, d) => 'Pick 2 or more',
          onHintChanged: changes.add,
        ),
      );
      final deck = tester.getSize(find.byType(SwipeDeck<String>)).height;
      // No empty row under the cards.
      expect(cardHeight(tester), deck);
      await _dragBy(tester, 300);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Pick 2 or more'), findsOneWidget);
      expect(changes, [true]);
      expect(cardHeight(tester), deck - 48);
      // A second blocked swipe while it shows reports nothing new.
      await _dragBy(tester, 300);
      await tester.pump(const Duration(milliseconds: 100));
      expect(changes, [true]);
      await tester.pump(SwipeTokens.hintHold);
      await tester.pumpAndSettle();
      expect(find.text('Pick 2 or more'), findsNothing);
      expect(changes, [true, false]);
      expect(cardHeight(tester), deck);
    });

    testWidgets('a deck that goes while its hint shows reports it gone', (
      tester,
    ) async {
      final changes = <bool>[];
      Widget host(bool deck) => deck
          ? _deck(
              _Harness(),
              canSwipe: (i, d) => false,
              blockedHint: (i, d) => 'Pick 2 or more',
              onHintChanged: changes.add,
            )
          : const SizedBox.shrink();
      await pumpFincy(tester, host(true));
      await _dragBy(tester, 300);
      expect(changes, [true]);
      await pumpFincy(tester, host(false), settle: false);
      // After the frame that disposed it (the tree is locked meanwhile).
      await tester.pump();
      expect(changes, [true, false]);
    });
  });
}
