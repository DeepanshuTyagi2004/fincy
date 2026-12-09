import 'dart:async';

import 'package:fincy/app/theme/swipe_tokens.dart';
import 'package:fincy/widgets/swipe_deck.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

const _stampRight = ValueKey('swipeDeckStampRight');
const _stampLeft = ValueKey('swipeDeckStampLeft');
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
  SwipeDeckController? controller,
  String left = 'Keep separate',
  String right = 'Club',
  Widget Function(BuildContext)? onEmpty,
  Widget Function(BuildContext, String)? card,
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
      onEmpty: onEmpty,
      controller: controller,
    ),
  );
}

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

  testWidgets('stamps: hidden at rest, only the dragged side shows', (
    tester,
  ) async {
    final h = _Harness();
    await pumpFincy(tester, _deck(h));
    expect(_opacity(tester, _stampRight), 0);
    expect(_opacity(tester, _stampLeft), 0);

    final g = await tester.startGesture(tester.getCenter(find.text('A')));
    await g.moveBy(const Offset(100, 0));
    await tester.pump();
    expect(_opacity(tester, _stampRight), greaterThan(0));
    expect(_opacity(tester, _stampLeft), 0);
    expect(find.text('Club'), findsWidgets);

    await g.moveBy(const Offset(-200, 0));
    await tester.pump();
    expect(_opacity(tester, _stampLeft), greaterThan(0));
    expect(_opacity(tester, _stampRight), 0);
    await g.up();
    await tester.pumpAndSettle();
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
    final dim = _opacity(tester, _stampRight);
    expect(dim, greaterThan(0));
    expect(dim, lessThanOrEqualTo(SwipeTokens.stampBlocked));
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

  testWidgets('reduced motion: no tilt, instant swipe, stamps still show', (
    tester,
  ) async {
    final h = _Harness();
    await pumpFincy(tester, _deck(h), disableAnimations: true);
    var g = await tester.startGesture(tester.getCenter(find.text('A')));
    await g.moveBy(const Offset(100, 0));
    await tester.pump();
    expect(_tiltSin(tester), 0);
    expect(_opacity(tester, _stampRight), greaterThan(0));
    await g.up();
    await tester.pump();
    expect(h.swiped, isEmpty);
    expect(tester.getCenter(find.text('A')).dx, 195);

    g = await tester.startGesture(tester.getCenter(find.text('A')));
    await g.moveBy(const Offset(300, 0));
    await g.up();
    await tester.pump();
    await tester.pump();
    expect(h.swiped, [('A', SwipeDirection.right)]);
    expect(tester.getCenter(find.text('B')).dx, 195);
  });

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

  testWidgets('320 dp at text scale 2.0 shows long stamps without overflow', (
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
    await g.up();
    await tester.pumpAndSettle();
    expect(find.text('Pick two or more payments first'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
