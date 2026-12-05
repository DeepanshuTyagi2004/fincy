import 'package:fincy/widgets/entrance.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

double _opacity(WidgetTester tester, String text) => tester
    .widget<FadeTransition>(
      find
          .ancestor(of: find.text(text), matching: find.byType(FadeTransition))
          .first,
    )
    .opacity
    .value;

double _dy(WidgetTester tester, String text) => tester
    .widget<Transform>(
      find
          .ancestor(of: find.text(text), matching: find.byType(Transform))
          .first,
    )
    .transform
    .getTranslation()
    .y;

const _two = Scaffold(
  body: Column(
    children: [
      Entrance(index: 0, child: Text('first')),
      Entrance(index: 3, child: Text('later')),
    ],
  ),
);

void main() {
  testWidgets('items fade up in order, one stagger apart', (tester) async {
    await pumpFincy(tester, _two, settle: false);
    expect(_opacity(tester, 'first'), 0);
    expect(_dy(tester, 'first'), greaterThan(0));
    await tester.pump(const Duration(milliseconds: 200));
    expect(_opacity(tester, 'first'), greaterThan(0));
    expect(_opacity(tester, 'later'), lessThan(_opacity(tester, 'first')));
    await tester.pumpAndSettle();
    expect(_opacity(tester, 'first'), 1);
    expect(_opacity(tester, 'later'), 1);
    expect(_dy(tester, 'later'), 0);
  });

  testWidgets('reduced motion: there at once', (tester) async {
    await pumpFincy(tester, _two, disableAnimations: true, settle: false);
    expect(_opacity(tester, 'later'), 1);
    expect(_dy(tester, 'later'), 0);
  });
}
