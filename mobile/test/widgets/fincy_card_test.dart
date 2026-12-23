import 'package:fincy/app/theme/fincy_colors.dart';
import 'package:fincy/app/theme/tokens.dart';
import 'package:fincy/widgets/fincy_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

Widget _card({bool selected = false, VoidCallback? onTap}) => Scaffold(
  body: Center(
    child: FincyCard(
      selected: selected,
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: const SizedBox(width: 200, height: 80, child: Text('Card')),
    ),
  ),
);

BoxDecoration _outer(WidgetTester tester) =>
    tester
            .widget<DecoratedBox>(
              find
                  .ancestor(
                    of: find.byType(CustomPaint),
                    matching: find.byType(DecoratedBox),
                  )
                  .first,
            )
            .decoration
        as BoxDecoration;

void main() {
  for (final dark in [true, false]) {
    final theme = dark ? 'dark' : 'light';
    final colors = dark ? FincyColors.dark : FincyColors.light;

    testWidgets('card is the lit gradient with a ring and no blur in $theme', (
      tester,
    ) async {
      await pumpFincy(tester, _card(), dark: dark);
      expect(find.byType(BackdropFilter), findsNothing);
      expect(find.text('Card'), findsOneWidget);
      final box = _outer(tester);
      expect((box.gradient! as LinearGradient).colors, [
        colors.litCard.top,
        colors.litCard.bottom,
      ]);
      expect((box.border! as Border).top.color, colors.litCard.ring);
      expect(box.boxShadow, isEmpty);
      final edge = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((p) => p.foregroundPainter)
          .whereType<LitEdgePainter>()
          .single;
      expect(edge.color, colors.litCard.edge);
    });

    testWidgets('selected card has an ink ring and no glow in $theme', (
      tester,
    ) async {
      await pumpFincy(tester, _card(selected: true), dark: dark);
      final box = _outer(tester);
      expect((box.border! as Border).top.color, colors.text);
      expect(box.boxShadow, isEmpty);
      expect(
        tester
            .widgetList<DecoratedBox>(find.byType(DecoratedBox))
            .map((d) => d.decoration)
            .whereType<BoxDecoration>()
            .map((d) => d.gradient)
            .whereType<RadialGradient>(),
        isEmpty,
      );
    });

    testWidgets('a style with a tint and glow still draws them in $theme', (
      tester,
    ) async {
      const tint = Color(0x22FFFFFF);
      const glow = BoxShadow(blurRadius: 4);
      await pumpFincy(
        tester,
        const Scaffold(
          body: FincyCard(
            style: LitStyle(
              top: tint,
              bottom: tint,
              ring: tint,
              edge: tint,
              tint: tint,
              glow: glow,
            ),
            child: SizedBox(width: 200, height: 80),
          ),
        ),
        dark: dark,
      );
      expect(_outer(tester).boxShadow, [glow]);
      final radial = tester
          .widgetList<DecoratedBox>(find.byType(DecoratedBox))
          .map((d) => d.decoration)
          .whereType<BoxDecoration>()
          .map((d) => d.gradient)
          .whereType<RadialGradient>()
          .single;
      expect(radial.colors.first, tint);
      // The tint is an ellipse over the card's width, centred on its top.
      final matrix = radial.transform!.transform(
        const Rect.fromLTWH(0, 0, 200, 100),
      );
      expect(matrix!.getRow(0)[0], closeTo(2.4, 1e-9));
      expect(matrix.getRow(1)[1], closeTo(1.4, 1e-9));
    });
  }

  testWidgets('a flat-bottomed card squares its bottom corners', (
    tester,
  ) async {
    await pumpFincy(
      tester,
      const Scaffold(
        body: FincyCard(flatBottom: true, child: SizedBox(height: 40)),
      ),
    );
    final shape = _outer(tester).borderRadius! as BorderRadius;
    expect(shape.bottomLeft, Radius.zero);
    expect(shape.topLeft, const Radius.circular(Radii.card));
  });

  testWidgets('a tappable card reports taps', (tester) async {
    var taps = 0;
    await pumpFincy(tester, _card(onTap: () => taps++));
    await tester.tap(find.text('Card'));
    expect(taps, 1);
    expect(find.byType(InkWell), findsOneWidget);
  });

  testWidgets('a custom style replaces the card colours', (tester) async {
    final button = FincyColors.dark.litButton;
    await pumpFincy(
      tester,
      Scaffold(
        body: Center(
          child: FincyCard(style: button, child: const Text('Lit')),
        ),
      ),
    );
    expect((_outer(tester).gradient! as LinearGradient).colors, [
      button.top,
      button.bottom,
    ]);
  });

  test('the edge painter repaints only when it changes', () {
    const round = BorderRadius.all(Radius.circular(18));
    const a = LitEdgePainter(color: Color(0xFF000000), shape: round);
    expect(a.shouldRepaint(a), isFalse);
    expect(
      a.shouldRepaint(
        const LitEdgePainter(color: Color(0xFF000001), shape: round),
      ),
      isTrue,
    );
    expect(
      a.shouldRepaint(
        const LitEdgePainter(
          color: Color(0xFF000000),
          shape: BorderRadius.zero,
        ),
      ),
      isTrue,
    );
  });

  test('lit styles blend', () {
    final mid = LitStyle.lerp(
      FincyColors.dark.litSelected,
      FincyColors.light.litSelected,
      .5,
    );
    expect(
      mid.top,
      Color.lerp(
        FincyColors.dark.litSelected.top,
        FincyColors.light.litSelected.top,
        .5,
      ),
    );
    expect(mid.glow, isNull);
    final glowing = LitStyle.lerp(
      const LitStyle(
        top: Color(0xFF000000),
        bottom: Color(0xFF000000),
        ring: Color(0xFF000000),
        edge: Color(0xFF000000),
        glow: BoxShadow(blurRadius: 4),
      ),
      FincyColors.light.litSelected,
      .5,
    );
    expect(glowing.glow!.blurRadius, 2);
  });

  testWidgets('fits 320 x 568 at text scale 2.0 with a notch', (tester) async {
    await pumpFincy(
      tester,
      const Scaffold(
        body: SingleChildScrollView(
          child: FincyCard(
            padding: EdgeInsets.all(16),
            child: Text('A long line of text that wraps at large text sizes'),
          ),
        ),
      ),
      textScale: 2,
      size: smallPhone,
      padding: notch,
    );
    expect(tester.takeException(), isNull);
  });
}
