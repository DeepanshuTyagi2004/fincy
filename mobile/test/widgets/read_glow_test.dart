import 'package:fincy/app/theme/fincy_theme.dart';
import 'package:fincy/app/theme/read_glow_tokens.dart';
import 'package:fincy/widgets/read_glow.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

/// The progress glow (#115): a thin accent line that appears once a read has
/// lasted a moment, sweeps or fills, stays still under reduced motion and is
/// announced once.
void main() {
  Future<void> pump(
    WidgetTester tester, {
    required bool visible,
    double? progress,
    bool reduced = false,
    bool animate = true,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: FincyTheme.dark(),
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: Scaffold(
          body: ReadGlow(
            visible: visible,
            label: 'Updating',
            progress: progress,
            animate: animate,
          ),
        ),
      ),
    ),
  );

  double opacity(WidgetTester tester) =>
      tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity;

  testWidgets('shows after the delay, sweeps, says Updating once, hides', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, visible: true);
    expect(opacity(tester), 0, reason: 'a quick read draws nothing');

    await tester.pump(ReadGlowTokens.showDelay);
    expect(opacity(tester), 1);
    expect(tester.hasRunningAnimations, isTrue);
    final said = tester.takeAnnouncements();
    expect(said, hasLength(1));
    expect(said.single.message, 'Updating');
    expect(said.single.assertiveness, Assertiveness.polite);

    await tester.pump(ReadGlowTokens.sweep);
    expect(tester.takeAnnouncements(), isEmpty, reason: 'not repeated');
    expect(find.bySemanticsLabel('Updating'), findsOneWidget);

    await pump(tester, visible: false);
    await tester.pumpAndSettle();
    expect(opacity(tester), 0);
    expect(find.bySemanticsLabel('Updating'), findsNothing);
    semantics.dispose();
  });

  testWidgets('a read that ends before the delay shows and says nothing', (
    tester,
  ) async {
    await pump(tester, visible: true);
    await pump(tester, visible: false);
    await tester.pump(ReadGlowTokens.showDelay);
    expect(opacity(tester), 0);
    expect(tester.takeAnnouncements(), isEmpty);
  });

  testWidgets('reduced motion draws a still line', (tester) async {
    await pump(tester, visible: true, reduced: true);
    await tester.pump(ReadGlowTokens.showDelay);
    expect(opacity(tester), 1);
    // Settles: nothing keeps moving.
    await tester.pumpAndSettle();
  });

  testWidgets('known progress fills part of the line, still', (tester) async {
    await pump(tester, visible: true, progress: .4);
    await tester.pump(ReadGlowTokens.showDelay);
    await tester.pumpAndSettle();
    expect(opacity(tester), 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sweeps again after a still spell', (tester) async {
    await pump(tester, visible: true, animate: false);
    await tester.pump(ReadGlowTokens.showDelay);
    await tester.pumpAndSettle();
    await pump(tester, visible: true);
    expect(tester.hasRunningAnimations, isTrue);
    await pump(tester, visible: true, animate: false);
    await tester.pumpAndSettle();
  });
}
