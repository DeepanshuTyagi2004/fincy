import 'package:fincy/app/theme/fincy_colors.dart';
import 'package:fincy/widgets/dot_matrix.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

Widget _wrap(Widget child) => Scaffold(
  body: Align(alignment: Alignment.topLeft, child: child),
);

Finder get _paint => find.descendant(
  of: find.byType(DotMatrix),
  matching: find.byType(CustomPaint),
);

PaintPattern _circles(List<Color> colors) {
  final pattern = paints;
  for (final color in colors) {
    pattern.circle(color: color);
  }
  return pattern;
}

void main() {
  testWidgets('digits built from a runtime string', (tester) async {
    final text = ['4', '2'].join();
    await pumpFincy(tester, _wrap(DotMatrix.digits(text)));
    expect(find.bySemanticsLabel('42'), findsOneWidget);
  });

  testWidgets('digits paint dots and expose the real value', (tester) async {
    await pumpFincy(tester, _wrap(const DotMatrix.digits('42,380')));
    expect(find.bySemanticsLabel('42,380'), findsOneWidget);
    // 5 digits of 5 columns and a 2 column comma, one step apart, 7 rows.
    expect(tester.getSize(_paint.first), const Size(256, 56));
    expect(tester.renderObject(_paint.first), paints..circle());
  });

  testWidgets('characters outside the font are skipped, empty is empty', (
    tester,
  ) async {
    await pumpFincy(tester, _wrap(const DotMatrix.digits('4x2.')));
    expect(
      tester.getSize(_paint.first),
      const Size(5 * 8 + 8 + 5 * 8 + 8 + 2 * 8, 56),
    );
    await pumpFincy(tester, _wrap(const DotMatrix.digits('')));
    expect(tester.getSize(_paint.first), const Size(0, 56));
  });

  testWidgets('lit dots use on, off dots dmOff', (tester) async {
    final c = FincyColors.dark;
    await pumpFincy(tester, _wrap(const DotMatrix.digits('1')));
    // Top row of the 1 is 00100: two off dots, then the third position's off
    // dot with the lit dot on top.
    expect(
      tester.renderObject(_paint.first),
      _circles([c.dmOff, c.dmOff, c.dmOff, c.dmOn, c.dmOff, c.dmOff]),
    );
    await pumpFincy(
      tester,
      _wrap(const DotMatrix.digits('1', on: Color(0xFF123456))),
    );
    expect(
      tester.renderObject(_paint.first),
      _circles([c.dmOff, c.dmOff, c.dmOff, const Color(0xFF123456)]),
    );
  });

  testWidgets('bars label, size and accent', (tester) async {
    await pumpFincy(
      tester,
      _wrap(
        const DotMatrix.bars(
          [1, 3],
          semanticsLabel: 'Spent 120 rupees on Monday, 340 on Tuesday',
          rows: 4,
          cols: 2,
          accentIndex: 1,
        ),
      ),
    );
    expect(find.bySemanticsLabel(RegExp('Spent 120 rupees')), findsOneWidget);
    expect(tester.getSize(_paint.first), const Size(36, 36));
    final c = FincyColors.dark;
    // Group 0 lights its bottom dot, group 1 (accent) lights three.
    expect(
      tester.renderObject(_paint.first),
      _circles([
        c.dmOff, c.dmOn, c.dmOff, c.dmOff, c.dmOff, // group 0, column 0
        c.dmOff, c.dmOn, c.dmOff, c.dmOff, c.dmOff, // group 0, column 1
        c.dmOff, c.accent, // group 1 starts with its lit bottom dot
      ]),
    );
  });

  testWidgets('bars with no values or no rows are empty', (tester) async {
    await pumpFincy(
      tester,
      _wrap(const DotMatrix.bars([], semanticsLabel: 'No spending')),
    );
    expect(tester.getSize(_paint.first).width, 0);
    await pumpFincy(
      tester,
      _wrap(const DotMatrix.bars([2], semanticsLabel: 'x', rows: 0)),
    );
    expect(tester.getSize(_paint.first).height, 0);
  });

  testWidgets('dots pop in over time, then stop', (tester) async {
    await pumpFincy(
      tester,
      _wrap(const DotMatrix.digits('8', delay: Duration(milliseconds: 240))),
      settle: false,
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pumpAndSettle();
    expect(isStill(tester), isTrue);
  });

  testWidgets('changed text replays the pop; same text does not', (
    tester,
  ) async {
    await pumpFincy(tester, _wrap(const DotMatrix.digits('1')));
    await pumpFincy(tester, _wrap(const DotMatrix.digits('1')), settle: false);
    await tester.pump();
    expect(isStill(tester), isTrue);
    await pumpFincy(tester, _wrap(const DotMatrix.digits('12')), settle: false);
    await tester.pump(const Duration(milliseconds: 10));
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pumpAndSettle();
  });

  testWidgets('reduced motion: final state at once, nothing running', (
    tester,
  ) async {
    await pumpFincy(
      tester,
      _wrap(const DotMatrix.digits('42,380')),
      disableAnimations: true,
      settle: false,
    );
    await tester.pump();
    expect(isStill(tester), isTrue);
    expect(tester.renderObject(_paint.first), paints..circle());
  });

  for (final dark in [true, false]) {
    testWidgets(
      'long text scales down on 320 wide, notch, scale 2.0 (dark: $dark)',
      (tester) async {
        await pumpFincy(
          tester,
          _wrap(const DotMatrix.digits('99,99,99,999.99')),
          dark: dark,
          textScale: 2,
          size: smallPhone,
          padding: notch,
        );
        expect(tester.takeException(), isNull);
        expect(
          tester.getSize(find.byType(DotMatrix)).width,
          lessThanOrEqualTo(320),
        );
      },
    );
  }
}
