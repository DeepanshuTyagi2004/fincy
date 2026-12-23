import 'package:fincy/app/theme/first_run_tokens.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:fincy/widgets/first_run_scaffold.dart';
import 'package:fincy/widgets/silk.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

const _numeral = Key('numeral');

Widget _screen({int actions = 2, bool body = true, bool foldTop = false}) =>
    FirstRunScaffold(
      top: const SizedBox.square(key: _numeral, dimension: 40),
      foldTop: foldTop,
      hero: const FirstRunHero(title: 'Title', subtitle: 'Sub'),
      body: [if (body) const FirstRunText('Body', liveRegion: true)],
      actions: [
        for (var i = 0; i < actions; i++)
          FincyButton(label: 'Action $i', onPressed: () {}),
      ],
    );

void main() {
  for (final dark in [true, false]) {
    testWidgets('hero above actions, actions at the bottom (dark: $dark)', (
      tester,
    ) async {
      await pumpFincy(tester, _screen(), dark: dark);
      expect(find.byKey(_numeral), findsOneWidget);
      expect(
        tester.getBottomLeft(find.byType(FirstRunHero)).dy,
        lessThanOrEqualTo(tester.getTopLeft(find.text('Action 0')).dy),
      );
      expect(tester.getBottomLeft(find.text('Action 1')).dy, greaterThan(700));
    });
  }

  for (final fold in [true, false]) {
    testWidgets('the keyboard folds the top only when asked (fold: $fold)', (
      tester,
    ) async {
      await pumpFincy(
        tester,
        _screen(foldTop: fold),
        viewInsets: const EdgeInsets.only(bottom: 300),
      );
      expect(find.byKey(_numeral), fold ? findsNothing : findsOneWidget);
      expect(find.text('Title'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('body never touches the hero, even when nothing is spare', (
    tester,
  ) async {
    await pumpFincy(tester, _screen(), size: smallPhone, textScale: 2);
    expect(tester.takeException(), isNull);
    expect(find.byType(ShaderMask), findsOneWidget, reason: 'soft edges');
  });

  testWidgets('a tall action block scrolls on its own, hero reachable', (
    tester,
  ) async {
    await pumpFincy(
      tester,
      _screen(actions: 12, body: false),
      size: smallPhone,
      textScale: 2,
    );
    expect(tester.takeException(), isNull);
    final scrolls = find.byType(SingleChildScrollView);
    final actionsBox = tester.getSize(scrolls.last);
    expect(
      actionsBox.height,
      lessThanOrEqualTo(568 * FirstRunTokens.actionsMaxShare),
    );
  });

  testWidgets('a silk card is silk, as tall as asked, and tappable', (
    tester,
  ) async {
    var taps = 0;
    await pumpFincy(
      tester,
      Scaffold(
        body: Column(
          children: [
            FirstRunSilkCard(
              minHeight: 200,
              onTap: () => taps++,
              children: const [Text('On silk')],
            ),
            const FirstRunRow(number: 2, title: 'Number', body: 'b'),
          ],
        ),
      ),
    );
    expect(find.byType(Silk), findsOneWidget);
    expect(
      tester.getSize(find.byType(FirstRunSilkCard)).height,
      greaterThanOrEqualTo(200),
    );
    await tester.tap(find.text('On silk'));
    expect(taps, 1);
    expect(find.text('2'), findsOneWidget);
  });
}
