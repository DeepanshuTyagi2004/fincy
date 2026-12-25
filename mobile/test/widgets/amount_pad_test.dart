import 'package:fincy/widgets/amount_calc.dart';
import 'package:fincy/widgets/amount_calculator.dart';
import 'package:fincy/widgets/amount_pad.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

const _signs = ValueKey('amount-pad-signs');
const _calc = ValueKey('amount-pad-calc');

Finder _key(String key) => find.byKey(ValueKey('amount-key-$key'));

Future<void> _tap(WidgetTester tester, String keys) async {
  for (final key in keys.split('')) {
    await tester.tap(_key(key));
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the calculator key morphs into the signs and back', (
    tester,
  ) async {
    final sent = <String>[];
    await pumpFincy(
      tester,
      Scaffold(
        body: Center(child: AmountPad(onKey: sent.add)),
      ),
    );
    expect(find.byKey(_signs), findsNothing);
    final tall = tester.getSize(find.byKey(_calc));

    await tester.tap(find.byKey(_calc));
    await tester.pumpAndSettle();
    final small = tester.getSize(find.byKey(_calc));
    expect(small.height, lessThan(tall.height));
    expect(small.width, greaterThan(tall.width));
    for (final sign in CalcKeys.signs) {
      expect(tester.getSize(_key(sign)).height, greaterThanOrEqualTo(48));
    }
    await _tap(tester, '7÷×−+.0${CalcKeys.backspace}');
    expect(sent, ['7', '÷', '×', '−', '+', '.', '0', '⌫']);

    await tester.tap(find.byKey(_calc));
    await tester.pumpAndSettle();
    expect(find.byKey(_signs), findsNothing);
  });

  testWidgets('a second tap turns back from midway without a jump', (
    tester,
  ) async {
    await pumpFincy(tester, Scaffold(body: AmountPad(onKey: (_) {})));
    await tester.tap(find.byKey(_calc));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final midway = tester.getTopLeft(find.byKey(_calc)).dy;
    await tester.tap(find.byKey(_calc));
    await tester.pump();
    expect(tester.getTopLeft(find.byKey(_calc)).dy, midway);
    await tester.pumpAndSettle();
    expect(find.byKey(_signs), findsNothing);
  });

  testWidgets('reduced motion opens at once', (tester) async {
    await pumpFincy(
      tester,
      Scaffold(body: AmountPad(onKey: (_) {})),
      disableAnimations: true,
    );
    await tester.tap(find.byKey(_calc));
    await tester.pump();
    expect(find.byKey(_signs), findsOneWidget);
    expect(tester.getSize(find.byKey(_calc)).width, 84);
  });

  testWidgets('every key has a name for a screen reader', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpFincy(
      tester,
      Scaffold(body: AmountPad(initiallyOpen: true, onKey: (_) {})),
    );
    for (final name in [
      'Delete',
      'Divide',
      'Multiply',
      'Subtract',
      'Add',
      'Calculator',
    ]) {
      expect(find.bySemanticsLabel(name), findsOneWidget);
    }
    semantics.dispose();
  });

  Future<int? Function()> open(
    WidgetTester tester, {
    int initial = 0,
    int max = maxAmountPaise,
    double textScale = 1,
    Size size = const Size(390, 844),
    bool dark = true,
  }) async {
    int? result;
    await pumpFincy(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await showAmountCalculator(
              context,
              initialPaise: initial,
              maxPaise: max,
            ),
            child: const Text('open'),
          ),
        ),
      ),
      textScale: textScale,
      size: size,
      dark: dark,
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return () => result;
  }

  testWidgets('the sheet shows the sum, a live total and returns paise', (
    tester,
  ) async {
    final result = await open(tester);
    await _tap(tester, '420+180×2');
    expect(find.text('420 + 180 × 2'), findsOneWidget);
    expect(find.text('₹780'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('amount-done')));
    await tester.pumpAndSettle();
    expect(result(), 78000);
  });

  testWidgets('each error disables Done and says why', (tester) async {
    await open(tester, max: 10000);
    Future<void> expectBlocked(String keys, String why) async {
      await _tap(tester, keys);
      expect(find.text(why), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('amount-done')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('amount-total')), findsOneWidget);
    }

    await expectBlocked('5÷0', 'You cannot divide by zero.');
    await _tap(tester, '⌫⌫⌫');
    await expectBlocked('5−9', 'The total must be more than zero.');
    await _tap(tester, '⌫⌫⌫');
    await expectBlocked('101', 'The total cannot be more than ₹100.');
  });

  for (final dark in [true, false]) {
    testWidgets('fits a small phone at 200% text, dark: $dark', (tester) async {
      await open(
        tester,
        initial: 9999999999,
        textScale: 2,
        size: smallPhone,
        dark: dark,
      );
      expect(tester.takeException(), isNull);
      expect(find.text('₹9,99,99,999.99'), findsOneWidget);
    });
  }

  testWidgets('the field opens the pad and takes what it makes', (
    tester,
  ) async {
    final controller = TextEditingController(text: '1240.50');
    addTearDown(controller.dispose);
    final changes = <String>[];
    await pumpFincy(
      tester,
      Scaffold(
        body: AmountField(
          controller: controller,
          label: 'Amount',
          onChanged: changes.add,
        ),
      ),
    );
    await tester.tap(find.byType(AmountField));
    await tester.pumpAndSettle();
    await _tap(tester, '+0.25');
    await tester.tap(find.byKey(const ValueKey('amount-done')));
    await tester.pumpAndSettle();
    expect(controller.text, '1,240.75');
    expect(controller.selection.baseOffset, 8);
    expect(changes, ['1,240.75']);

    // Closing changes nothing.
    await tester.tap(find.byType(AmountField));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(controller.text, '1,240.75');
    expect(changes, hasLength(1));
  });

  testWidgets('an empty field opens the pad at once, never the keyboard', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await pumpFincy(
      tester,
      Scaffold(
        body: AmountField(controller: controller, label: 'Amount'),
      ),
    );
    expect(find.byType(AmountPad), findsOneWidget);
    expect(tester.testTextInput.isVisible, isFalse);
    await _tap(tester, '75');
    await tester.tap(find.byKey(const ValueKey('amount-done')));
    await tester.pumpAndSettle();
    expect(controller.text, '75');
    expect(find.byType(AmountPad), findsNothing);
  });

  test('the most it takes is named exactly, so it is never refused', () {
    expect(AmountCalc(maxPaise: 48050).maxText, '₹480.50');
    expect(AmountCalc(maxPaise: 10000).maxText, '₹100');
  });
}
