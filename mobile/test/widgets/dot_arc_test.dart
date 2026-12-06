import 'dart:math' as math;

import 'package:fincy/app/theme/fincy_colors.dart';
import 'package:fincy/app/theme/rings_tokens.dart';
import 'package:fincy/widgets/dot_arc.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/colour_canvas.dart';
import '../support/pump_fincy.dart';

/// Colours of the dots [DotArc] paints, in order, and their centres.
List<(Color, Offset)> _dots(WidgetTester tester) {
  final paint = tester.widget<CustomPaint>(
    find.descendant(
      of: find.byType(DotArc),
      matching: find.byType(CustomPaint),
    ),
  );
  final canvas = ColourCanvas();
  paint.painter!.paint(canvas, paint.size);
  return [for (final c in canvas.circles) (c.colour, c.at)];
}

Future<List<(Color, Offset)>> _arc(
  WidgetTester tester, {
  required int total,
  required int lit,
  int teal = 0,
  double radius = 40,
  bool dark = true,
}) async {
  await pumpFincy(
    tester,
    Scaffold(
      body: DotArc(total: total, lit: lit, teal: teal, radius: radius),
    ),
    dark: dark,
  );
  return _dots(tester);
}

void main() {
  for (final dark in [true, false]) {
    final c = dark ? FincyColors.dark : FincyColors.light;

    testWidgets('lit, teal and off dots take their tokens (dark: $dark)', (
      tester,
    ) async {
      final dots = await _arc(tester, total: 6, lit: 4, teal: 2, dark: dark);
      expect(dots.map((d) => argb(d.$1)), [
        argb(c.accent),
        argb(c.accent),
        argb(c.dmOn),
        argb(c.dmOn),
        argb(c.dmOff),
        argb(c.dmOff),
      ]);
      expect(tester.getSize(find.byType(DotArc)), const Size(90, 90));
    });
  }

  testWidgets('dots sit on the circle, first at the top, clockwise', (
    tester,
  ) async {
    final dots = await _arc(tester, total: 4, lit: 4);
    const mid = 45.0;
    final at = dots.map((d) => d.$2).toList();
    expect(at[0], offsetMoreOrLessEquals(const Offset(mid, mid - 40)));
    expect(at[1], offsetMoreOrLessEquals(const Offset(mid + 40, mid)));
    expect(at[2], offsetMoreOrLessEquals(const Offset(mid, mid + 40)));
    expect(at[3], offsetMoreOrLessEquals(const Offset(mid - 40, mid)));
  });

  testWidgets('lit above total lights every dot', (tester) async {
    final c = FincyColors.dark;
    final dots = await _arc(tester, total: 3, lit: 9);
    expect(dots.map((d) => argb(d.$1)), [
      argb(c.dmOn),
      argb(c.dmOn),
      argb(c.dmOn),
    ]);
  });

  testWidgets('total 0 paints nothing', (tester) async {
    expect(await _arc(tester, total: 0, lit: 2), isEmpty);
  });

  testWidgets('negative lit leaves every dot off', (tester) async {
    final c = FincyColors.dark;
    final dots = await _arc(tester, total: 3, lit: -2, teal: 2);
    expect(dots.map((d) => argb(d.$1)), [
      argb(c.dmOff),
      argb(c.dmOff),
      argb(c.dmOff),
    ]);
  });

  testWidgets('teal above lit stays within the lit dots', (tester) async {
    final c = FincyColors.dark;
    final dots = await _arc(tester, total: 4, lit: 1, teal: 3);
    expect(dots.map((d) => argb(d.$1)), [
      argb(c.accent),
      argb(c.dmOff),
      argb(c.dmOff),
      argb(c.dmOff),
    ]);
  });

  testWidgets('defaults to radius 60 and no teal; hidden from semantics', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpFincy(
      tester,
      const Scaffold(body: Center(child: DotArc(total: 5, lit: 2))),
    );
    expect(tester.getSize(find.byType(DotArc)), const Size(130, 130));
    expect(find.byType(ExcludeSemantics), findsWidgets);
    expect(argb(_dots(tester).first.$1), argb(FincyColors.dark.dmOn));
    expect(DotArcTokens.dotRadius, 2.5);
    handle.dispose();
  });

  testWidgets('repaints when its values change', (tester) async {
    Future<Set<int>> colours(int lit, int teal) async => (await _arc(
      tester,
      total: 6,
      lit: lit,
      teal: teal,
    )).map((d) => argb(d.$1)).toSet();
    expect(await colours(2, 0), {
      argb(FincyColors.dark.dmOn),
      argb(FincyColors.dark.dmOff),
    });
    expect(await colours(6, 0), {argb(FincyColors.dark.dmOn)});
    expect(await colours(6, 6), {argb(FincyColors.dark.accent)});
    final big = await _arc(tester, total: 6, lit: 6, teal: 6, radius: 50);
    expect(big.first.$2.dy, closeTo(55 - 50, .001));
    final light = await _arc(
      tester,
      total: 6,
      lit: 6,
      teal: 6,
      radius: 50,
      dark: false,
    );
    expect(argb(light.first.$1), argb(FincyColors.light.accent));
    expect(math.pi, greaterThan(3));
  });
}
