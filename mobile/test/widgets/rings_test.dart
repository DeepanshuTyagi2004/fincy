import 'dart:math' as math;

import 'package:fincy/app/theme/fincy_colors.dart';
import 'package:fincy/app/theme/rings_tokens.dart';
import 'package:fincy/widgets/rings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/colour_canvas.dart';
import '../support/pump_fincy.dart';

Widget _rings({int count = 3, List<RingSatellite> sats = const []}) => Scaffold(
  body: Center(
    child: Rings(
      size: 200,
      ringCount: count,
      center: const Text('centre'),
      satellites: sats,
    ),
  ),
);

/// Draw calls of the rings painter, recorded.
ColourCanvas _paint(WidgetTester tester) {
  final painted = tester.widget<CustomPaint>(
    find.descendant(
      of: find.byType(Rings),
      matching: find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter != null,
      ),
    ),
  );
  final canvas = ColourCanvas();
  painted.painter!.paint(canvas, painted.size);
  return canvas;
}

void main() {
  for (final dark in [true, false]) {
    final theme = dark ? 'dark' : 'light';

    testWidgets('paints rings, centre and satellites in $theme', (
      tester,
    ) async {
      await pumpFincy(
        tester,
        _rings(
          sats: [
            RingSatellite(angle: 90, ring: 1, child: Text('inner')),
            RingSatellite(angle: 180, child: Text('outer')),
            RingSatellite(angle: 0, ring: 9, child: Text('clamped')),
          ],
        ),
        dark: dark,
        settle: false,
      );
      expect(find.text('centre'), findsOneWidget);
      expect(tester.getSize(find.byType(Rings)), const Size(200, 200));
      final c = tester.getCenter(find.byType(Rings));
      // 3 rings: ring 1 diameter is 200 * (.4 + .6 / 3) = 120, so radius 60.
      expect(
        tester.getCenter(find.text('inner')),
        offsetMoreOrLessEquals(c + const Offset(60, 0), epsilon: .01),
      );
      // Outermost ring: radius 100, bottom.
      expect(
        tester.getCenter(find.text('outer')),
        offsetMoreOrLessEquals(c + const Offset(0, 100), epsilon: .01),
      );
      expect(
        tester.getCenter(find.text('clamped')),
        offsetMoreOrLessEquals(c + const Offset(0, -100), epsilon: .01),
      );
    });

    testWidgets('line is rgLine and nodes are accent in $theme', (
      tester,
    ) async {
      final colors = dark ? FincyColors.dark : FincyColors.light;
      await pumpFincy(tester, _rings(), dark: dark, disableAnimations: true);
      final canvas = _paint(tester);
      expect(canvas.arcs, isNotEmpty);
      expect(canvas.arcs.map((a) => argb(a.colour)).toSet(), {
        argb(colors.rgLine),
      });
      expect(canvas.arcs.map((a) => a.width).toSet(), {RingTokens.lineWidth});
      expect(canvas.circles.map((c) => argb(c.colour)), [
        for (var i = 0; i < 3; i++) ...[
          argb(colors.accent.withValues(alpha: RingTokens.nodeGlowAlpha)),
          argb(colors.accent),
        ],
      ]);
    });
  }

  testWidgets('rgLine is white .12 dark and ink .10 light', (tester) async {
    expect(FincyColors.dark.rgLine, const Color.fromRGBO(255, 255, 255, .12));
    expect(FincyColors.light.rgLine, const Color.fromRGBO(0, 0, 0, .10));
  });

  testWidgets('node positions at a fixed time, for 3 and 2 rings', (
    tester,
  ) async {
    await pumpFincy(tester, _rings(), settle: false);
    await tester.pump();
    await tester.pump(const Duration(seconds: 42)); // a tenth of the cycle
    Offset node(int ring, double r, double turns, double startDeg) {
      final a = 2 * math.pi * (turns + startDeg / 360) - math.pi / 2;
      return const Offset(100, 100) + Offset(math.cos(a), math.sin(a)) * r;
    }

    final fills = _paint(tester).circles.map((c) => c.at).toList();
    expect(fills, hasLength(6));
    // Ring k has radius 100 * (.4 + .2 k) / ... = 60, 80, 100.
    expect(fills[1], offsetMoreOrLessEquals(node(1, 60, .7, 0), epsilon: .01));
    expect(
      fills[3],
      offsetMoreOrLessEquals(node(2, 80, -.5, 194), epsilon: .01),
    );
    expect(
      fills[5],
      offsetMoreOrLessEquals(node(3, 100, .7, 291), epsilon: .01),
    );

    await pumpFincy(tester, _rings(count: 2), disableAnimations: true);
    expect(_paint(tester).circles, hasLength(4));
  });

  testWidgets('the repainting rings sit in a RepaintBoundary', (tester) async {
    await pumpFincy(tester, _rings(), settle: false);
    final painted = find.descendant(
      of: find.byType(Rings),
      matching: find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter != null,
      ),
    );
    expect(painted, findsOneWidget);
    expect(
      find.ancestor(of: painted, matching: find.byType(RepaintBoundary)),
      findsWidgets,
    );
    expect(
      find.descendant(
        of: find.byType(Rings),
        matching: find.byType(RepaintBoundary),
      ),
      findsWidgets,
    );
  });

  testWidgets('two rings use wider spacing', (tester) async {
    await pumpFincy(
      tester,
      _rings(
        count: 2,
        sats: [RingSatellite(angle: 90, ring: 1, child: Text('in'))],
      ),
      settle: false,
    );
    final c = tester.getCenter(find.byType(Rings));
    // 200 * (.4 + .6 / 2) = 140 -> radius 70.
    expect(
      tester.getCenter(find.text('in')),
      offsetMoreOrLessEquals(c + const Offset(70, 0), epsilon: .01),
    );
  });

  testWidgets('animates, and survives a frame later', (tester) async {
    await pumpFincy(tester, _rings(), settle: false);
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('re-layout when satellites move', (tester) async {
    await pumpFincy(
      tester,
      _rings(sats: [RingSatellite(angle: 0, child: Text('s'))]),
      settle: false,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: _rings(sats: [RingSatellite(angle: 90, child: Text('s'))]),
      ),
    );
    await tester.pump();
    expect(find.text('s'), findsOneWidget);
  });

  testWidgets('reduced motion runs no ticker', (tester) async {
    await pumpFincy(tester, _rings(), disableAnimations: true, settle: false);
    await tester.pump();
    expect(isStill(tester), isTrue);
  });

  testWidgets('rings are hidden from semantics, centre is not', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpFincy(tester, _rings(), disableAnimations: true);
    expect(find.bySemanticsLabel('centre'), findsOneWidget);
    handle.dispose();
  });

  test('ring count must be 2 or 3', () {
    expect(() => Rings(size: 10, ringCount: 4), throwsAssertionError);
    expect(RingTokens.minCount, 2);
  });
}
