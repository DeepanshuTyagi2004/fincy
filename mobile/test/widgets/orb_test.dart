import 'package:fincy/app/theme/orb_tokens.dart';
import 'package:fincy/widgets/orb.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

OrbPainter _painter(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((c) => c.painter)
    .whereType<OrbPainter>()
    .single;

Future<void> _pumpOrb(
  WidgetTester tester,
  Widget orb, {
  bool reduced = false,
}) async {
  await tester.runAsync(() async {
    await pumpFincy(
      tester,
      Center(child: orb),
      settle: false,
      disableAnimations: reduced,
    );
    await OrbShader.program();
  });
  await tester.pump();
}

void main() {
  tearDown(() {
    OrbShader.loader = () => throw StateError('reset');
    OrbShader.reset();
  });

  test('hue and seed are stable per id, me is violet, guest is pearl', () {
    expect(orbHueFor('+919800000001'), orbHueFor('+919800000001'));
    expect(orbSeedFor('+919800000001'), orbSeedFor('+919800000001'));
    expect(orbHueFor('me'), OrbHue.violet);
    expect(orbHueFor('guest'), OrbHue.pearl);
    final hues = {for (var i = 0; i < 200; i++) orbHueFor('id$i')};
    expect(hues, hasLength(OrbHue.values.length));
    // Values computed with the prototype's idHash, orbHue and orbSeed.
    expect(orbHueFor('rohan'), OrbHue.cyan);
    expect(orbSeedFor('rohan'), closeTo(21.16, 1e-9));
    expect(orbHueFor('+919800000001'), OrbHue.fuchsia);
    expect(orbSeedFor('+919800000001'), closeTo(75.45, 1e-9));
  });

  testWidgets('draws with the shader and uses the hue override', (t) async {
    OrbShader.reset();
    // Real asset load.
    OrbShader.loader = OrbShader.assetLoader;
    await _pumpOrb(t, const Orb(id: 'me', size: 48, hue: OrbHue.rose));
    final p = _painter(t);
    expect(p.shader, isNotNull);
    expect(p.hue, OrbHue.rose);
    await t.pump(const Duration(milliseconds: 300));
  });

  testWidgets('reduced motion paints the shader at its fixed frame', (t) async {
    OrbShader.reset();
    OrbShader.loader = OrbShader.assetLoader;
    await _pumpOrb(t, const Orb(id: 'rohan', size: 48), reduced: true);
    expect(_painter(t).shader, isNotNull);
    expect(_painter(t).frame.stillTime, greaterThan(0));
    expect(t.binding.transientCallbackCount, 0);
  });

  testWidgets('falls back to a static sphere when the shader fails', (t) async {
    OrbShader.loader = () => Future.error(StateError('no shader'));
    OrbShader.reset();
    await _pumpOrb(t, const Orb(id: 'rohan', size: 48));
    expect(_painter(t).shader, isNull);
    await t.pump(const Duration(milliseconds: 100));
    expect(t.takeException(), isNull);
  });

  testWidgets('reduced motion runs no ticker and is a fixed frame', (t) async {
    OrbShader.loader = () => Future.error(StateError('no shader'));
    OrbShader.reset();
    await _pumpOrb(
      t,
      const Orb(id: 'rohan', size: 48, state: OrbState.over),
      reduced: true,
    );
    expect(t.binding.transientCallbackCount, 0);
    expect(_painter(t).animated, isFalse);
    expect(_painter(t).frame.energy, OrbState.over.flow.energy);
    // A state change snaps and still runs no ticker.
    await _pumpOrb(
      t,
      const Orb(id: 'rohan', size: 48, state: OrbState.pay),
      reduced: true,
    );
    expect(_painter(t).frame.energy, OrbState.pay.flow.energy);
    expect(_painter(t).frame.scale, 1);
    expect(t.binding.transientCallbackCount, 0);
  });

  testWidgets('animated orb ticks; pay swells to 1.08 then returns to calm', (
    t,
  ) async {
    OrbShader.loader = () => Future.error(StateError('no shader'));
    OrbShader.reset();
    Widget orb(OrbState s) => Orb(id: 'rohan', size: 48, state: s);
    await _pumpOrb(t, orb(OrbState.calm));
    expect(t.binding.transientCallbackCount, greaterThan(0));
    expect(_painter(t).animated, isTrue);
    await _pumpOrb(t, orb(OrbState.pay));
    await t.pump(const Duration(milliseconds: 1));
    await t.pump(const Duration(milliseconds: 450));
    expect(_painter(t).frame.scale, closeTo(OrbTokens.swellScale, .01));
    for (var i = 0; i < 40; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    final f = _painter(t).frame;
    expect(f.scale, 1);
    expect(f.energy, closeTo(OrbState.calm.flow.energy, .02));
    expect(f.petals, closeTo(OrbState.calm.flow.petals, .02));
  });

  testWidgets('premium swells then returns to calm', (t) async {
    OrbShader.loader = () => Future.error(StateError('no shader'));
    OrbShader.reset();
    await _pumpOrb(t, const Orb(id: 'a', size: 48));
    await _pumpOrb(t, const Orb(id: 'a', size: 48, state: OrbState.premium));
    await t.pump(const Duration(milliseconds: 1));
    await t.pump(const Duration(milliseconds: 450));
    expect(_painter(t).frame.scale, closeTo(OrbTokens.swellScale, .01));
    for (var i = 0; i < 60; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(_painter(t).frame.scale, 1);
    expect(_painter(t).frame.energy, closeTo(OrbState.calm.flow.energy, .02));
  });

  testWidgets('flow clock advances after reduced motion turns off', (t) async {
    OrbShader.loader = () => Future.error(StateError('no shader'));
    OrbShader.reset();
    const orb = Orb(id: 'rohan', size: 48);
    await _pumpOrb(t, orb);
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    await _pumpOrb(t, orb, reduced: true);
    expect(t.binding.transientCallbackCount, 0);
    await _pumpOrb(t, orb);
    await t.pump(const Duration(milliseconds: 50));
    final before = _painter(t).frame.clock;
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(_painter(t).frame.clock, greaterThan(before));
  });

  testWidgets('a throwing loader falls back', (t) async {
    OrbShader.loader = () => throw StateError('sync');
    OrbShader.reset();
    await _pumpOrb(t, const Orb(id: 'a', size: 48));
    expect(_painter(t).shader, isNull);
  });

  testWidgets('over stays over; payday keeps its flow after the swell', (
    t,
  ) async {
    OrbShader.loader = () => Future.error(StateError('no shader'));
    OrbShader.reset();
    await _pumpOrb(t, const Orb(id: 'a', size: 48, state: OrbState.payday));
    for (var i = 0; i < 60; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(_painter(t).frame.energy, closeTo(OrbState.payday.flow.energy, .02));
  });

  testWidgets('semantics: label when given, hidden otherwise', (t) async {
    OrbShader.loader = () => Future.error(StateError('no shader'));
    OrbShader.reset();
    final handle = t.ensureSemantics();
    await _pumpOrb(t, const Orb(id: 'rohan', size: 48, label: 'Rohan'));
    expect(find.bySemanticsLabel('Rohan'), findsOneWidget);
    await _pumpOrb(t, const Orb(id: 'rohan', size: 48));
    expect(find.bySemanticsLabel('Rohan'), findsNothing);
    handle.dispose();
  });
}
