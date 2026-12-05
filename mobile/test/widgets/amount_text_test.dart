import 'package:fincy/app/format.dart';
import 'package:fincy/widgets/amount_text.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

void main() {
  testWidgets('spend shows U+2212 and speaks "minus 486 rupees"', (
    tester,
  ) async {
    await pumpFincy(
      tester,
      const Scaffold(body: AmountText(Paise(48600), sign: AmountSign.spend)),
    );
    expect(find.text('−₹486', findRichText: true), findsOneWidget);
    expect(find.bySemanticsLabel('minus 486 rupees'), findsOneWidget);
  });

  testWidgets('income shows plus and speaks "plus"', (tester) async {
    await pumpFincy(
      tester,
      const Scaffold(body: AmountText(Paise(100000), sign: AmountSign.income)),
    );
    expect(find.text('+₹1,000', findRichText: true), findsOneWidget);
    expect(find.bySemanticsLabel('plus 1,000 rupees'), findsOneWidget);
  });

  testWidgets('no sign is plain; a negative amount reads as minus', (
    tester,
  ) async {
    await pumpFincy(
      tester,
      const Scaffold(
        body: Column(
          children: [AmountText(Paise(12000)), AmountText(Paise(-5000))],
        ),
      ),
    );
    expect(find.bySemanticsLabel('120 rupees'), findsOneWidget);
    expect(find.bySemanticsLabel('minus 50 rupees'), findsOneWidget);
  });

  testWidgets('paise show dimmed in their own span', (tester) async {
    await pumpFincy(
      tester,
      const Scaffold(
        body: AmountText(Paise(4238050), paise: true, size: AmountSize.hero),
      ),
    );
    final root = tester.widget<Text>(find.byType(Text)).textSpan! as TextSpan;
    final spans = root.children!.cast<TextSpan>();
    expect(spans.map((s) => s.text), ['₹42,380', '.50']);
    expect(spans.last.style!.color, isNot(root.style!.color));
    expect(find.bySemanticsLabel('42,380.50 rupees'), findsOneWidget);
  });

  testWidgets('every size uses tabular figures', (tester) async {
    await pumpFincy(
      tester,
      Scaffold(
        body: Column(
          children: [
            for (final size in AmountSize.values)
              AmountText(const Paise(100), size: size),
          ],
        ),
      ),
    );
    for (final text in tester.widgetList<Text>(find.byType(Text))) {
      expect(
        (text.textSpan! as TextSpan).style!.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );
    }
  });

  for (final dark in [true, false]) {
    testWidgets(
      'a huge amount fits at 2.0 text scale on 320 wide (dark: $dark)',
      (tester) async {
        await pumpFincy(
          tester,
          const Scaffold(
            body: Row(
              children: [
                Expanded(
                  child: AmountText(
                    Paise(9999999999),
                    paise: true,
                    size: AmountSize.hero,
                    sign: AmountSign.spend,
                  ),
                ),
              ],
            ),
          ),
          dark: dark,
          textScale: 2,
          size: smallPhone,
          padding: notch,
        );
        expect(tester.takeException(), isNull);
        expect(
          tester.getSize(find.byType(AmountText)).width,
          lessThanOrEqualTo(320),
        );
      },
    );
  }
}
