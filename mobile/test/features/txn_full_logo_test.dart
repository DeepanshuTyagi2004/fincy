import 'package:fincy/app/merchant_logo.dart';
import 'package:fincy/features/transaction/txn_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/entries.dart';
import '../support/pump_fincy.dart';

const _full = <String, FullLogo>{
  'blinkit': (ext: 'svg', bg: 0xFFF8CB46, bleed: false),
  'district': (ext: 'png', bg: 0xFF6A2DD0, bleed: true),
};

Future<void> _pump(
  WidgetTester tester,
  String? id, {
  Set<String> simple = const {},
  bool dark = true,
}) => pumpFincy(
  tester,
  Scaffold(
    body: Center(
      child: TxnTile(
        entry: entry(
          counterparty: 'Blinkit',
          merchantId: id,
          merchantColor: 0xFFFF0000,
        ),
        bundledLogos: simple,
        fullLogos: _full,
      ),
    ),
  ),
  dark: dark,
);

Color _fill(WidgetTester tester) => tester
    .widget<ColoredBox>(
      find
          .descendant(
            of: find.byType(TxnTile),
            matching: find.byType(ColoredBox),
          )
          .first,
    )
    .color;

void main() {
  testWidgets('an SVG full logo is drawn untinted on its tile colour', (
    tester,
  ) async {
    await _pump(tester, 'blinkit');
    final svg = tester.widget<SvgPicture>(find.byType(SvgPicture));
    expect(svg.colorFilter, isNull);
    expect(_fill(tester), const Color(0xFFF8CB46));
  });

  testWidgets('a PNG app icon fills the tile', (tester) async {
    await _pump(tester, 'district');
    expect(find.byType(Image), findsOneWidget);
    expect(tester.getSize(find.byType(Image)), const Size(44, 44));
    expect(_fill(tester), const Color(0xFF6A2DD0));
  });

  testWidgets('a full logo wins over a one-colour logo', (tester) async {
    await _pump(tester, 'blinkit', simple: const {'blinkit'});
    final svg = tester.widget<SvgPicture>(find.byType(SvgPicture));
    expect(svg.colorFilter, isNull);
  });

  testWidgets('no logo: the initial on the brand colour', (tester) async {
    await _pump(tester, 'swiggy');
    expect(find.byType(SvgPicture), findsNothing);
    expect(find.byType(Image), findsNothing);
    expect(find.text('B'), findsOneWidget);
    expect(_fill(tester), const Color(0xFFFF0000));
  });

  testWidgets('a full logo that fails to load shows the initial', (
    tester,
  ) async {
    await _pump(tester, 'blinkit');
    final context = tester.element(find.byType(TxnTile));
    final svg = tester.widget<SvgPicture>(find.byType(SvgPicture));
    final svgFallback = svg.errorBuilder!(
      context,
      Exception(),
      StackTrace.empty,
    );
    await _pump(tester, 'district');
    final png = tester.widget<Image>(find.byType(Image));
    final pngFallback = png.errorBuilder!(context, Exception(), null);
    for (final fallback in [svgFallback, pngFallback]) {
      await tester.pumpWidget(
        MaterialApp(home: SizedBox.square(dimension: 44, child: fallback)),
      );
      expect(find.text('B'), findsOneWidget);
    }
  });
}
