import 'package:fincy/app/theme/orb_tokens.dart';
import 'package:fincy/app/theme/tokens.dart';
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
      expect(tester.getRect(find.text('Join')).bottom, greaterThan(844 - 120));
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

    shellTest('person: rings on top, the balance centred below them', (
      tester,
    ) async {
      await openSplits(tester, splitsApi(), location: '/person/$rohanId');
      final rings = tester.getRect(find.byType(Rings));
      final name = tester.getRect(find.text('Rohan Mehta'));
      final button = tester.getRect(find.text('Settle up'));
      // The hero right under the header, not floating mid-screen.
      expect(rings.top, lessThan(844 / 4));
      // The name and amount split the room left into two even gaps.
      final amount = tester.getRect(
        find.text('+₹1,240', findRichText: true).last,
      );
      final above = name.top - rings.bottom;
      final below = button.top - amount.bottom;
      expect(above, greaterThan(Space.s24));
      expect((above - below).abs(), lessThan(Space.s48));
    });

    shellTest('settle: rings on top, the caption clear of them, the amount '
        'live', (tester) async {
      await openSplits(tester, splitsApi(), location: '/settle/$rohanId');
      final rings = tester.getRect(find.byType(Rings));
      final caption = tester.getRect(find.text('Rohan Mehta owes you ₹1,240'));
      expect(rings.top, lessThan(844 / 4));
      expect(caption.top - rings.bottom, greaterThanOrEqualTo(Space.s16));
      await tester.enterText(find.byType(TextField), '1000');
      await tester.pump();
      expect(find.text('+₹1,000', findRichText: true), findsOneWidget);
      await tester.enterText(find.byType(TextField), '');
      await tester.pump();
      expect(find.text('₹0', findRichText: true), findsOneWidget);
    });

    shellTest('group: scrolled content fades under the header', (tester) async {
      await openSplits(tester, splitsApi(), location: '/group/$flatId');
      final fade = find.byType(ScrollEdgeFade);
      expect(fade, findsOneWidget);
      final mask = find.descendant(of: fade, matching: find.byType(ShaderMask));
      final scroll = find.descendant(
        of: fade,
        matching: find.byType(Scrollable),
      );
      Shader shaderAt() => tester
          .widget<ShaderMask>(mask)
          .shaderCallback(const Rect.fromLTWH(0, 0, 100, 400));
      shaderAt();
      await tester.drag(scroll.first, const Offset(0, -300));
      await tester.pump();
      expect(
        tester.state<ScrollableState>(scroll.first).position.pixels,
        greaterThan(0),
      );
      // Rebuilt with the top edge faded; the callback still paints.
      shaderAt();
      // An empty box (no layout yet) gives no fade band at all.
      tester.widget<ShaderMask>(mask).shaderCallback(Rect.zero);
      expect(tester.takeException(), isNull);
    });

    shellTest('join: the field label is centred over the code', (tester) async {
      await openSplits(tester, splitsApi(), location: '/groups/join');
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(
        field.decoration!.floatingLabelAlignment,
        FloatingLabelAlignment.center,
      );
    });

    test('firstName keeps the first word', () {
      expect(firstName('Rohan Mehta'), 'Rohan');
      expect(firstName('  Dev '), 'Dev');
    });
  });
}
