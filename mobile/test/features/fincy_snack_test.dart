import 'package:fincy/app/theme/fincy_colors.dart';
import 'package:fincy/app/theme/home_tokens.dart';
import 'package:fincy/app/theme/tokens.dart';
import 'package:fincy/widgets/fincy_scaffold.dart';
import 'package:fincy/features/shell/fincy_snack.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

final _bar = find.byKey(const ValueKey('snack-bar'));

/// Shows a snack on a [FincyScaffold] with a bottom [inset] (the home
/// indicator) and, when [navHeight] is set, a floating nav bar.
Future<void> _showOnFrame(
  WidgetTester tester,
  Size size, {
  required double inset,
  double? navHeight,
  double textScale = 1,
  String message = 'Saved',
}) async {
  await pumpFincy(
    tester,
    FincyScaffold(
      bottomNav: navHeight == null ? null : SizedBox(height: navHeight),
      body: Builder(
        builder: (context) => TextButton(
          onPressed: () =>
              showFincySnack(ScaffoldMessenger.of(context), message),
          child: const Text('go'),
        ),
      ),
    ),
    size: size,
    padding: EdgeInsets.only(top: 24, bottom: inset),
    textScale: textScale,
    settle: false,
  );
  await tester.pump(); // the nav bar's height is measured
  await tester.pump();
  await tester.tap(find.text('go'));
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

Future<SnackBar> _show(
  WidgetTester tester,
  Size size, {
  String message = 'Saved',
  String? actionLabel,
  VoidCallback? onAction,
  Duration? duration,
  bool showClose = false,
}) async {
  await pumpFincy(
    tester,
    Scaffold(
      body: Builder(
        builder: (context) => TextButton(
          onPressed: () => showFincySnack(
            ScaffoldMessenger.of(context),
            message,
            actionLabel: actionLabel,
            onAction: onAction,
            duration: duration,
            showClose: showClose,
          ),
          child: const Text('go'),
        ),
      ),
    ),
    size: size,
    settle: false,
  );
  await tester.tap(find.text('go'));
  await tester.pump();
  await tester.pump(const Duration(seconds: 1)); // slide-in done
  return tester.widget<SnackBar>(find.byType(SnackBar));
}

void main() {
  testWidgets('without a nav bar it fills the bottom edge', (tester) async {
    const size = Size(360, 780);
    const inset = 24.0;
    await _showOnFrame(tester, size, inset: inset);
    final bar = tester.getRect(_bar);
    // The words stay above the home indicator; the ink runs under it.
    expect(bar.bottom, size.height - inset);
    expect(bar.left, 0);
    expect(bar.right, size.width);
    final under = tester.getRect(
      find
          .descendant(
            of: find.byType(SnackBar),
            matching: find.byType(ColoredBox),
          )
          .first,
    );
    expect(under.bottom, size.height);
  });

  testWidgets('with a nav bar it rests on the nav', (tester) async {
    const size = Size(390, 844);
    const inset = 34.0;
    const nav = 72.0;
    await _showOnFrame(tester, size, inset: inset, navHeight: nav);
    final card = tester.getRect(_bar);
    expect(card.bottom, size.height - inset - nav);
  });

  testWidgets('it publishes its height while it shows', (tester) async {
    await _showOnFrame(tester, const Size(390, 844), inset: 34);
    final card = tester.getRect(_bar);
    expect(fincySnackClearance.value, card.height);
    await tester.pump(ShellTokens.snackDuration);
    await tester.pumpAndSettle();
    expect(fincySnackClearance.value, 0);
  });

  testWidgets('a newer snack keeps the clearance the older one gave up', (
    tester,
  ) async {
    await _showOnFrame(tester, const Size(390, 844), inset: 34);
    final context = tester.element(find.text('go'));
    showFincySnack(
      ScaffoldMessenger.of(context),
      'A much longer second note that needs two lines or more on this phone '
      'so it is taller than the first one was',
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    final card = tester.getRect(_bar);
    expect(fincySnackClearance.value, card.height);
  });

  testWidgets('two equal-height snacks in a row keep the clearance', (
    tester,
  ) async {
    await _showOnFrame(tester, const Size(390, 844), inset: 34);
    final first = fincySnackClearance.value;
    final context = tester.element(find.text('go'));
    showFincySnack(ScaffoldMessenger.of(context), 'Saved');
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(first, greaterThan(0));
    expect(fincySnackClearance.value, first);
  });

  testWidgets('a snack whose height changes re-publishes the clearance', (
    tester,
  ) async {
    await _showOnFrame(
      tester,
      const Size(390, 844),
      inset: 34,
      message: 'One line here, wraps when narrow',
    );
    final before = fincySnackClearance.value;
    tester.view.physicalSize = const Size(240, 844);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final card = tester.getRect(_bar);
    expect(card.height, greaterThan(before));
    expect(fincySnackClearance.value, card.height);
  });

  for (final reduced in [false, true]) {
    testWidgets(
      'a pinned bar rises by the clearance (${reduced ? 'at once' : 'eased'})',
      (tester) async {
        const bar = Key('bar');
        await pumpFincy(
          tester,
          const Scaffold(
            body: Column(
              children: [
                Spacer(),
                FincyBottomBar(child: SizedBox(key: bar, height: 40)),
              ],
            ),
          ),
          disableAnimations: reduced,
          settle: false,
        );
        final rest = tester.getRect(find.byKey(bar)).bottom;
        fincySnackClearance.value = 60;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));
        final bottom = tester.getRect(find.byKey(bar)).bottom;
        expect(bottom, reduced ? rest - 60 : greaterThan(rest - 60));
        await tester.pumpAndSettle();
        expect(tester.getRect(find.byKey(bar)).bottom, rest - 60);
        fincySnackClearance.value = 0;
      },
    );
  }

  for (final drag in <String, Offset>{
    'right': const Offset(400, 0),
    'left': const Offset(-400, 0),
    'down': const Offset(0, 200),
  }.entries) {
    testWidgets('a swipe ${drag.key} dismisses it', (tester) async {
      await _show(tester, const Size(390, 844), actionLabel: 'Undo');
      await tester.drag(_bar, drag.value);
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
    });
  }

  testWidgets('a drag upward does not dismiss it', (tester) async {
    await _show(tester, const Size(390, 844));
    await tester.drag(_bar, const Offset(0, -100));
    await tester.pump();
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('at large text a tall snack still sits above the nav bar', (
    tester,
  ) async {
    await _showOnFrame(
      tester,
      const Size(360, 780),
      inset: 24,
      navHeight: 72,
      textScale: 2,
      message:
          'A long note that wraps to several lines at large text size so '
          'the card gets tall and must still sit above the nav bar',
    );
    final card = tester.getRect(_bar);
    expect(card.bottom, 780 - 24 - 72);
    expect(card.top, greaterThan(0));
  });

  for (final dark in [true, false]) {
    testWidgets(
      'it is a black and brass bar with the message on a clear snackbar '
      '(dark: $dark)',
      (tester) async {
        await pumpFincy(
          tester,
          Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () =>
                    showFincySnack(ScaffoldMessenger.of(context), 'Saved'),
                child: const Text('go'),
              ),
            ),
          ),
          dark: dark,
          settle: false,
        );
        await tester.tap(find.text('go'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        final snack = tester.widget<SnackBar>(find.byType(SnackBar));
        expect(snack.backgroundColor, ShellTokens.snackClear);
        expect(snack.elevation, 0);
        expect(snack.clipBehavior, Clip.none);
        final colors = tester.element(find.text('Saved')).fincyColors;
        expect(tester.widget<ColoredBox>(_bar).color, colors.ask);
        final text = tester.widget<Text>(find.text('Saved'));
        expect(text.maxLines, snackMaxLines);
        expect(text.style!.color, colors.askInk);
      },
    );
  }

  testWidgets('the action hides the snack before it runs onAction', (
    tester,
  ) async {
    await _show(
      tester,
      const Size(390, 844),
      actionLabel: 'Undo',
      onAction: () => throw StateError('boom'),
    );
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
    expect(tester.takeException(), isA<StateError>());
  });

  testWidgets('the action is underlined, 48 dp and runs once', (tester) async {
    var calls = 0;
    await _show(
      tester,
      const Size(390, 844),
      actionLabel: 'Undo',
      onAction: () => calls++,
    );
    final context = tester.element(find.text('Undo'));
    final label = tester.widget<Text>(find.text('Undo'));
    expect(label.style!.color, context.fincyColors.askInk);
    expect(label.style!.decoration, TextDecoration.underline);
    expect(
      tester.getSize(find.widgetWithText(TextButton, 'Undo')).height,
      greaterThanOrEqualTo(Space.minTarget),
    );
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('an action without a callback just closes the snack', (
    tester,
  ) async {
    await _show(tester, const Size(390, 844), actionLabel: 'OK');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('there is no action button without a label', (tester) async {
    await _show(tester, const Size(390, 844));
    expect(find.byType(TextButton), findsOneWidget); // the "go" button only
  });

  testWidgets('it stays 4 s without an action', (tester) async {
    final snack = await _show(tester, const Size(390, 844));
    expect(snack.duration, ShellTokens.snackDuration);
    expect(ShellTokens.snackDuration, const Duration(seconds: 4));
  });

  testWidgets('it stays 6 s with an action', (tester) async {
    final snack = await _show(
      tester,
      const Size(390, 844),
      actionLabel: 'Undo',
    );
    expect(snack.duration, ShellTokens.snackActionDuration);
    expect(ShellTokens.snackActionDuration, const Duration(seconds: 6));
  });

  testWidgets('duration overrides both', (tester) async {
    final snack = await _show(
      tester,
      const Size(390, 844),
      actionLabel: 'Undo',
      duration: const Duration(seconds: 10),
    );
    expect(snack.duration, const Duration(seconds: 10));
  });

  testWidgets('a close button dismisses it', (tester) async {
    await _show(tester, const Size(390, 844), showClose: true);
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('a new snack replaces the one showing instead of queueing', (
    tester,
  ) async {
    var n = 0;
    await pumpFincy(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showFincySnack(
              ScaffoldMessenger.of(context),
              'Snack ${++n}',
              actionLabel: 'Undo',
            ),
            child: const Text('go'),
          ),
        ),
      ),
      settle: false,
    );
    await tester.tap(find.text('go'));
    await tester.pump();
    await tester.tap(find.text('go'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Snack 1'), findsNothing);
    expect(find.text('Snack 2'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(SnackBar), findsNothing);
  });

  group('island', () {
    Future<void> show(
      WidgetTester tester, {
      VoidCallback? onUndo,
      bool dark = true,
      double textScale = 1,
      Size size = const Size(390, 844),
      bool reduced = false,
    }) async {
      await pumpFincy(
        tester,
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showFincyIsland(
                Overlay.of(context, rootOverlay: true),
                'Sorted as groceries',
                actionLabel: 'Undo',
                onAction: onUndo ?? () {},
              ),
              child: const Text('go'),
            ),
          ),
        ),
        dark: dark,
        textScale: textScale,
        size: size,
        padding: notch,
        disableAnimations: reduced,
      );
      await tester.tap(find.text('go'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    final island = find.byKey(const ValueKey('island'));

    testWidgets('drops under the notch and goes by itself', (tester) async {
      await show(tester);
      final rect = tester.getRect(island);
      expect(rect.top, greaterThanOrEqualTo(59));
      expect(rect.center.dx, 195);
      await tester.pump(ShellTokens.snackActionDuration);
      expect(island, findsNothing);
    });

    testWidgets('Undo runs once and closes it', (tester) async {
      var undone = 0;
      await show(tester, onUndo: () => undone++);
      expect(
        tester.getSize(find.widgetWithText(TextButton, 'Undo')).height,
        greaterThanOrEqualTo(Space.minTarget),
      );
      await tester.tap(find.text('Undo'));
      await tester.pump();
      expect(undone, 1);
      expect(island, findsNothing);
    });

    testWidgets('a swipe up dismisses it, and there is only ever one', (
      tester,
    ) async {
      await show(tester);
      await tester.tap(find.text('go'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(island, findsOneWidget);
      await tester.drag(island, const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(island, findsNothing);
    });

    testWidgets('fits 320 wide at 2.0 text, both themes, reduced motion', (
      tester,
    ) async {
      for (final dark in [true, false]) {
        await show(
          tester,
          dark: dark,
          textScale: 2,
          size: smallPhone,
          reduced: true,
        );
        expect(tester.takeException(), isNull);
        expect(tester.hasRunningAnimations, isFalse);
        expect(tester.getRect(island).left, greaterThanOrEqualTo(0));
        await tester.pump(ShellTokens.snackActionDuration);
      }
    });
  });
}
