import 'package:fincy/app/theme/fincy_colors.dart';
import 'package:fincy/app/theme/tokens.dart';
import 'package:fincy/widgets/dot_matrix.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:fincy/widgets/locked_card.dart';
import 'package:fincy/widgets/rings.dart';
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
      expect(find.byType(Rings), findsOneWidget);
      expect(find.byIcon(Icons.lock_outline_rounded), findsOneWidget);
      expect(find.byType(ImageFiltered), findsOneWidget);
      // The lock sits on its own dark 46 dp tile (prototype `.tc`).
      final palette = dark ? FincyColors.dark : FincyColors.light;
      final icon = tester.widget<Icon>(find.byIcon(Icons.lock_outline_rounded));
      expect(icon.color, palette.text);
      expect(
        tester.getSize(
          find
              .ancestor(
                of: find.byIcon(Icons.lock_outline_rounded),
                matching: find.byType(SizedBox),
              )
              .first,
        ),
        const Size.square(Sizes.tile),
      );
      await tester.tap(find.byType(FincyButton));
      expect(taps, 1);
      expect(find.text('Unlock with Premium'), findsOneWidget);
    });
  }

  testWidgets('sample chart stands in without a preview', (tester) async {
    await pumpFincy(tester, _card(), disableAnimations: true);
    expect(find.byType(DotMatrix), findsOneWidget);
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
    expect(find.byType(DotMatrix), findsNothing);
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

  for (final dark in [true, false]) {
    testWidgets('veil is the card colour over the preview (dark: $dark)', (
      tester,
    ) async {
      await pumpFincy(tester, _card(), dark: dark, disableAnimations: true);
      final card = (dark ? FincyColors.dark : FincyColors.light).litCard.top;
      final veil = tester
          .widgetList<ColoredBox>(find.byType(ColoredBox))
          .map((b) => b.color)
          .where((c) => c == card.withValues(alpha: .55));
      expect(veil, isNotEmpty);
    });
  }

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
