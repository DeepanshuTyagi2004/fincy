import 'package:fincy/features/splits/splits_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/shell_harness.dart';
import '../../support/splits_app.dart';
import '../../support/splits_harness.dart';

void main() {
  group('splits layout', () {
    shellTest('person: hero on top, Settle up pinned at the bottom', (
      tester,
    ) async {
      await openSplits(tester, splitsApi(), location: '/person/$rohanId');
      final button = tester.getRect(find.text('Settle up'));
      final amount = tester.getRect(
        find.text('+₹1,240', findRichText: true).last,
      );
      expect(amount.bottom, lessThan(button.top));
      // Within the last 120 of 844: above the gesture bar, not floating mid-screen.
      expect(button.bottom, greaterThan(844 - 120));
    });

    shellTest('settle: the amount and the action sit at the bottom', (
      tester,
    ) async {
      await openSplits(tester, splitsApi(), location: '/settle/$rohanId');
      final button = tester.getRect(find.text('Record a payment I received'));
      final field = tester.getRect(find.byType(TextField));
      expect(field.bottom, lessThan(button.top));
      expect(button.bottom, greaterThan(844 - 120));
    });

    shellTest('group: Split a bill is reachable without scrolling', (
      tester,
    ) async {
      await openSplits(tester, splitsApi(), location: '/group/$flatId');
      expect(
        tester.getRect(find.text('Split a bill')).bottom,
        lessThan(844 - 34),
      );
      // The top orb is not cut off by the header.
      expect(tester.takeException(), isNull);
    });

    shellTest('join: the code field and Join sit above the keyboard', (
      tester,
    ) async {
      await openSplits(tester, splitsApi(), location: '/groups/join');
      expect(
        tester.getRect(find.text('Join')).bottom,
        greaterThan(844 - 120),
      );
    });

    for (final dark in [true, false]) {
      for (final loc in [
        '/person/$rohanId',
        '/settle/$rohanId',
        '/group/$flatId',
        '/groups/join',
        '/groups/new',
        '/split/new',
        '/split/limit',
      ]) {
        shellTest('$loc fits 320x568 at 2.0 text scale (dark: $dark)', (
          tester,
        ) async {
          await openSplits(
            tester,
            splitsApi(),
            location: loc,
            dark: dark,
            textScale: 2,
            size: const Size(320, 568),
          );
          expect(tester.takeException(), isNull);
        });
      }
    }

    test('firstName keeps the first word', () {
      expect(firstName('Rohan Mehta'), 'Rohan');
      expect(firstName('  Dev '), 'Dev');
    });
  });
}
