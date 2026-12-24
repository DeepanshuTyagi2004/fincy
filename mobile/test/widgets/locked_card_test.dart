import 'package:fincy/app/theme/fincy_colors.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:fincy/widgets/locked_card.dart';
import 'package:fincy/widgets/silk.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

Widget _card({Widget? preview, VoidCallback? onUnlock}) => Scaffold(
  body: SingleChildScrollView(
    child: LockedCard(
      title: 'Trends are on Premium',
      benefit: 'See a year of spending.',
      onUnlock: onUnlock ?? () {},
      preview: preview,
    ),
  ),
);

void main() {
  for (final dark in [true, false]) {
    testWidgets('shows title, benefit, lock and button (dark: $dark)', (
      tester,
    ) async {
      var taps = 0;
      await pumpFincy(
        tester,
        _card(onUnlock: () => taps++),
        dark: dark,
        disableAnimations: true,
      );
      expect(find.text('Trends are on Premium'), findsOneWidget);
      expect(find.text('See a year of spending.'), findsOneWidget);
      expect(find.byType(Silk), findsOneWidget);
      expect(find.byIcon(Icons.lock_outline_rounded), findsOneWidget);
      // The card is turned round: the page's opposite, its own ink on it.
      final palette = dark ? FincyColors.dark : FincyColors.light;
      final icon = tester.widget<Icon>(find.byIcon(Icons.lock_outline_rounded));
      expect(icon.color, palette.askInk);
      await tester.tap(find.byType(FincyButton));
      expect(taps, 1);
      expect(find.text('Unlock with Premium'), findsOneWidget);
    });
  }

  testWidgets('without a preview only the silk stands behind', (tester) async {
    await pumpFincy(tester, _card(), disableAnimations: true);
    expect(find.byType(ImageFiltered), findsNothing);
    expect(find.byType(Silk), findsOneWidget);
  });

  testWidgets('custom preview is blurred and hidden from semantics', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpFincy(
      tester,
      _card(preview: const Text('secret numbers')),
      disableAnimations: true,
    );
    expect(find.text('secret numbers'), findsOneWidget);
    expect(find.bySemanticsLabel('secret numbers'), findsNothing);
    expect(find.byType(ImageFiltered), findsOneWidget);
    handle.dispose();
  });

  testWidgets('fits 320 dp at 200% text', (tester) async {
    await pumpFincy(
      tester,
      _card(),
      size: smallPhone,
      textScale: 2,
      disableAnimations: true,
    );
    expect(tester.takeException(), isNull);
    await pumpFincy(
      tester,
      _card(),
      dark: false,
      size: smallPhone,
      textScale: 2,
      disableAnimations: true,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('preview cannot take focus and the title is a header', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpFincy(
      tester,
      _card(
        preview: TextButton(onPressed: () {}, child: const Text('inside')),
      ),
      disableAnimations: true,
    );
    expect(
      find.ancestor(
        of: find.text('inside'),
        matching: find.byType(ExcludeFocus),
      ),
      findsWidgets,
    );
    expect(
      tester.getSemantics(find.text('Trends are on Premium')),
      matchesSemantics(
        label: 'Trends are on Premium',
        isHeader: true,
        textDirection: TextDirection.ltr,
      ),
    );
    handle.dispose();
  });

  testWidgets('compare chips show Free and Premium values', (tester) async {
    await pumpFincy(
      tester,
      const Scaffold(
        body: SingleChildScrollView(
          child: LockedCard(
            title: 't',
            benefit: 'b',
            onUnlock: _noop,
            compare: ('3 months', '12 months'),
          ),
        ),
      ),
      disableAnimations: true,
    );
    expect(find.text('Free shows'), findsOneWidget);
    expect(find.text('3 months'), findsOneWidget);
    expect(find.text('12 months'), findsOneWidget);
  });
}

void _noop() {}
