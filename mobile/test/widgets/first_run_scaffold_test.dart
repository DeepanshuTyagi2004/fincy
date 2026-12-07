import 'package:fincy/app/theme/first_run_tokens.dart';
import 'package:fincy/app/theme/tokens.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:fincy/widgets/first_run_scaffold.dart';
import 'package:fincy/widgets/rings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

const _art = Key('art');

Widget _screen({
  int actions = 2,
  bool top = false,
  bool body = true,
  bool wordmark = false,
}) => FirstRunScaffold(
  top: top ? const Text('back') : null,
  hero: FirstRunHero(
    title: 'Title',
    subtitle: 'Sub',
    wordmark: wordmark,
    rings: const SizedBox.square(key: _art, dimension: 400),
  ),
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
      await pumpFincy(tester, _screen(top: true), dark: dark);
      expect(find.text('back'), findsOneWidget);
      expect(
        tester.getBottomLeft(find.byType(FirstRunHero)).dy,
        lessThanOrEqualTo(tester.getTopLeft(find.text('Action 0')).dy),
      );
      expect(tester.getBottomLeft(find.text('Action 1')).dy, greaterThan(700));
    });
  }

  for (final reduced in [true, false]) {
    testWidgets('the keyboard folds the hero art, the title stays '
        '(reduced motion: $reduced)', (tester) async {
      await pumpFincy(
        tester,
        _screen(wordmark: true),
        disableAnimations: reduced,
      );
      expect(find.byKey(_art), findsOneWidget);
      expect(find.byType(FirstRunWordmark), findsOneWidget);
      await pumpFincy(
        tester,
        _screen(wordmark: true),
        disableAnimations: reduced,
        viewInsets: const EdgeInsets.only(bottom: 300),
      );
      expect(find.byKey(_art), findsNothing);
      expect(find.byType(FirstRunWordmark), findsNothing);
      expect(find.text('Title'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('body never touches the hero, even when nothing is spare', (
    tester,
  ) async {
    await pumpFincy(tester, _screen(), size: smallPhone, textScale: 2);
    expect(tester.takeException(), isNull);
    final gap =
        tester.getTopLeft(find.text('Body')).dy -
        tester.getBottomLeft(find.byType(FirstRunHero)).dy;
    expect(gap, greaterThanOrEqualTo(Space.s24));
    expect(find.byType(ShaderMask), findsOneWidget, reason: 'soft edges');
  });

  testWidgets('the wordmark repaints with the theme', (tester) async {
    await pumpFincy(tester, const Center(child: FirstRunWordmark()));
    final size = tester.getSize(find.byType(FirstRunWordmark));
    expect(size.width, greaterThan(size.height));
    await pumpFincy(
      tester,
      const Center(child: FirstRunWordmark()),
      dark: false,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a pinned hero starts at the top', (tester) async {
    await pumpFincy(
      tester,
      const Scaffold(
        body: FirstRunContent(
          pinHero: true,
          hero: FirstRunHero(title: 'Pinned'),
          body: [FirstRunLabel('Label')],
        ),
      ),
    );
    expect(tester.getTopLeft(find.text('Pinned')).dy, lessThan(Space.s48));
    expect(find.text('Label'), findsOneWidget);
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

  testWidgets('row, disc and satellite variants build in both tones', (
    tester,
  ) async {
    await pumpFincy(
      tester,
      Scaffold(
        body: Column(
          children: [
            const FirstRunRow(icon: Icons.add, title: 'Icon', body: 'b'),
            const FirstRunRow(number: 2, title: 'Number'),
            for (final tone in FirstRunTone.values)
              FirstRunDisc(icon: Icons.sms, diameter: 80, tone: tone),
            Rings(
              size: 200,
              animate: false,
              satellites: [
                firstRunSatellite(10, 'a', icon: Icons.lock),
                firstRunSatellite(90, 'b', teal: true, value: '+1'),
              ],
            ),
          ],
        ),
      ),
    );
    expect(find.text('Icon'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.byType(FirstRunDisc), findsNWidgets(3));
  });

  testWidgets('Rings hold still with animate false and resume when set', (
    tester,
  ) async {
    Widget rings({required bool animate}) =>
        Scaffold(body: Rings(size: 100, animate: animate));
    await pumpFincy(tester, rings(animate: false), settle: false);
    await tester.pump();
    expect(isStill(tester), isTrue);
    await pumpFincy(tester, rings(animate: true), settle: false);
    await tester.pump(const Duration(seconds: 1));
    expect(isStill(tester), isFalse);
    await pumpFincy(tester, rings(animate: false), settle: false);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(isStill(tester), isTrue);
  });
}
