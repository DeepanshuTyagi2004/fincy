import 'package:fincy/features/splits/split_how.dart';
import 'package:fincy/features/splits/split_plan.dart';
import 'package:fincy/l10n/gen/app_localizations.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:fincy/widgets/fincy_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/split_pad.dart';
import '../../support/pump_fincy.dart';

const _me = SplitHowPerson(id: 'me', name: 'You', onFincy: true);
const _a = SplitHowPerson(id: 'a', name: 'Asha', onFincy: true);
const _b = SplitHowPerson(id: 'b', name: 'Bala', onFincy: false);
const _c = SplitHowPerson(id: 'c', name: 'Chitra', onFincy: true);

Future<List<SplitPlan>> _pump(
  WidgetTester tester, {
  List<SplitHowPerson> people = const [_me, _a, _c],
  SplitPlan plan = const SplitPlan(),
  int total = 30000,
  double textScale = 1,
  Size size = const Size(390, 844),
  List<String>? backs,
}) async {
  final done = <SplitPlan>[];
  await pumpFincy(
    tester,
    Scaffold(
      body: SplitHow(
        total: total,
        people: people,
        plan: plan,
        onDone: done.add,
        onBack: () => backs?.add('back'),
      ),
    ),
    textScale: textScale,
    size: size,
    settle: false,
    disableAnimations: true,
  );
  await tester.pump();
  return done;
}

bool _padButton(WidgetTester tester, String key) =>
    tester.widget<FincyButton>(find.byKey(ValueKey(key))).onPressed != null;

Future<void> _keys(WidgetTester tester, String keys) async {
  for (final k in keys.split('')) {
    final key = find.byKey(ValueKey('amount-key-$k'));
    await tester.ensureVisible(key);
    await tester.pump();
    await tester.tap(key);
    await tester.pump();
  }
}

/// Unfolds the signs beside the pad's digits.
Future<void> _signs(WidgetTester tester) async {
  final key = find.byKey(const ValueKey('amount-pad-calc'));
  await tester.ensureVisible(key);
  await tester.pump();
  await tester.tap(key);
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

/// Puts the pad that opened with a typed-in way away.
Future<void> _shut(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pump();
}

Finder _tab(int i) => find.byKey(ValueKey('split-how-tab-$i'));
Finder _box(String id) => find.byKey(ValueKey('split-how-amount-$id'));
Finder _in(String id) => find.byKey(ValueKey('split-how-in-$id'));
String _text(WidgetTester tester, String id) => splitAmountText(tester, id);

Future<void> _rest(WidgetTester tester, String id) async {
  await tester.tap(_box(id));
  await tester.pump();
  await tester.tap(find.byKey(const ValueKey('split-pad-rest')));
  await tester.pump();
  await tester.tap(find.byKey(const ValueKey('split-pad-done')));
  await tester.pump();
}

bool _doneEnabled(WidgetTester tester) =>
    tester
        .widget<FincyButton>(find.byKey(const ValueKey('split-how-done')))
        .onPressed !=
    null;

Future<void> _type(WidgetTester tester, String id, String text) =>
    splitPadType(tester, id, text);

AppLocalizations _l10n(WidgetTester tester) =>
    AppLocalizations.of(tester.element(find.byType(SplitHow)));

void main() {
  group('review fixes', () {
    for (final (tab, name) in const [
      (1, 'exact'),
      (2, 'percent'),
      (3, 'shares'),
    ]) {
      testWidgets('2. a typed 0 is taken as 0 ($name)', (tester) async {
        await _pump(tester);
        await tester.tap(_tab(tab));
        await tester.pump();
        await _type(tester, 'a', '5');
        final before = _text(tester, 'a');
        await _type(tester, 'a', '0');
        expect(_text(tester, 'a'), isNot(before));
        expect(_text(tester, 'a'), switch (tab) {
          1 => '₹0',
          2 => '0%',
          _ => _l10n(tester).splitShareCount(0),
        });
      });
    }

    testWidgets('2. a typed 0 on an adjustment, and 5−5, are 0', (
      tester,
    ) async {
      final done = await _pump(tester);
      await tester.tap(_tab(4));
      await tester.pump();
      await _type(tester, 'a', '30');
      await tester.tap(_box('a'));
      await tester.pump();
      await _signs(tester);
      await _keys(tester, '5−5');
      await tester.tap(find.byKey(const ValueKey('split-pad-done')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('split-how-done')));
      expect(done.single.inputs['a'], 0);
    });

    testWidgets('2. a sum that cannot be used holds Done and Next', (
      tester,
    ) async {
      await _pump(tester);
      await tester.tap(_tab(1));
      await tester.pump();
      await _shut(tester);
      await tester.tap(_box('a'));
      await tester.pump();
      await _signs(tester);
      await _keys(tester, '5−9');
      expect(_padButton(tester, 'split-pad-next'), isFalse);
      expect(find.text(_l10n(tester).calcNotPositive), findsOneWidget);
      await _keys(tester, '⌫⌫⌫⌫');
      await _keys(tester, '0');
      expect(find.text(_l10n(tester).calcNotPositive), findsNothing);
      expect(_padButton(tester, 'split-pad-next'), isTrue);
    });

    testWidgets('3. typed amounts stay put when How is opened again', (
      tester,
    ) async {
      final done = await _pump(tester);
      await tester.tap(_tab(1));
      await tester.pump();
      await _type(tester, 'me', '50');
      await tester.tap(find.byKey(const ValueKey('split-how-done')));
      await tester.pumpWidget(const SizedBox());
      await _pump(tester, plan: done.single);
      await _type(tester, 'a', '20');
      expect(_text(tester, 'me'), '₹50');
      expect(_text(tester, 'c'), '₹230');
    });

    testWidgets('13. tapping an amount in Equal changes nothing until a key', (
      tester,
    ) async {
      final done = await _pump(tester);
      await tester.tap(_box('a'));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('split-pad-done')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('split-how-done')));
      expect(done.single.type, SplitType.equal);
    });
  });

  group('tabs and equal', () {
    testWidgets('equal shows exact amounts, paise when not whole', (
      tester,
    ) async {
      await _pump(tester, people: const [_me, _a], total: 51700);
      // 517 / 2 = 258.50 each, never rounded to 259.
      expect(find.text('₹258.50'), findsNWidgets(2));
      expect(find.text('₹259'), findsNothing);
    });

    testWidgets('equal: toggling a person updates out and Done returns it', (
      tester,
    ) async {
      final done = await _pump(tester, backs: []);
      expect(_doneEnabled(tester), isTrue);
      await tester.tap(_in('a'));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('split-how-done')));
      expect(done.single.type, SplitType.equal);
      expect(done.single.out, {'a'});
      expect(done.single.payerId, 'me');
    });

    testWidgets('equal: everyone out needs a share and disables Done', (
      tester,
    ) async {
      await _pump(tester);
      for (final id in ['me', 'a', 'c']) {
        await tester.tap(_in(id));
        await tester.pump();
      }
      expect(find.text(_l10n(tester).splitNeedShare), findsOneWidget);
      expect(_doneEnabled(tester), isFalse);
      await tester.tap(_in('a')); // back in
      await tester.pump();
      expect(_doneEnabled(tester), isTrue);
    });

    testWidgets('tabs switch the type and reset inputs', (tester) async {
      final done = await _pump(tester);
      await tester.tap(_tab(1));
      await tester.pump();
      await _shut(tester);
      expect(_box('a'), findsOneWidget);
      await _type(tester, 'a', '100');
      await tester.tap(_tab(3));
      await tester.pump();
      await _shut(tester);
      expect(find.text(_l10n(tester).splitNeedShare), findsOneWidget);
      await _type(tester, 'a', '1');
      await tester.tap(find.byKey(const ValueKey('split-how-done')));
      expect(done.single.type, SplitType.shares);
      expect(done.single.inputs, {'a': 1});
    });

    testWidgets('back calls onBack', (tester) async {
      final backs = <String>[];
      await _pump(tester, backs: backs);
      await tester.tap(find.byKey(const ValueKey('split-how-back')));
      expect(backs, ['back']);
    });
  });

  group('exact', () {
    testWidgets('typed inputs come back when you return to a tab', (
      tester,
    ) async {
      final done = await _pump(tester);
      await tester.tap(_tab(1));
      await tester.pump();
      await _shut(tester);
      await _type(tester, 'a', '100');
      await tester.tap(_tab(2));
      await tester.pump();
      await _shut(tester);
      await _type(tester, 'a', '50');
      await tester.tap(_tab(1));
      await tester.pump();
      await _shut(tester);
      expect(_text(tester, 'a'), '₹100');
      expect(find.text('Adds up to ₹300'), findsOneWidget);
      await tester.tap(_tab(2));
      await tester.pump();
      await _shut(tester);
      expect(_text(tester, 'a'), '50%');
      await tester.tap(_tab(1));
      await tester.pump();
      await _shut(tester);
      await _type(tester, 'me', '0');
      await tester.tap(find.byKey(const ValueKey('split-how-done')));
      // What was typed stays put: the untyped row takes the rest.
      expect(done.single.inputs, {'a': 10000, 'me': 0, 'c': 20000});
    });

    testWidgets('a changed total recomputes the status, keeps inputs', (
      tester,
    ) async {
      Widget how(int total) => Scaffold(
        body: SplitHow(
          total: total,
          people: const [_me, _a],
          plan: const SplitPlan(
            type: SplitType.exact,
            inputs: {'me': 10000, 'a': 20000},
          ),
          onDone: (_) {},
          onBack: () {},
        ),
      );
      await pumpFincy(tester, how(30000), settle: false);
      await tester.pump();
      expect(_doneEnabled(tester), isTrue);
      await pumpFincy(tester, how(40000), settle: false);
      await tester.pump();
      expect(find.text('₹100 left'), findsOneWidget);
      expect(_text(tester, 'a'), '₹200');
      expect(_doneEnabled(tester), isFalse);
    });

    testWidgets('left and over status; Done only when it adds up', (
      tester,
    ) async {
      final done = await _pump(tester);
      await tester.tap(_tab(1));
      await tester.pump();
      await _shut(tester);
      expect(find.text('₹300 left'), findsOneWidget);
      expect(_doneEnabled(tester), isFalse);
      await _type(tester, 'me', '100');
      await _type(tester, 'a', '100.5');
      // The row left over takes the rest.
      expect(_text(tester, 'c'), '₹99.50');
      expect(find.text('Adds up to ₹300'), findsOneWidget);
      expect(_doneEnabled(tester), isTrue);
      // Typing the row left over keeps it where it is.
      await _type(tester, 'c', '99.50');
      await _type(tester, 'a', '400');
      expect(find.text('₹299.50 over'), findsOneWidget);
      expect(_doneEnabled(tester), isFalse);
      await _type(tester, 'a', '50');
      expect(find.text('₹50.50 left'), findsOneWidget);
      expect(_doneEnabled(tester), isFalse);
      await _type(tester, 'a', '100.5');
      await tester.tap(find.byKey(const ValueKey('split-how-done')));
      expect(done.single.inputs, {'me': 10000, 'a': 10050, 'c': 9950});
    });

    testWidgets('the meter is in the error colour when it does not add up', (
      tester,
    ) async {
      await _pump(tester);
      await tester.tap(_tab(1));
      await tester.pump();
      Color? colour() => tester
          .widget<Text>(
            find.descendant(
              of: find.byKey(const ValueKey('split-how-status')),
              matching: find.byType(Text),
            ),
          )
          .style
          ?.color;
      final error = colour();
      await _type(tester, 'me', '100');
      expect(colour(), isNot(error));
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    });

    testWidgets('rebalance works in paise, ties to the earlier row', (
      tester,
    ) async {
      final done = await _pump(tester, total: 10000);
      await tester.tap(_tab(1));
      await tester.pump();
      await _type(tester, 'me', '33.33');
      // 66.67 over two rows: 33.34 and 33.33, never lost or invented.
      expect(_text(tester, 'a'), '₹33.34');
      expect(_text(tester, 'c'), '₹33.33');
      await tester.tap(find.byKey(const ValueKey('split-how-done')));
      expect(done.single.inputs, {'me': 3333, 'a': 3334, 'c': 3333});
    });

    testWidgets('a typed row keeps its value; the others rebalance', (
      tester,
    ) async {
      await _pump(tester);
      await tester.tap(_tab(1));
      await tester.pump();
      await _type(tester, 'a', '100');
      await _type(tester, 'me', '50');
      expect(_text(tester, 'a'), '₹100');
      expect(_text(tester, 'c'), '₹150');
      expect(find.text('You typed this'), findsNWidgets(2));
      expect(find.text('Shares the rest'), findsOneWidget);
      // Handed back, the row rebalances with the rest.
      await _rest(tester, 'a');
      await _type(tester, 'me', '100');
      expect(_text(tester, 'a'), '₹100');
      expect(_text(tester, 'c'), '₹100');
    });

    testWidgets('Clear typed shares the total equally again', (tester) async {
      await _pump(tester);
      await tester.tap(_tab(1));
      await tester.pump();
      await _type(tester, 'a', '150');
      await tester.tap(find.byKey(const ValueKey('split-pad-clear')));
      await tester.pump();
      expect(_text(tester, 'a'), '₹100');
      expect(find.byKey(const ValueKey('split-pad-clear')), findsNothing);
    });

    testWidgets('an amount tapped on an equal split makes it exact', (
      tester,
    ) async {
      final done = await _pump(tester);
      await _type(tester, 'a', '120');
      await tester.tap(find.byKey(const ValueKey('split-how-done')));
      expect(done.single.type, SplitType.exact);
      expect(done.single.inputs['a'], 12000);
    });

    testWidgets('over the total, the free rows drop to zero', (tester) async {
      await _pump(tester);
      await tester.tap(_tab(1));
      await tester.pump();
      await _type(tester, 'me', '400');
      expect(_text(tester, 'a'), '₹0');
      expect(_text(tester, 'c'), '₹0');
      expect(find.text('₹100 over'), findsOneWidget);
    });

    testWidgets('whole rupees show without paise', (tester) async {
      await _pump(tester);
      await tester.tap(_tab(1));
      await tester.pump();
      await _type(tester, 'me', '400');
      expect(find.text('₹100 over'), findsOneWidget);
    });

    testWidgets('an empty or lone point amount counts as 0', (tester) async {
      await _pump(tester);
      await tester.tap(_tab(1));
      await tester.pump();
      await _type(tester, 'a', '50.');
      expect(_text(tester, 'a'), '₹50');
      await _type(tester, 'a', '.');
      expect(_text(tester, 'a'), '₹0');
      await _type(tester, 'a', '');
      expect(_text(tester, 'a'), '₹0');
    });

    testWidgets('a lower total turns exact inputs into over', (tester) async {
      await _pump(
        tester,
        people: const [_me, _a],
        plan: const SplitPlan(
          type: SplitType.exact,
          inputs: {'me': 600, 'a': 600},
        ),
        total: 1000,
      );
      expect(find.text('₹2 over'), findsOneWidget);
      expect(_doneEnabled(tester), isFalse);
    });

    testWidgets('a saved plan fills the fields', (tester) async {
      await _pump(
        tester,
        plan: const SplitPlan(
          type: SplitType.exact,
          inputs: {'me': 10000, 'a': 12050, 'c': 7950},
        ),
      );
      expect(_text(tester, 'a'), '₹120.50');
      expect(_text(tester, 'me'), '₹100');
      expect(_doneEnabled(tester), isTrue);
    });
  });

  group('percent, shares, adjust', () {
    testWidgets('a saved plan fills shares and adjust fields', (tester) async {
      await _pump(
        tester,
        people: const [
          SplitHowPerson(id: 'me', name: 'You', onFincy: true, hue: 'violet'),
          SplitHowPerson(id: 'a', name: 'Asha', onFincy: true, hue: 'nope'),
        ],
        plan: const SplitPlan(type: SplitType.shares, inputs: {'a': 3}),
      );
      expect(_text(tester, 'a'), '3 shares');
      await tester.tap(_tab(4));
      await tester.pump();
      expect(find.textContaining('+₹'), findsNothing);
    });

    testWidgets('a saved adjust plan shows signed amounts', (tester) async {
      await _pump(
        tester,
        plan: const SplitPlan(
          type: SplitType.adjust,
          inputs: {'a': -2050, 'c': 3000},
        ),
      );
      expect(find.text('−₹20.50'), findsOneWidget);
      expect(find.text('+₹30'), findsOneWidget);
    });

    testWidgets('percent status is in percent', (tester) async {
      final done = await _pump(tester);
      await tester.tap(_tab(2));
      await tester.pump();
      expect(find.text('100% left'), findsOneWidget);
      await _type(tester, 'me', '33.33');
      await _type(tester, 'a', '33.3');
      expect(find.text('Adds up to ₹300'), findsOneWidget);
      await _type(tester, 'c', '50');
      expect(find.text('16.63% over'), findsOneWidget);
      expect(_doneEnabled(tester), isFalse);
      await _type(tester, 'c', '33.37');
      expect(_doneEnabled(tester), isTrue);
      await tester.tap(find.byKey(const ValueKey('split-how-done')));
      expect(done.single.inputs, {'me': 3333, 'a': 3330, 'c': 3337});
    });

    testWidgets('percent rebalances the others to 100 in basis points', (
      tester,
    ) async {
      final done = await _pump(tester);
      await tester.tap(_tab(2));
      await tester.pump();
      await _type(tester, 'me', '50');
      expect(_text(tester, 'a'), '25%');
      expect(_text(tester, 'c'), '25%');
      await _type(tester, 'a', '33.33');
      expect(_text(tester, 'c'), '16.67%');
      expect(find.text('Adds up to ₹300'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('split-how-done')));
      expect(done.single.type, SplitType.percent);
      expect(done.single.inputs, {'me': 5000, 'a': 3333, 'c': 1667});
    });

    testWidgets('percent field refuses a third decimal', (tester) async {
      await _pump(tester);
      await tester.tap(_tab(2));
      await tester.pump();
      await _type(tester, 'me', '10.999');
      expect(_text(tester, 'me'), '10.99%');
    });

    testWidgets('a share weight stops at six digits', (tester) async {
      await _pump(tester);
      await tester.tap(_tab(3));
      await tester.pump();
      await _type(tester, 'a', '12345678');
      expect(_text(tester, 'a'), '123456 shares');
    });

    testWidgets('shares needs one above 0', (tester) async {
      await _pump(tester);
      await tester.tap(_tab(3));
      await tester.pump();
      await _shut(tester);
      expect(find.text(_l10n(tester).splitNeedShare), findsOneWidget);
      expect(_doneEnabled(tester), isFalse);
      await _type(tester, 'a', '2');
      expect(find.text(_l10n(tester).splitNeedShare), findsNothing);
      expect(_doneEnabled(tester), isTrue);
      await _type(tester, 'a', '');
      expect(find.text(_l10n(tester).splitNeedShare), findsOneWidget);
    });

    testWidgets('adjust below zero shows the message', (tester) async {
      final done = await _pump(tester, total: 30000);
      await tester.tap(_tab(4));
      await tester.pump();
      await _shut(tester);
      expect(_doneEnabled(tester), isTrue);
      await _type(tester, 'a', '-500');
      expect(find.text(_l10n(tester).splitBelowZero), findsOneWidget);
      expect(_doneEnabled(tester), isFalse);
      await _type(tester, 'a', '');
      expect(_doneEnabled(tester), isTrue);
      await _type(tester, 'a', '-20.5');
      await _type(tester, 'c', '30');
      expect(_doneEnabled(tester), isTrue);
      await tester.tap(find.byKey(const ValueKey('split-how-done')));
      expect(done.single.type, SplitType.adjust);
      expect(done.single.inputs, {'a': -2050, 'c': 3000});
    });
  });

  group('paid by', () {
    testWidgets('lists you and Fincy people only', (tester) async {
      await _pump(tester, people: const [_me, _a, _b]);
      expect(find.byKey(const ValueKey('split-how-payer-me')), findsOneWidget);
      expect(find.byKey(const ValueKey('split-how-payer-a')), findsOneWidget);
      expect(find.byKey(const ValueKey('split-how-payer-b')), findsNothing);
    });

    testWidgets('a Fincy payer with a pending person blocks Done', (
      tester,
    ) async {
      final done = await _pump(tester, people: const [_me, _a, _b]);
      expect(_doneEnabled(tester), isTrue);
      await tester.tap(find.byKey(const ValueKey('split-how-payer-a')));
      await tester.pump();
      expect(find.text(_l10n(tester).splitPayerNotOnFincy), findsOneWidget);
      expect(_doneEnabled(tester), isFalse);
      // Taking the pending person out of the split clears it.
      await tester.tap(_in('b'));
      await tester.pump();
      expect(find.text(_l10n(tester).splitPayerNotOnFincy), findsNothing);
      expect(_doneEnabled(tester), isTrue);
      await tester.tap(find.byKey(const ValueKey('split-how-done')));
      expect(done.single.payerId, 'a');
    });

    testWidgets('choosing you again clears the notice', (tester) async {
      await _pump(
        tester,
        people: const [_me, _a, _b],
        plan: const SplitPlan(payerId: 'a'),
      );
      expect(find.text(_l10n(tester).splitPayerNotOnFincy), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('split-how-payer-me')));
      await tester.pump();
      expect(find.text(_l10n(tester).splitPayerNotOnFincy), findsNothing);
    });
  });

  group('quick choices', () {
    Finder quick(String key) => find.byKey(ValueKey('split-how-quick-$key'));

    testWidgets('only with exactly one other person', (tester) async {
      await _pump(tester);
      expect(
        find.byKey(const ValueKey('split-how-quick-you-paid')),
        findsNothing,
      );
      expect(find.text('You paid, split equally'), findsNothing);
      expect(find.text('More ways'), findsNothing);
    });

    testWidgets('two people show four chips, then More ways and the tabs', (
      tester,
    ) async {
      await _pump(tester, people: const [_me, _a]);
      expect(find.text('You paid, split equally'), findsOneWidget);
      expect(find.text('You are owed the full amount'), findsOneWidget);
      expect(find.text('Asha paid, split equally'), findsOneWidget);
      expect(find.text('Asha is owed the full amount'), findsOneWidget);
      expect(find.text('More ways'), findsOneWidget);
      expect(_tab(0), findsOneWidget);
    });

    testWidgets('sub-lines come from the real total in paise', (tester) async {
      await _pump(tester, people: const [_me, _a], total: 51700);
      expect(find.text('Asha owes ₹258.50'), findsOneWidget);
      expect(find.text('Asha owes ₹517'), findsOneWidget);
      expect(find.text('You owe ₹258.50'), findsOneWidget);
      expect(find.text('You owe ₹517'), findsOneWidget);
    });

    testWidgets('an odd paisa goes to the first person', (tester) async {
      await _pump(tester, people: const [_me, _a], total: 10001);
      expect(find.text('Asha owes ₹50'), findsOneWidget);
      expect(find.text('You owe ₹50.01'), findsOneWidget);
    });

    testWidgets('the four cards sit two by two', (tester) async {
      await _pump(tester, people: const [_me, _a]);
      Offset at(String key) => tester.getTopLeft(quick(key));
      expect(at('you-paid').dy, at('you-owed').dy);
      expect(at('they-paid').dy, at('they-owed').dy);
      expect(at('they-paid').dy, greaterThan(at('you-paid').dy));
      expect(at('you-owed').dx, greaterThan(at('you-paid').dx));
    });

    testWidgets('you paid, split equally', (tester) async {
      final done = await _pump(
        tester,
        people: const [_me, _a],
        plan: const SplitPlan(payerId: 'a'),
      );
      await tester.tap(quick('you-paid'));
      expect(done.single.type, SplitType.equal);
      expect(done.single.payerId, 'me');
    });

    testWidgets('you are owed the full amount', (tester) async {
      final done = await _pump(tester, people: const [_me, _a]);
      await tester.tap(find.text('You are owed the full amount'));
      expect(done.single.inputs, {'me': 0, 'a': 30000});
      expect(done.single.type, SplitType.exact);
      expect(done.single.payerId, 'me');
    });

    testWidgets('they paid, split equally', (tester) async {
      final done = await _pump(tester, people: const [_me, _a]);
      await tester.tap(find.text('Asha paid, split equally'));
      expect(done.single.type, SplitType.equal);
      expect(done.single.payerId, 'a');
    });

    testWidgets('they are owed the full amount', (tester) async {
      final done = await _pump(tester, people: const [_me, _a]);
      await tester.tap(find.text('Asha is owed the full amount'));
      expect(done.single.type, SplitType.exact);
      expect(done.single.payerId, 'a');
      expect(done.single.inputs, {'me': 30000, 'a': 0});
    });

    testWidgets('the chip of the current plan is selected', (tester) async {
      await _pump(tester, people: const [_me, _a]);
      bool selected(String key) => tester
          .widget<FincyCard>(
            find.descendant(of: quick(key), matching: find.byType(FincyCard)),
          )
          .selected;
      expect(selected('you-paid'), isTrue);
      expect(selected('they-paid'), isFalse);
      expect(selected('you-owed'), isFalse);
    });

    testWidgets('only the two you-paid chips when the other is not on Fincy', (
      tester,
    ) async {
      await _pump(tester, people: const [_me, _b]);
      expect(quick('you-paid'), findsOneWidget);
      expect(quick('you-owed'), findsOneWidget);
      expect(quick('they-paid'), findsNothing);
      expect(quick('they-owed'), findsNothing);
    });
  });

  group('summary', () {
    testWidgets('texts for each type and payer', (tester) async {
      await _pump(tester);
      final l = _l10n(tester);
      const people = [_me, _a, _c];
      String s(SplitType t, [String payer = 'me']) =>
          splitHowSummary(l, SplitPlan(type: t, payerId: payer), people);
      expect(s(SplitType.equal), 'Paid by you · split equally');
      expect(s(SplitType.exact), 'Paid by you · by exact amounts');
      expect(s(SplitType.percent), 'Paid by you · by percentages');
      expect(s(SplitType.shares), 'Paid by you · by shares');
      expect(s(SplitType.adjust), 'Paid by you · with adjustments');
      expect(s(SplitType.equal, 'a'), 'Paid by Asha · split equally');
      expect(s(SplitType.shares, 'gone'), 'Paid by you · by shares');
    });
  });

  group('layout', () {
    testWidgets('fits 320 dp at text scale 1.5 in every tab', (tester) async {
      await _pump(
        tester,
        people: const [_me, _a],
        textScale: 1.5,
        size: const Size(320, 568),
      );
      for (var i = 0; i < 5; i++) {
        await tester.ensureVisible(_tab(i));
        await tester.pump();
        await tester.tap(_tab(i));
        await tester.pump();
        expect(tester.takeException(), isNull);
        if (i > 0) await _shut(tester);
        expect(tester.takeException(), isNull);
      }
      expect(find.text('Asha is owed the full amount'), findsOneWidget);
    });
  });
}
