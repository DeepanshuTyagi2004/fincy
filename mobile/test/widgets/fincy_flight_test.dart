import 'package:fincy/app/theme/rings_tokens.dart';
import 'package:fincy/widgets/fincy_flight.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

class _From extends StatelessWidget {
  const _From();
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Align(
      alignment: Alignment.topLeft,
      child: FincyFlight.tag(
        'orb',
        child: const SizedBox.square(dimension: 40, child: Text('from')),
      ),
    ),
    floatingActionButton: FloatingActionButton(
      onPressed: () => Navigator.of(context).push(
        PageRouteBuilder<void>(
          transitionDuration: FlightTokens.duration,
          pageBuilder: (_, _, _) => const _To(),
        ),
      ),
    ),
  );
}

class _To extends StatelessWidget {
  const _To();
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Align(
      alignment: Alignment.bottomRight,
      child: FincyFlight.tag(
        'orb',
        child: const SizedBox.square(dimension: 80, child: Text('to')),
      ),
    ),
  );
}

void main() {
  test('FlightTag has value equality and never equals a bare id', () {
    expect(const FlightTag('a'), const FlightTag('a'));
    expect(const FlightTag('a').hashCode, const FlightTag('a').hashCode);
    expect(const FlightTag('a'), isNot(const FlightTag('b')));
    expect(const FlightTag('a').id == 'a', isTrue);
    expect(Object() == const FlightTag('a'), isFalse);
    expect(const FlightTag('a').toString(), 'FlightTag(a)');
  });

  testWidgets('two flights with the same id pair as one Hero tag', (
    tester,
  ) async {
    await pumpFincy(
      tester,
      Scaffold(
        body: Column(
          children: [
            FincyFlight.tag('a', child: const Text('1')),
            FincyFlight.tag('b', child: const Text('2')),
          ],
        ),
      ),
    );
    final tags = tester.widgetList<Hero>(find.byType(Hero)).map((h) => h.tag);
    expect(tags, [const FlightTag('a'), const FlightTag('b')]);
    expect(tags.first, isNot('a'));
  });

  test('the flight is the emphasized 480 ms curve', () {
    expect(FlightTokens.duration, const Duration(milliseconds: 480));
    expect(FlightTokens.curve, const Cubic(.05, .7, .1, 1));
  });

  testWidgets('flies from one screen to the other and lands', (tester) async {
    await pumpFincy(tester, const _From(), settle: false);
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pump();
    await tester.pump(FlightTokens.duration ~/ 4);
    // Mid flight the shuttle sits between the two homes.
    final mid = tester.getTopLeft(find.text('to').first);
    await tester.pumpAndSettle();
    final end = tester.getTopLeft(find.text('to'));
    expect(mid, isNot(end));
    expect(find.text('to'), findsOneWidget);
    // And back.
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pump();
    await tester.pump(FlightTokens.duration ~/ 2);
    await tester.pumpAndSettle();
    expect(find.text('from'), findsOneWidget);
  });

  testWidgets('the rect tween eases on the emphasized curve', (tester) async {
    await pumpFincy(
      tester,
      Scaffold(body: FincyFlight.tag('t', child: SizedBox())),
    );
    final hero = tester.widget<Hero>(find.byType(Hero));
    const a = Rect.fromLTWH(0, 0, 10, 10);
    const b = Rect.fromLTWH(100, 0, 10, 10);
    final tween = hero.createRectTween!(a, b);
    expect(
      tween.transform(0.5)!.left,
      closeTo(100 * FlightTokens.curve.transform(.5), .001),
    );
  });

  testWidgets('reduced motion: no travel, fade in', (tester) async {
    await pumpFincy(
      tester,
      Scaffold(body: FincyFlight.tag('t', child: Text('x'))),
      disableAnimations: true,
    );
    final hero = tester.widget<Hero>(find.byType(Hero));
    const a = Rect.fromLTWH(0, 0, 10, 10);
    const b = Rect.fromLTWH(100, 0, 10, 10);
    expect(hero.createRectTween!(a, b).transform(.2), b);
  });

  testWidgets('reduced motion flight fades the destination', (tester) async {
    await pumpFincy(tester, const _From(), disableAnimations: true);
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pump();
    await tester.pump(FlightTokens.duration ~/ 4);
    expect(find.byType(FadeTransition), findsWidgets);
    await tester.pumpAndSettle();
    expect(find.text('to'), findsOneWidget);
  });
}
