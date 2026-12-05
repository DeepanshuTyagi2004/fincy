import 'package:fincy/app/format.dart';
import 'package:fincy/widgets/amount_text.dart';
import 'package:fincy/widgets/list_row.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

const _amount = AmountText(Paise(48600), sign: AmountSign.spend);

void main() {
  testWidgets('shows icon, title, subtitle and trailing; tap calls back', (
    tester,
  ) async {
    var taps = 0;
    await pumpFincy(
      tester,
      Scaffold(
        body: ListRow(
          title: 'Swiggy',
          subtitle: 'Food · 1:15 pm',
          icon: Icons.restaurant,
          trailing: _amount,
          onTap: () => taps++,
        ),
      ),
    );
    expect(find.text('Swiggy'), findsOneWidget);
    expect(find.text('Food · 1:15 pm'), findsOneWidget);
    expect(find.byIcon(Icons.restaurant), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('minus 486 rupees')), findsOneWidget);
    expect(
      tester.getSize(find.byType(ListRow)).height,
      greaterThanOrEqualTo(48),
    );
    await tester.tap(find.text('Swiggy'));
    expect(taps, 1);
  });

  testWidgets('minimal row: title only, not tappable', (tester) async {
    await pumpFincy(tester, const Scaffold(body: ListRow(title: 'Cash')));
    expect(find.text('Cash'), findsOneWidget);
    expect(find.byType(InkWell), findsNothing);
  });

  testWidgets('semanticsLabel replaces the visible text for screen readers', (
    tester,
  ) async {
    await pumpFincy(
      tester,
      const Scaffold(
        body: ListRow(
          title: 'Swiggy',
          trailing: _amount,
          semanticsLabel: 'Spent 486 rupees at Swiggy',
        ),
      ),
    );
    expect(find.bySemanticsLabel('Spent 486 rupees at Swiggy'), findsOneWidget);
    expect(find.bySemanticsLabel('minus 486 rupees'), findsNothing);
  });

  for (final dark in [true, false]) {
    testWidgets(
      '60 character payee and huge amount fit at 2.0 / 320 wide (dark: $dark)',
      (tester) async {
        await pumpFincy(
          tester,
          Scaffold(
            body: ListRow(
              title: 'Shri Venkateshwara Traders And General Merchants Pvt Ltd',
              subtitle:
                  'A long subtitle that also needs to truncate gracefully',
              icon: Icons.storefront,
              trailing: const AmountText(
                Paise(9999999999),
                paise: true,
                sign: AmountSign.spend,
              ),
              onTap: () {},
            ),
          ),
          dark: dark,
          textScale: 2,
          size: smallPhone,
          padding: notch,
        );
        expect(tester.takeException(), isNull);
        expect(find.textContaining('Shri Venkateshwara'), findsOneWidget);
      },
    );
  }
}
