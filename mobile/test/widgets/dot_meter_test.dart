import 'package:fincy/app/theme/fincy_colors.dart';
import 'package:fincy/widgets/dot_meter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/colour_canvas.dart';
import '../support/pump_fincy.dart';

CustomPainter _painter(WidgetTester tester) => tester
    .widget<CustomPaint>(
      find.descendant(
        of: find.byType(DotMeter),
        matching: find.byType(CustomPaint),
      ),
    )
    .painter!;

void main() {
  testWidgets('lit dots, then the soft tint, then off', (tester) async {
    final c = FincyColors.dark;
    await pumpFincy(
      tester,
      const Scaffold(body: DotMeter(lit: 2, soft: 4, total: 6)),
    );
    final canvas = ColourCanvas();
    _painter(tester).paint(canvas, const Size(100, 8));
    expect(
      [for (final d in canvas.circles) argb(d.colour)],
      [
        for (final x in [
          c.accent,
          c.accent,
          c.accentSoft,
          c.accentSoft,
          c.dmOff,
          c.dmOff,
        ])
          argb(x),
      ],
    );
  });

  testWidgets('repaints when a value changes', (tester) async {
    await pumpFincy(tester, const Scaffold(body: DotMeter(lit: 1, total: 4)));
    final first = _painter(tester);
    await pumpFincy(tester, const Scaffold(body: DotMeter(lit: 2, total: 4)));
    final second = _painter(tester);
    expect(second.shouldRepaint(first), isTrue);
    expect(second.shouldRepaint(second), isFalse);
  });
}
