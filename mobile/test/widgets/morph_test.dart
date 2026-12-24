import 'package:fincy/widgets/fincy_bottom_sheet.dart';
import 'package:fincy/widgets/morph.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

Widget _box(String name, double height) => SizedBox(
  key: ValueKey(name),
  height: height,
  width: double.infinity,
  child: Text(name),
);

void main() {
  Future<void> show(WidgetTester tester, Widget child, {bool still = false}) =>
      pumpFincy(
        tester,
        Align(alignment: Alignment.topCenter, child: child),
        disableAnimations: still,
        settle: false,
      );

  testWidgets('new content fades in while the height glides', (tester) async {
    await show(tester, Morph(child: _box('one', 100)));
    await show(tester, Morph(child: _box('two', 300)));
    await tester.pump(const Duration(milliseconds: 80));
    final height = tester.getSize(find.byType(Morph)).height;
    expect(height, inExclusiveRange(100, 300));
    expect(find.text('one'), findsOneWidget);
    // What leaves takes no touches and is not read out.
    expect(find.text('one').hitTestable(), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text('one'), findsNothing);
    expect(tester.getSize(find.byType(Morph)).height, 300);
  });

  testWidgets('a page body fades to the next and fills its room', (
    tester,
  ) async {
    Widget body(String name) => SizedBox(
      height: 500,
      child: Morph(
        fill: true,
        child: ListView(key: ValueKey(name), children: [Text(name)]),
      ),
    );
    await show(tester, body('loading'));
    await show(tester, body('list'));
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.text('loading'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(find.text('loading'), findsNothing);
    expect(tester.getSize(find.byType(ListView)).height, 500);
  });

  testWidgets('it changes at once under reduced motion', (tester) async {
    await show(tester, Morph(child: _box('one', 100)), still: true);
    await show(tester, Morph(child: _box('two', 300)), still: true);
    expect(find.text('one'), findsNothing);
    expect(tester.getSize(find.byType(Morph)).height, 300);
  });

  for (final still in [false, true]) {
    testWidgets('a sheet starts a new page from its top, still $still', (
      tester,
    ) async {
      Widget sheet(int page) => Align(
        alignment: Alignment.bottomCenter,
        child: FincyBottomSheet(page: page, child: _box('p$page', 2000)),
      );
      ScrollPosition at() =>
          tester.state<ScrollableState>(find.byType(Scrollable).first).position;
      await pumpFincy(tester, sheet(0), disableAnimations: still);
      at().jumpTo(300);
      await tester.pump();
      expect(at().pixels, 300);
      await pumpFincy(tester, sheet(1), disableAnimations: still);
      await tester.pumpAndSettle();
      expect(at().pixels, 0);
    });
  }
}
