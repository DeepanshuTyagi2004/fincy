import 'package:fincy/app/theme/orb_tokens.dart';
import 'package:fincy/features/splits/splits_widgets.dart';
import 'package:fincy/widgets/orb.dart';
import 'package:fincy/widgets/rings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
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

    FakeApi waitApi() => splitsApi()
      ..on(
        'POST',
        '/v1/splits/ticket',
        (_) => const FakeReply(200, {'ticket': 'tk-1'}),
      );

    shellTest('countdown: orb on top, timer in the middle, actions at the '
        'bottom', (tester) async {
      final api = waitApi()
        ..on(
          'GET',
          '/v1/me',
          (_) => const FakeReply(200, {'id': meId, 'orbHue': 'cyan'}),
        );
      await openSplits(tester, api, location: '/split/wait');
      // The user's own orb, in the hue they picked on their profile.
      expect(tester.widget<Orb>(find.byType(Orb)).hue, OrbHue.cyan);
      final orb = tester.getRect(find.byType(Orb));
      final timer = tester.getRect(find.byType(Rings));
      final title = tester.getRect(find.text('One moment'));
      final unlimited = tester.getRect(find.text('Go unlimited'));
      final save = tester.getRect(find.text('Save split'));
      // The orb stands alone above the rings, not on them.
      expect(orb.bottom, lessThan(timer.top));
      expect(orb.top, lessThan(844 / 4));
      expect(orb.center.dx, closeTo(390 / 2, 1));
      // The timer sits mid-screen, the title and actions below it.
      expect(timer.center.dy, closeTo(844 / 2, 844 / 8));
      expect(timer.bottom, lessThan(title.top));
      expect(title.bottom, lessThan(unlimited.top));
      expect(unlimited.bottom, lessThan(save.top));
      expect(save.bottom, greaterThan(844 - 120));
      await tester.pump(const Duration(seconds: 10));
    });

    for (final dark in [true, false]) {
      shellTest('/split/wait fits 320x568 at 2.0 text scale (dark: $dark)', (
        tester,
      ) async {
        await openSplits(
          tester,
          waitApi(),
          location: '/split/wait',
          dark: dark,
          textScale: 2,
          size: const Size(320, 568),
        );
        expect(tester.takeException(), isNull);
        await tester.pump(const Duration(seconds: 10));
      });
    }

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
