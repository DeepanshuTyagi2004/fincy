import 'package:fincy/widgets/amount_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shell_harness.dart';

void main() {
  shellTest('Spend: where it went, top spends, then look closer, in whole '
      'rupees', (tester) async {
    final engine = await openEngine(tester, messages: sampleMessages);
    await pumpApp(
      tester,
      engine,
      initialLocation: '/insights',
      reducedMotion: true,
      size: const Size(390, 3000),
    );
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('Where it went'), lessThan(top('Top spends this month')));
    expect(top('Top spends this month'), lessThan(top('Look closer')));
    final total = tester.widget<AmountText>(
      find.descendant(
        of: find.byKey(const ValueKey('insights-total')),
        matching: find.byType(AmountText),
      ),
    );
    expect(total.size, AmountSize.lead);
    expect(total.paise, isFalse);
    expect(find.textContaining(RegExp(r'₹[\d,]+\.\d')), findsNothing);
  });
}
