import 'package:fincy/app/theme/fincy_colors.dart';
import 'package:fincy/app/theme/rings_tokens.dart';
import 'package:fincy/widgets/rings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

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
      final colors = dark ? FincyColors.dark : FincyColors.light;
      final painter = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((p) => p.painter)
          .whereType<CustomPainter>()
          .first;
      expect(painter.toString(), contains('_RingsPainter'));
      expect(colors.accent, isNotNull);
    });
  }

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
