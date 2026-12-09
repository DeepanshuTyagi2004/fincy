import 'package:fincy/app/theme/tokens.dart';
import 'package:fincy/widgets/fincy_card.dart';
import 'package:fincy/widgets/pill.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

void main() {
  testWidgets('shows its label and icon', (tester) async {
    await pumpFincy(
      tester,
      const Scaffold(
        body: FincyPill(label: 'Spent', icon: Icons.arrow_upward_rounded),
      ),
    );
    expect(find.text('Spent'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_upward_rounded), findsOneWidget);
  });

  testWidgets('works without an icon', (tester) async {
    await pumpFincy(tester, const Scaffold(body: FincyPill(label: 'Plain')));
    expect(find.byType(Icon), findsNothing);
  });

  testWidgets('a long label wraps at 320 dp and scale 2.0', (tester) async {
    await pumpFincy(
      tester,
      const Scaffold(
        body: Center(
          child: FincyPill(
            label: 'An extremely long pill label that needs more room',
            icon: Icons.info_outline,
          ),
        ),
      ),
      size: smallPhone,
      textScale: 2,
    );
    expect(tester.takeException(), isNull);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('the label is vertically centred at scale $scale', (
      tester,
    ) async {
      await pumpFincy(
        tester,
        const Scaffold(
          body: Center(child: FincyPill(label: '+₹3,100 in')),
        ),
        textScale: scale,
      );
      final box = tester.getRect(find.byType(FincyCard));
      final text = tester.getRect(find.text('+₹3,100 in'));
      expect(
        ((text.top - box.top) - (box.bottom - text.bottom)).abs(),
        lessThanOrEqualTo(1),
      );
    });
  }

  testWidgets('a tappable pill has a 48 dp target, a 32 dp look and a '
      'button role', (tester) async {
    final handle = tester.ensureSemantics();
    var taps = 0;
    await pumpFincy(
      tester,
      Scaffold(
        body: Center(
          child: FincyPill(label: 'To review', onTap: () => taps++),
        ),
      ),
    );
    final target = find.descendant(
      of: find.byType(FincyPill),
      matching: find.byType(GestureDetector),
    );
    expect(tester.getSize(target.first).height, Space.minTarget);
    expect(tester.getSize(find.byType(FincyCard)).height, Sizes.pillHeight);
    expect(
      tester.getSemantics(find.byType(FincyPill)),
      matchesSemantics(
        label: 'To review',
        isButton: true,
        hasTapAction: true,
        hasFocusAction: false,
      ),
    );
    // Above the 32 dp pill but inside the 48 dp target.
    final pill = tester.getRect(find.byType(FincyCard));
    await tester.tapAt(pill.topCenter - const Offset(0, 6));
    expect(taps, 1);
    await tester.tap(find.text('To review'));
    expect(taps, 2);
    handle.dispose();
  });

  testWidgets('a pill without onTap has no button role', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpFincy(tester, const Scaffold(body: FincyPill(label: 'Plain')));
    expect(
      tester.getSemantics(find.text('Plain')),
      isNot(matchesSemantics(isButton: true)),
    );
    handle.dispose();
  });
}
