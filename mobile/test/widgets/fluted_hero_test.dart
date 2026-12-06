import 'package:fincy/widgets/fluted_hero.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

const _hero = Scaffold(
  body: FlutedHero(child: Center(child: Text('Hero card'))),
);

double _drift(WidgetTester tester) => tester
    .widgetList<FractionalTranslation>(
      find.descendant(
        of: find.byType(FlutedHero),
        matching: find.byType(FractionalTranslation),
      ),
    )
    .first
    .translation
    .dx;

void main() {
  for (final dark in [true, false]) {
    testWidgets('shows the ${dark ? 'dark' : 'light'} art behind its child', (
      tester,
    ) async {
      await pumpFincy(tester, _hero, dark: dark, settle: false);
      await tester.pump();
      final image = tester.widget<Image>(find.byType(Image));
      expect(
        (image.image as AssetImage).assetName,
        'assets/images/hero_${dark ? 'dark' : 'light'}.png',
      );
      expect(find.text('Hero card'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('drifts slowly while motion is allowed', (tester) async {
    await pumpFincy(tester, _hero, settle: false);
    expect(_drift(tester), 0);
    await tester.pump(const Duration(seconds: 5));
    expect(tester.binding.hasScheduledFrame, isTrue);
    expect(_drift(tester), isNot(0));
  });

  testWidgets('reduced motion: art stays put and nothing runs', (tester) async {
    await pumpFincy(tester, _hero, disableAnimations: true);
    await tester.pump(const Duration(seconds: 5));
    expect(_drift(tester), 0);
    expect(isStill(tester), isTrue);
  });

  testWidgets('motion turning off mid-session stops the drift', (tester) async {
    await pumpFincy(tester, _hero, settle: false);
    await tester.pump(const Duration(seconds: 5));
    await pumpFincy(tester, _hero, disableAnimations: true, settle: false);
    await tester.pump();
    expect(_drift(tester), 0);
    expect(isStill(tester), isTrue);
  });

  testWidgets('animate: false holds the art still, true lets it drift', (
    tester,
  ) async {
    Widget hero({required bool animate}) => Scaffold(
      body: FlutedHero(animate: animate, child: const Text('Hero card')),
    );
    await pumpFincy(tester, hero(animate: true), settle: false);
    await tester.pump(const Duration(seconds: 5));
    expect(_drift(tester), isNot(0));
    await pumpFincy(tester, hero(animate: false), settle: false);
    await tester.pump();
    expect(_drift(tester), 0);
    expect(isStill(tester), isTrue);
    await pumpFincy(tester, hero(animate: true), settle: false);
    await tester.pump(const Duration(seconds: 5));
    expect(_drift(tester), isNot(0));
  });

  testWidgets('is one faded layer: one mask, art clipped inside it', (
    tester,
  ) async {
    await pumpFincy(tester, _hero, settle: false);
    await tester.pump();
    final hero = find.byType(FlutedHero);
    final mask = find.descendant(of: hero, matching: find.byType(ShaderMask));
    expect(mask, findsOneWidget);
    expect(
      find.descendant(of: hero, matching: find.byType(Image)),
      findsOneWidget,
    );
    // The zoomed art may not overflow the mask as an unfaded strip.
    final clip = find.descendant(of: mask, matching: find.byType(ClipRect));
    expect(clip, findsOneWidget);
    expect(
      find.descendant(of: clip, matching: find.byType(Image)),
      findsOneWidget,
    );
    expect(tester.widget<ShaderMask>(mask).blendMode, BlendMode.dstIn);
  });

  testWidgets('fits 320 x 568 at text scale 2.0 with a notch', (tester) async {
    await pumpFincy(
      tester,
      _hero,
      textScale: 2,
      size: smallPhone,
      padding: notch,
      settle: false,
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
