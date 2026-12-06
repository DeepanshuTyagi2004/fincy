import 'package:fincy/app/theme/fincy_colors.dart';
import 'package:fincy/widgets/satellite.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

Color _valueColor(WidgetTester tester) => tester
    .widget<Text>(find.byKey(const ValueKey('satellite-value')))
    .style!
    .color!;

void main() {
  for (final dark in [true, false]) {
    final colors = dark ? FincyColors.dark : FincyColors.light;
    final theme = dark ? 'dark' : 'light';

    testWidgets('value starting with + is teal in $theme', (tester) async {
      await pumpFincy(
        tester,
        Scaffold(
          body: Satellite(
            leading: const Icon(Icons.circle),
            label: 'Asha',
            value: '+₹120',
          ),
        ),
        dark: dark,
      );
      expect(_valueColor(tester), colors.accent);
      expect(find.byIcon(Icons.circle), findsOneWidget);
      expect(find.byType(BackdropFilter), findsNothing);
    });

    testWidgets('other values are secondary text in $theme', (tester) async {
      await pumpFincy(
        tester,
        Scaffold(
          body: Satellite(label: 'Ravi', value: '−₹80'),
        ),
        dark: dark,
      );
      expect(_valueColor(tester), colors.text2);
    });
  }

  testWidgets('no value, no leading: label only', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpFincy(
      tester,
      Scaffold(
        body: Satellite(label: 'Asha', value: ''),
      ),
    );
    expect(find.byKey(const ValueKey('satellite-value')), findsNothing);
    expect(find.bySemanticsLabel('Asha'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('semantics join label and value', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpFincy(
      tester,
      Scaffold(
        body: Satellite(label: 'Asha', value: '+₹120'),
      ),
    );
    expect(find.bySemanticsLabel('Asha +₹120'), findsOneWidget);
    handle.dispose();
  });
}
