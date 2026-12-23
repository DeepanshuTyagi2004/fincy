import 'package:fincy/app/theme/fincy_colors.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

Widget _button({
  VoidCallback? onPressed,
  FincyButtonKind kind = FincyButtonKind.primary,
  String label = 'Allow SMS access',
  IconData? icon,
  bool expand = true,
  bool loading = false,
}) => Scaffold(
  body: Center(
    child: FincyButton(
      label: label,
      onPressed: onPressed,
      kind: kind,
      icon: icon,
      expand: expand,
      loading: loading,
    ),
  ),
);

double _scale(WidgetTester tester) =>
    tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale;

void main() {
  _busyTests();
  for (final dark in [true, false]) {
    final colors = dark ? FincyColors.dark : FincyColors.light;
    final clear = colors.page.withValues(alpha: 0);
    final looks = {
      FincyButtonKind.primary: (colors.text, colors.text, colors.page),
      FincyButtonKind.secondary: (clear, colors.faint, colors.text),
      FincyButtonKind.outline: (clear, colors.text, colors.text),
      FincyButtonKind.text: (clear, clear, colors.text),
      FincyButtonKind.destructive: (clear, colors.faint, colors.danger),
    };
    for (final MapEntry(key: kind, value: (fill, line, ink)) in looks.entries) {
      testWidgets('$kind fill, outline and label (dark: $dark)', (
        tester,
      ) async {
        await pumpFincy(
          tester,
          _button(onPressed: () {}, kind: kind),
          dark: dark,
        );
        final box = tester
            .widgetList<DecoratedBox>(
              find.descendant(
                of: find.byType(FincyButton),
                matching: find.byType(DecoratedBox),
              ),
            )
            .map((d) => d.decoration)
            .whereType<ShapeDecoration>()
            .single;
        expect(box.color, fill);
        expect((box.shape as RoundedRectangleBorder).side.color, line);
        expect(
          tester.widget<Text>(find.text('Allow SMS access')).style!.color,
          ink,
        );
      });
    }
  }

  testWidgets('keyboard focus draws a ring and enter presses it', (
    tester,
  ) async {
    var taps = 0;
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    await pumpFincy(tester, _button(onPressed: () => taps++));
    Iterable<Border> rings() => tester
        .widgetList<DecoratedBox>(find.byType(DecoratedBox))
        .where((d) => d.position == DecorationPosition.foreground)
        .map((d) => (d.decoration as BoxDecoration).border)
        .whereType<Border>();
    expect(rings(), isEmpty);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(rings().single.top.color, FincyColors.dark.text);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(taps, 1);
  });

  testWidgets('a disabled outline button is dimmed', (tester) async {
    await pumpFincy(tester, _button(kind: FincyButtonKind.outline));
    expect(tester.widget<Opacity>(find.byType(Opacity).first).opacity, .4);
  });

  testWidgets('destructive uses the error colour on a clear fill', (
    tester,
  ) async {
    await pumpFincy(
      tester,
      _button(onPressed: () {}, kind: FincyButtonKind.destructive),
    );
    final text = tester.widget<Text>(find.text('Allow SMS access'));
    expect(text.style!.color, FincyColors.dark.danger);
  });

  testWidgets('tap calls back; target is at least 50 dp tall', (tester) async {
    var taps = 0;
    await pumpFincy(tester, _button(onPressed: () => taps++));
    await tester.tap(find.text('Allow SMS access'));
    expect(taps, 1);
    expect(
      tester.getSize(find.byType(FincyButton)).height,
      greaterThanOrEqualTo(50),
    );
    expect(tester.getSize(find.byType(FincyButton)).width, 390);
  });

  testWidgets('null onPressed disables it', (tester) async {
    await pumpFincy(tester, _button());
    expect(tester.widget<Opacity>(find.byType(Opacity).first).opacity, .4);
    await tester.tap(find.text('Allow SMS access'), warnIfMissed: false);
    await tester.pump();
    expect(_scale(tester), 1);
  });

  testWidgets('pressed scales to 0.96, released goes back', (tester) async {
    await pumpFincy(tester, _button(onPressed: () {}));
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Allow SMS access')),
    );
    await tester.pump(const Duration(milliseconds: 150));
    expect(_scale(tester), .96);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(_scale(tester), 1);
  });

  testWidgets('reduced motion: no scale on press', (tester) async {
    await pumpFincy(tester, _button(onPressed: () {}), disableAnimations: true);
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Allow SMS access')),
    );
    await tester.pump();
    expect(_scale(tester), 1);
    await gesture.up();
  });

  for (final dark in [true, false]) {
    for (final kind in FincyButtonKind.values) {
      testWidgets('$kind renders in ${dark ? 'dark' : 'light'}', (
        tester,
      ) async {
        await pumpFincy(
          tester,
          _button(onPressed: () {}, kind: kind, icon: Icons.sms_outlined),
          dark: dark,
        );
        expect(find.byIcon(Icons.sms_outlined), findsOneWidget);
        expect(find.text('Allow SMS access'), findsOneWidget);
      });
    }
  }

  testWidgets('expand false hugs its label inside a row', (tester) async {
    await pumpFincy(
      tester,
      Scaffold(
        body: Row(
          children: [FincyButton(label: 'Go', onPressed: () {}, expand: false)],
        ),
      ),
    );
    expect(tester.getSize(find.byType(FincyButton)).width, lessThan(390));
  });

  testWidgets('long label wraps at 320 wide, scale 2.0, notch', (tester) async {
    await pumpFincy(
      tester,
      _button(
        onPressed: () {},
        label: 'Allow SMS access so Fincy can read your bank messages',
        icon: Icons.sms_outlined,
      ),
      textScale: 2,
      size: smallPhone,
      padding: notch,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('loading shows a spinner, swaps the icon and ignores taps', (
    tester,
  ) async {
    var taps = 0;
    await pumpFincy(
      tester,
      _button(onPressed: () => taps++, icon: Icons.check, loading: true),
      settle: false,
    );
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byIcon(Icons.check), findsNothing);
    await tester.tap(find.text('Allow SMS access'));
    expect(taps, 0);
  });

  testWidgets('not loading has no spinner and taps work', (tester) async {
    var taps = 0;
    await pumpFincy(tester, _button(onPressed: () => taps++));
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.tap(find.text('Allow SMS access'));
    expect(taps, 1);
  });
}

void _busyTests() {
  testWidgets('busy shows a spinner, full strength, and ignores taps', (
    tester,
  ) async {
    var taps = 0;
    await pumpFincy(
      tester,
      Scaffold(
        body: FincyButton(label: 'Trying', busy: true, onPressed: () => taps++),
      ),
      settle: false,
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.text('Trying'));
    expect(taps, 0);
    expect(tester.widget<Opacity>(find.byType(Opacity).first).opacity, 1);
  });

  testWidgets('busy under reduced motion shows no spinner', (tester) async {
    await pumpFincy(
      tester,
      Scaffold(
        body: FincyButton(label: 'Trying', busy: true, onPressed: () {}),
      ),
      disableAnimations: true,
    );
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });
}
