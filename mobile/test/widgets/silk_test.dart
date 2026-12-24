import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:fincy/app/providers.dart';
import 'package:fincy/app/theme/pigments.dart';
import 'package:fincy/widgets/paper_grain.dart';
import 'package:fincy/widgets/silk.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

SilkPainter _painter(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((c) => c.painter)
    .whereType<SilkPainter>()
    .single;

void main() {
  tearDown(() {
    SilkShader.loader = SilkShader.assetLoader;
    SilkShader.reset();
  });

  test('a flow is never plain and never the last one again', () {
    SilkFlow.random = math.Random(1);
    addTearDown(() => SilkFlow.random = math.Random());
    var last = SilkFlow.next();
    final seen = {last};
    for (var i = 0; i < 200; i++) {
      final next = SilkFlow.next();
      expect(next, isNot(last));
      seen.add(last = next);
    }
    expect(seen, {...SilkFlow.values}..remove(SilkFlow.plain));
  });

  testWidgets('the shader compiles, loads and takes every uniform', (
    tester,
  ) async {
    final program = await tester.runAsync(SilkShader.assetLoader);
    SilkShader.loader = () async => program!;
    final seen = <SilkFlow>{};
    for (var i = 0; i < 60; i++) {
      await tester.pumpWidget(const SizedBox());
      await pumpFincy(tester, Silk(flowing: i > 0), dark: i.isEven);
      expect(_painter(tester).shader, isNotNull);
      expect(tester.takeException(), isNull);
      seen.add(_painter(tester).flow);
    }
    expect(seen, SilkFlow.values.toSet());
  });

  testWidgets('a card keeps its flow until the app was away', (tester) async {
    await pumpFincy(tester, const Silk(flowing: true));
    final first = _painter(tester).flow;
    await pumpFincy(tester, const Silk(flowing: true, strength: .4));
    expect(_painter(tester).flow, first);
    for (final state in const [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump();
    expect(_painter(tester).flow, isNot(first));
  });

  testWidgets('a shader that fails to load draws the gradient', (tester) async {
    SilkShader.loader = () => Future<ui.FragmentProgram>.error('no shader');
    await pumpFincy(tester, const Silk(cover: true, child: Text('hello')));
    expect(_painter(tester).shader, isNull);
    expect(find.text('hello'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('it moves, and holds still under reduced motion', (tester) async {
    await pumpFincy(tester, const Silk(animate: true), settle: false);
    final start = _painter(tester).time.value;
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    expect(_painter(tester).time.value, greaterThan(start));

    await pumpFincy(tester, const Silk(animate: true), disableAnimations: true);
    expect(isStill(tester), isTrue);
  });

  testWidgets('by default it follows ambientMotionProvider', (tester) async {
    for (final ambient in [true, false]) {
      await tester.pumpWidget(const SizedBox());
      await pumpFincy(
        tester,
        ProviderScope(
          overrides: [ambientMotionProvider.overrideWithValue(ambient)],
          child: const Silk(),
        ),
        settle: false,
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(isStill(tester), !ambient);
    }
  });

  testWidgets('it stops while covered or scrolled off screen', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await pumpFincy(
      tester,
      Scaffold(
        body: SingleChildScrollView(
          controller: scroll,
          child: const Column(
            children: [
              SizedBox(height: 100, child: Silk(animate: true)),
              SizedBox(height: 3000),
            ],
          ),
        ),
      ),
      settle: false,
    );
    scroll.jumpTo(2000);
    await tester.pumpAndSettle();
    expect(isStill(tester), isTrue);
    scroll.jumpTo(0);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(isStill(tester), isFalse);

    showDialog<void>(
      context: tester.element(find.byType(Silk)),
      builder: (_) => const SizedBox(),
    );
    await tester.pumpAndSettle();
    expect(isStill(tester), isTrue);
  });

  testWidgets('paper has a grain that takes no touches; ink has none', (
    tester,
  ) async {
    var taps = 0;
    final page = PaperGrain(
      child: Scaffold(
        body: Center(
          child: TextButton(onPressed: () => taps++, child: const Text('tap')),
        ),
      ),
    );
    Finder grain() => find.byWidgetPredicate(
      (w) => w is CustomPaint && w.foregroundPainter is PaperGrainPainter,
    );
    await pumpFincy(tester, page, dark: false);
    expect(grain(), findsOneWidget);
    await tester.tap(find.text('tap'));
    expect(taps, 1);
    expect(tester.takeException(), isNull);

    await pumpFincy(tester, page);
    expect(grain(), findsNothing);
    expect(Pigments.of('food'), Pigments.of('food/cafe'));
  });
}
