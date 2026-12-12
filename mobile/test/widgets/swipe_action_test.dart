import 'package:fincy/app/theme/fincy_colors.dart';
import 'package:fincy/widgets/fincy_card.dart';
import 'package:fincy/widgets/swipe_action.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

void main() {
  testWidgets('the revealed panel is an outline in the action colour', (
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
    final card = tester.widget<FincyCard>(find.byType(FincyCard));
    expect(card.style!.ring, ring);
    expect(card.style!.top, FincyColors.dark.litCard.top);
    expect(tester.widget<Text>(find.text('Delete')).style!.color, ring);
    expect(tester.widget<Icon>(find.byType(Icon)).color, ring);
    await gesture.up();
    await tester.pumpAndSettle();
  });
}
