import 'package:fincy/widgets/section_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

void main() {
  testWidgets('title with an action that calls back and is 48 dp', (
    tester,
  ) async {
    var taps = 0;
    await pumpFincy(
      tester,
      Scaffold(
        body: SectionHeader(
          title: 'Recent',
          actionLabel: 'See all',
          onAction: () => taps++,
        ),
      ),
    );
    expect(find.text('Recent'), findsOneWidget);
    await tester.tap(find.text('See all'));
    expect(taps, 1);
    final target = tester.getSize(
      find
          .ancestor(
            of: find.text('See all'),
            matching: find.byType(ConstrainedBox),
          )
          .first,
    );
    expect(target.height, greaterThanOrEqualTo(48));
    expect(target.width, greaterThanOrEqualTo(48));
  });

  testWidgets('title alone', (tester) async {
    await pumpFincy(
      tester,
      const Scaffold(body: SectionHeader(title: 'Recent')),
    );
    expect(find.text('Recent'), findsOneWidget);
    expect(find.byType(InkWell), findsNothing);
  });

  test('an action needs both label and callback', () {
    expect(
      () => SectionHeader(title: 'x', actionLabel: 'y'),
      throwsAssertionError,
    );
  });

  for (final dark in [true, false]) {
    testWidgets('long title wraps at 2.0 / 320 wide / notch (dark: $dark)', (
      tester,
    ) async {
      await pumpFincy(
        tester,
        Scaffold(
          body: SectionHeader(
            title: 'Transactions waiting for a category from this month',
            actionLabel: 'See all',
            onAction: () {},
          ),
        ),
        dark: dark,
        textScale: 2,
        size: smallPhone,
        padding: notch,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the action sits at the end of the row', (tester) async {
    await pumpFincy(
      tester,
      Scaffold(
        body: SectionHeader(
          title: 'Recent',
          actionLabel: 'See all',
          onAction: () {},
        ),
      ),
    );
    expect(tester.getTopRight(find.text('See all')).dx, closeTo(390, 1));
  });
}
