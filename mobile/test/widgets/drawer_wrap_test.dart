import 'package:fincy/widgets/drawer_wrap.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

/// Six boxes of 100 by 40 in 320, so three to a line.
Widget _wrap(int? open) => Align(
  alignment: Alignment.topLeft,
  child: SizedBox(
    width: 320,
    child: DrawerWrap(
      spacing: 10,
      runSpacing: 5,
      items: [
        for (var i = 0; i < 6; i++)
          (
            item: SizedBox(key: ValueKey('$i'), width: 100, height: 40),
            drawer: i == open
                ? SizedBox(key: ValueKey('drawer-$i'), height: 60)
                : null,
          ),
      ],
    ),
  ),
);

void main() {
  Rect at(WidgetTester tester, String key) =>
      tester.getRect(find.byKey(ValueKey(key)));

  testWidgets('a drawer opens full width under its own line', (tester) async {
    await pumpFincy(tester, _wrap(null));
    expect(at(tester, '2').topLeft, const Offset(220, 0));
    expect(at(tester, '3').topLeft, const Offset(0, 45));
    expect(tester.getSize(find.byType(DrawerWrap)), const Size(320, 85));

    await pumpFincy(tester, _wrap(1));
    await tester.pumpAndSettle();
    expect(at(tester, 'drawer-1'), const Rect.fromLTWH(0, 40, 320, 60));
    // Its line stays, the next one goes down.
    expect(at(tester, '2').topLeft, const Offset(220, 0));
    expect(at(tester, '3').topLeft, const Offset(0, 105));

    await pumpFincy(tester, _wrap(5));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('drawer-1')), findsNothing);
    expect(at(tester, 'drawer-5').top, 85);
  });

  testWidgets('it follows new gaps and gives its height to a parent that asks '
      'first', (tester) async {
    Future<void> pump(double gap) => pumpFincy(
      tester,
      Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 320,
          child: IntrinsicHeight(
            child: DrawerWrap(
              spacing: gap,
              runSpacing: gap,
              items: [
                for (var i = 0; i < 6; i++)
                  (
                    item: SizedBox(key: ValueKey('$i'), width: 100, height: 40),
                    drawer: i == 0 ? const SizedBox(height: 60) : null,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await pump(10);
    expect(tester.getSize(find.byType(DrawerWrap)).height, 150);
    // Wider gaps leave room for two to a line.
    await pump(20);
    expect(at(tester, '2').topLeft, const Offset(0, 120));
    expect(tester.getSize(find.byType(DrawerWrap)).height, 220);
  });
}
