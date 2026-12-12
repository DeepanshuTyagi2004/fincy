import 'package:fincy/features/splits/split_how.dart';
import 'package:fincy/features/splits/split_plan.dart';
import 'package:fincy/l10n/gen/app_localizations.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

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

Finder _tab(int i) => find.byKey(ValueKey('split-how-tab-$i'));
Finder _field(String id) => find.byKey(ValueKey('split-how-field-$id'));
Finder _in(String id) => find.byKey(ValueKey('split-how-in-$id'));

bool _doneEnabled(WidgetTester tester) =>
    tester
        .widget<FincyButton>(find.byKey(const ValueKey('split-how-done')))
        .onPressed !=
    null;

Future<void> _type(WidgetTester tester, String id, String text) async {
  await tester.enterText(_field(id), text);
  await tester.pump();
}

AppLocalizations _l10n(WidgetTester tester) =>
    AppLocalizations.of(tester.element(find.byType(SplitHow)));

void main() {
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
      expect(_field('a'), findsOneWidget);
      await _type(tester, 'a', '100');
      await tester.tap(_tab(3));
      await tester.pump();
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
      await _type(tester, 'a', '100');
      await tester.tap(_tab(2));
      await tester.pump();
      await _type(tester, 'a', '50');
      await tester.tap(_tab(1));
      await tester.pump();
      expect(tester.widget<TextField>(_field('a')).controller!.text, '100');
      expect(find.text('₹200 left'), findsOneWidget);
      await tester.tap(_tab(2));
      await tester.pump();
      expect(tester.widget<TextField>(_field('a')).controller!.text, '50');
      await _type(tester, 'a', '100');
      await _type(tester, 'me', '0');
      await tester.tap(find.byKey(const ValueKey('split-how-done')));
      expect(done.single.inputs, {'a': 10000, 'me': 0});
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
      expect(tester.widget<TextField>(_field('a')).controller!.text, '200');
      expect(_doneEnabled(tester), isFalse);
    });

    testWidgets('left and over status; Done only when it adds up', (
      tester,
    ) async {
      final done = await _pump(tester);
      await tester.tap(_tab(1));
      await tester.pump();
      expect(find.text('₹300 left'), findsOneWidget);
      await _type(tester, 'me', '100');
      await _type(tester, 'a', '100.5');
      expect(find.text('₹99.50 left'), findsOneWidget);
      expect(_doneEnabled(tester), isFalse);
      await _type(tester, 'c', '99.5');
      expect(_doneEnabled(tester), isTrue);
      await _type(tester, 'c', '400');
      expect(find.text('₹300.50 over'), findsOneWidget);
      expect(_doneEnabled(tester), isFalse);
      await _type(tester, 'c', '99.5');
      await tester.tap(find.byKey(const ValueKey('split-how-done')));
      expect(done.single.inputs, {'me': 10000, 'a': 10050, 'c': 9950});
    });

    testWidgets('whole rupees show without paise', (tester) async {
      await _pump(tester);
      await tester.tap(_tab(1));
      await tester.pump();
      await _type(tester, 'me', '400');
      expect(find.text('₹100 over'), findsOneWidget);
    });

    testWidgets('a negative, empty or garbled field counts as 0', (
      tester,
    ) async {
      await _pump(tester);
      await tester.tap(_tab(1));
      await tester.pump();
      await _type(tester, 'a', '-50');
      expect(find.text('₹300 left'), findsOneWidget);
      await _type(tester, 'a', '50.');
      expect(find.text('₹250 left'), findsOneWidget);
      await _type(tester, 'a', '.');
      expect(find.text('₹300 left'), findsOneWidget);
      await _type(tester, 'a', '0');
      expect(find.text('₹300 left'), findsOneWidget);
      await _type(tester, 'a', '');
      expect(find.text('₹300 left'), findsOneWidget);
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
      expect(tester.widget<TextField>(_field('a')).controller!.text, '120.50');
      expect(tester.widget<TextField>(_field('me')).controller!.text, '100');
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
      expect(tester.widget<TextField>(_field('a')).controller!.text, '3');
      await tester.tap(_tab(4));
      await tester.pump();
      expect(tester.widget<TextField>(_field('a')).controller!.text, '');
    });

    testWidgets('a saved adjust plan shows signed amounts', (tester) async {
      await _pump(
        tester,
        plan: const SplitPlan(
          type: SplitType.adjust,
          inputs: {'a': -2050, 'c': 3000},
        ),
      );
      expect(tester.widget<TextField>(_field('a')).controller!.text, '-20.50');
      expect(tester.widget<TextField>(_field('c')).controller!.text, '30');
    });

    testWidgets('percent status is in percent', (tester) async {
      final done = await _pump(tester);
      await tester.tap(_tab(2));
      await tester.pump();
      expect(find.text('100% left'), findsOneWidget);
      await _type(tester, 'me', '33.33');
      await _type(tester, 'a', '33.3');
      expect(find.text('33.37% left'), findsOneWidget);
      await _type(tester, 'c', '50');
      expect(find.text('16.63% over'), findsOneWidget);
      expect(_doneEnabled(tester), isFalse);
      await _type(tester, 'c', '33.37');
      expect(_doneEnabled(tester), isTrue);
      await tester.tap(find.byKey(const ValueKey('split-how-done')));
      expect(done.single.inputs, {'me': 3333, 'a': 3330, 'c': 3337});
    });

    testWidgets('percent field refuses a third decimal', (tester) async {
      await _pump(tester);
      await tester.tap(_tab(2));
      await tester.pump();
      await _type(tester, 'me', '10.999');
      expect(tester.widget<TextField>(_field('me')).controller!.text, '10.99');
    });

    testWidgets('a share weight stops at six digits', (tester) async {
      await _pump(tester);
      await tester.tap(_tab(3));
      await tester.pump();
      await _type(tester, 'a', '12345678');
      expect(tester.widget<TextField>(_field('a')).controller!.text, '123456');
    });

    testWidgets('shares needs one above 0', (tester) async {
      await _pump(tester);
      await tester.tap(_tab(3));
      await tester.pump();
      expect(find.text(_l10n(tester).splitNeedShare), findsOneWidget);
      expect(_doneEnabled(tester), isFalse);
      await _type(tester, 'a', '2');
      expect(find.text(_l10n(tester).splitNeedShare), findsNothing);
      expect(_doneEnabled(tester), isTrue);
      await _type(tester, 'a', '-3');
      expect(find.text(_l10n(tester).splitNeedShare), findsOneWidget);
    });

    testWidgets('adjust below zero shows the message', (tester) async {
      final done = await _pump(tester, total: 30000);
      await tester.tap(_tab(4));
      await tester.pump();
      expect(_doneEnabled(tester), isTrue);
      await _type(tester, 'a', '-500');
      expect(find.text(_l10n(tester).splitBelowZero), findsOneWidget);
      expect(_doneEnabled(tester), isFalse);
      await _type(tester, 'a', '-');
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
      expect(find.byType(ChoiceChip), findsNWidgets(3));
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
      expect(tester.widget<ChoiceChip>(quick('you-paid')).selected, isTrue);
      expect(tester.widget<ChoiceChip>(quick('they-paid')).selected, isFalse);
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
        await tester.tap(_tab(i));
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
      expect(find.text('Asha is owed the full amount'), findsOneWidget);
    });
  });
}
