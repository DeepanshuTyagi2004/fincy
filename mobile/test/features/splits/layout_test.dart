import 'package:fincy/features/splits/splits_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
import '../../support/settle_steps.dart';
import '../../support/shell_harness.dart';
import '../../support/splits_app.dart';
import '../../support/splits_harness.dart';

void main() {
  group('splits layout', () {
    shellTest('person: the card sits under the header, Settle up in it', (
      tester,
    ) async {
      await openSplits(tester, splitsApi(), location: '/person/$rohanId');
      final caption = tester.getRect(find.text('Rohan Mehta owes you'));
      final amount = tester.getRect(find.text('₹1,240'));
      final button = tester.getRect(find.text('Settle up'));
      // The amount leads (#235), then what it means, then the button.
      expect(amount.top, lessThan(844 / 3));
      expect(caption.top, greaterThanOrEqualTo(amount.bottom));
      expect(caption.bottom, lessThan(button.top));
    });

    shellTest('settle: the amount and the action sit at the bottom', (
      tester,
    ) async {
      await openSplits(tester, splitsApi(), location: '/settle/$rohanId');
      final button = tester.getRect(find.byKey(const ValueKey('settle-quick')));
      final amount = tester.getRect(find.byKey(const ValueKey('amount-total')));
      expect(amount.bottom, lessThan(button.top));
      expect(button.bottom, greaterThan(844 - 120));
    });

    shellTest('group: Add a split is reachable without scrolling', (
      tester,
    ) async {
      await openSplits(tester, splitsApi(), location: '/group/$flatId');
      expect(
        tester.getRect(find.text('Add a split')).bottom,
        lessThan(844 - 34),
      );
      expect(tester.takeException(), isNull);
    });

    FakeApi waitApi() => splitsApi()
      ..on(
        'POST',
        '/v1/splits/ticket',
        (_) => const FakeReply(200, {'ticket': 'tk-1'}),
      );

    shellTest('countdown: title on top, the seconds under it, the actions '
        'last', (tester) async {
      await openSplits(tester, waitApi(), location: '/split/wait');
      final title = tester.getRect(find.text('One moment'));
      final seconds = tester.getRect(find.text('10'));
      final save = tester.getRect(find.text('Save split'));
      final skip = tester.getRect(find.text('Skip the wait with Premium'));
      expect(title.top, lessThan(844 / 4));
      expect(title.bottom, lessThan(seconds.top));
      expect(seconds.center.dx, closeTo(390 / 2, 1));
      expect(seconds.bottom, lessThan(save.top));
      expect(save.bottom, lessThan(skip.top));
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

    shellTest('settle: who on top, the line clear of the amount, the amount '
        'live', (tester) async {
      await openSplits(tester, splitsApi(), location: '/settle/$rohanId');
      final who = tester.getRect(find.text('Rohan Mehta'));
      final amount = tester.getRect(find.byKey(const ValueKey('amount-total')));
      final line = tester.getRect(
        find.text('Rohan owes ₹1,240. This settles it.'),
      );
      expect(who.top, lessThan(844 / 4));
      expect(line.top, greaterThanOrEqualTo(amount.bottom));
      await settleType(tester, '1000');
      expect(settleAmount(tester), contains('1,000'));
      expect(find.text('Out of ₹1,240. ₹240 stays open.'), findsOneWidget);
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

    test('firstName keeps the first word', () {
      expect(firstName('Rohan Mehta'), 'Rohan');
      expect(firstName('  Dev '), 'Dev');
    });
  });
}
