import 'package:fincy/app/theme/fincy_colors.dart';
import 'package:fincy/widgets/glass_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

Widget _panel(GlassKind kind) => Scaffold(
  body: Center(
    child: GlassPanel(
      kind: kind,
      padding: const EdgeInsets.all(16),
      child: const Text('Glass'),
    ),
  ),
);

void main() {
  for (final dark in [true, false]) {
    final theme = dark ? 'dark' : 'light';

    testWidgets('blur panel filters its backdrop in $theme', (tester) async {
      await pumpFincy(tester, _panel(GlassKind.blur), dark: dark);
      expect(find.byType(BackdropFilter), findsOneWidget);
      expect(find.text('Glass'), findsOneWidget);
      final fill = tester
          .widgetList<DecoratedBox>(find.byType(DecoratedBox))
          .map((d) => d.decoration)
          .whereType<BoxDecoration>()
          .map((d) => d.color)
          .whereType<Color>();
      final glass = (dark ? FincyColors.dark : FincyColors.light).glass;
      expect(fill, contains(glass));
    });

    testWidgets('solid panel has no blur in $theme', (tester) async {
      await pumpFincy(tester, _panel(GlassKind.solid), dark: dark);
      expect(find.byType(BackdropFilter), findsNothing);
      expect(find.text('Glass'), findsOneWidget);
    });
  }

  testWidgets('a custom fill replaces the default', (tester) async {
    const tint = Color(0xFF123456);
    await pumpFincy(
      tester,
      const Scaffold(
        body: Center(
          child: GlassPanel(fill: tint, child: Text('Tinted')),
        ),
      ),
    );
    final fills = tester
        .widgetList<DecoratedBox>(find.byType(DecoratedBox))
        .map((d) => d.decoration)
        .whereType<BoxDecoration>()
        .map((d) => d.color);
    expect(fills, contains(tint));
  });

  testWidgets('fits 320 x 568 at text scale 2.0 with a notch', (tester) async {
    await pumpFincy(
      tester,
      Scaffold(
        body: SingleChildScrollView(
          child: GlassPanel(
            padding: const EdgeInsets.all(16),
            child: const Text(
              'A long line of text that wraps at large text sizes',
            ),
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
