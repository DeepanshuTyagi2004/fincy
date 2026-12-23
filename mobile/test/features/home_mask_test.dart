import 'package:fincy/app/format.dart';
import 'package:fincy/app/mask_amounts.dart';
import 'package:fincy/features/home/hero_card.dart';
import 'package:fincy/features/shell/chooser.dart';
import 'package:fincy/features/calendar/month_calendar_card.dart';
import 'package:fincy/widgets/amount_text.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/memory_key_store.dart';
import '../support/pump_fincy.dart';
import '../support/shell_harness.dart';

const _tall = Size(390, 2400);

Finder _masked() => find.text(maskedAmount, findRichText: true);

Future<void> _openHome(WidgetTester tester, {required bool hide}) async {
  final engine = await openEngine(tester, messages: sampleMessages);
  final keys = MemoryKeyStore();
  if (hide) keys.values['mask_amounts'] = 'on'.codeUnits;
  await pumpApp(tester, engine, size: _tall, keys: keys);
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  group('hide amounts on Home', () {
    shellTest('off: real amounts show', (tester) async {
      await _openHome(tester, hide: false);
      expect(_masked(), findsNothing);
      expect(find.byType(AmountText), findsWidgets);
    });

    shellTest('on: hero, calendar card and rows show the mask', (tester) async {
      await _openHome(tester, hide: true);
      final hero = find.descendant(
        of: find.byType(HeroCard),
        matching: _masked(),
      );
      expect(hero, findsOneWidget);
      // The month total and the weeks begun (Dec 1-6, 7-13 on the test clock).
      final card = find.descendant(
        of: find.byType(MonthCalendarCard),
        matching: find.textContaining(maskedAmount, findRichText: true),
      );
      expect(card, findsWidgets);
      // The hero, the card's masks, every row (five), and nothing with a rupee figure is left.
      expect(_masked(), findsNWidgets(1 + 5 + card.evaluate().length));
      expect(find.textContaining('₹4', findRichText: true), findsNothing);
    });

    shellTest('on: the + chooser over Home masks its amounts too', (
      tester,
    ) async {
      await _openHome(tester, hide: true);
      await tester.tap(find.byKey(const ValueKey('nav-plus')));
      await tester.pumpAndSettle();
      final chooser = find.byType(Chooser);
      expect(
        find.descendant(
          of: chooser,
          matching: find.textContaining(maskedAmount),
        ),
        findsNWidgets(3),
      );
      expect(
        find.descendant(of: chooser, matching: find.textContaining('₹1')),
        findsNothing,
      );
      expect(
        find.bySemanticsLabel('CHAI POINT, $maskedAmount'),
        findsOneWidget,
      );
    });

    shellTest('tapping the hero peeks, then it hides again', (tester) async {
      await _openHome(tester, hide: true);
      await tester.tap(find.byType(HeroCard));
      await tester.pump();
      expect(
        find.descendant(of: find.byType(HeroCard), matching: _masked()),
        findsNothing,
      );
      // The rest stays hidden while the hero peeks.
      expect(_masked(), findsWidgets);
      await tester.pump(peekDuration + const Duration(milliseconds: 100));
      expect(
        find.descendant(of: find.byType(HeroCard), matching: _masked()),
        findsOneWidget,
      );
    });

    shellTest('a tap does nothing while amounts are shown', (tester) async {
      await _openHome(tester, hide: false);
      await tester.tap(find.byType(HeroCard));
      await tester.pump();
      expect(_masked(), findsNothing);
    });
  });

  test('AmountMask is false outside a scope, and the provider starts off', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect(c.read(maskAmountsProvider), isFalse);
  });

  testWidgets('AmountText outside Home never masks', (tester) async {
    await pumpFincy(tester, const Material(child: AmountText(Paise(48600))));
    expect(
      find.text(formatRupees(const Paise(48600)), findRichText: true),
      findsOneWidget,
    );
  });

  // A const constructor only counts as covered when it runs non-const, so
  // build these at run time (the app and other tests only use them const).
  testWidgets('the mask widgets build with a run-time child', (tester) async {
    final label = 'amount ${DateTime.now().year}';
    await pumpFincy(
      tester,
      ProviderScope(
        child: Material(
          child: AmountMaskScope(
            child: PeekMask(
              child: AmountMask(masked: false, child: Text(label)),
            ),
          ),
        ),
      ),
    );
    expect(find.text(label), findsOneWidget);
  });
}
