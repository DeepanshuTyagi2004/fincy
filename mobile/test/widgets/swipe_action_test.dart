import 'package:fincy/app/theme/fincy_colors.dart';
import 'package:fincy/widgets/swipe_action.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

void main() {
  testWidgets('the revealed panel is a flat block in the action colour', (
    tester,
  ) async {
    const ring = Color(0xFFFF0000);
    await pumpFincy(
      tester,
      Scaffold(
        body: SwipeAction(
          enabled: true,
          onTrigger: () {},
          icon: Icons.delete_outline_rounded,
          label: 'Delete',
          color: ring,
          child: const SizedBox(height: 72, child: Text('Row')),
        ),
      ),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Row')),
    );
    await gesture.moveBy(const Offset(-60, 0));
    await gesture.moveBy(const Offset(-40, 0));
    await tester.pump();
    final block = tester.widget<ColoredBox>(
      find
          .ancestor(of: find.text('Delete'), matching: find.byType(ColoredBox))
          .first,
    );
    expect(block.color, FincyColors.dark.press);
    // The panel ends at the row's right edge and is as tall as the row.
    expect(
      tester.getCenter(find.text('Delete')).dy,
      greaterThan(tester.getCenter(find.byType(Icon)).dy),
    );
    expect(tester.widget<Text>(find.text('Delete')).style!.color, ring);
    expect(tester.widget<Icon>(find.byType(Icon)).color, ring);
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('a centred child stays centred: the wrapper keeps the width', (
    tester,
  ) async {
    await pumpFincy(
      tester,
      Scaffold(
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SwipeAction(
              enabled: true,
              onTrigger: () {},
              icon: Icons.call_split_rounded,
              label: 'Split',
              color: const Color(0xFF00FF00),
              child: const Column(children: [Text('Hero')]),
            ),
          ],
        ),
      ),
    );
    final screen = tester.getSize(find.byType(Scaffold));
    expect(
      tester.getCenter(find.text('Hero')).dx,
      closeTo(screen.width / 2, 1),
    );
  });

  testWidgets('a short swipe let go springs back and leaves nothing showing', (
    tester,
  ) async {
    var triggered = false;
    await pumpFincy(
      tester,
      Scaffold(
        body: SwipeAction(
          enabled: true,
          onTrigger: () => triggered = true,
          icon: Icons.call_split_rounded,
          label: 'Split',
          color: const Color(0xFF00FF00),
          child: const SizedBox(height: 72, child: Text('Row')),
        ),
      ),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Row')),
    );
    await gesture.moveBy(const Offset(-30, 0));
    await gesture.moveBy(const Offset(-30, 0));
    await tester.pump();
    // Mid-swipe the label is faded in proportion to the drag.
    final mid = tester.widget<Opacity>(
      find.ancestor(of: find.text('Split'), matching: find.byType(Opacity)),
    );
    expect(mid.opacity, greaterThan(0));
    expect(mid.opacity, lessThan(1));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(triggered, isFalse);
    expect(find.text('Split'), findsNothing);
    expect(tester.getTopLeft(find.text('Row')).dx, 0);
  });

  Widget row({bool enabled = true, VoidCallback? onTrigger}) => Scaffold(
    body: SwipeAction(
      enabled: enabled,
      onTrigger: onTrigger ?? () {},
      icon: Icons.call_split_rounded,
      label: 'Split',
      color: const Color(0xFF00FF00),
      child: const SizedBox(height: 72, child: Text('Row')),
    ),
  );

  testWidgets('a swipe cancelled past the commit point triggers nothing', (
    tester,
  ) async {
    var triggered = false;
    await pumpFincy(tester, row(onTrigger: () => triggered = true));
    final g = await tester.startGesture(tester.getCenter(find.text('Row')));
    await g.moveBy(const Offset(-60, 0));
    await g.moveBy(const Offset(-200, 0));
    await tester.pump();
    expect(find.text('Split'), findsOneWidget);
    await g.cancel();
    await tester.pumpAndSettle();
    expect(triggered, isFalse);
    expect(find.text('Split'), findsNothing);
    expect(tester.getTopLeft(find.text('Row')).dx, 0);
  });

  testWidgets('a row switched off mid-swipe is back at rest', (tester) async {
    await pumpFincy(tester, row());
    final g = await tester.startGesture(tester.getCenter(find.text('Row')));
    await g.moveBy(const Offset(-60, 0));
    await g.moveBy(const Offset(-30, 0));
    await tester.pump();
    expect(find.text('Split'), findsOneWidget);
    await pumpFincy(tester, row(enabled: false));
    await g.up();
    await pumpFincy(tester, row());
    expect(find.text('Split'), findsNothing);
    expect(tester.getTopLeft(find.text('Row')).dx, 0);
  });

  testWidgets('the panel fits a short row at 2.0 text on a small phone', (
    tester,
  ) async {
    for (final dark in [true, false]) {
      await pumpFincy(
        tester,
        row(),
        dark: dark,
        size: smallPhone,
        textScale: 2,
        disableAnimations: true,
      );
      final g = await tester.startGesture(tester.getCenter(find.text('Row')));
      await g.moveBy(const Offset(-60, 0));
      await g.moveBy(const Offset(-60, 0));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('Split'), findsOneWidget);
      await g.cancel();
      await tester.pumpAndSettle();
    }
  });
}
