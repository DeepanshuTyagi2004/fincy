import 'package:fincy/app/theme/fincy_colors.dart';
import 'package:fincy/app/theme/home_tokens.dart';
import 'package:fincy/app/theme/tokens.dart';
import 'package:fincy/widgets/fincy_card.dart';
import 'package:fincy/widgets/fincy_scaffold.dart';
import 'package:fincy/features/shell/fincy_snack.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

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
  testWidgets('without a nav bar it sits the token gap above the inset', (
    tester,
  ) async {
    const size = Size(360, 780);
    const inset = 24.0;
    await _showOnFrame(tester, size, inset: inset);
    final card = tester.getRect(find.byType(FincyCard));
    expect(card.bottom, size.height - inset - ShellTokens.snackGap);
    expect(card.left, ShellTokens.snackGap);
    expect(card.right, size.width - ShellTokens.snackGap);
  });

  testWidgets('with a nav bar it sits the token gap above the nav', (
    tester,
  ) async {
    const size = Size(390, 844);
    const inset = 34.0;
    const nav = 72.0;
    await _showOnFrame(tester, size, inset: inset, navHeight: nav);
    final card = tester.getRect(find.byType(FincyCard));
    expect(card.bottom, size.height - inset - nav - ShellTokens.snackGap);
  });

  testWidgets('it publishes its height plus the gap while it shows', (
    tester,
  ) async {
    await _showOnFrame(tester, const Size(390, 844), inset: 34);
    final card = tester.getRect(find.byType(FincyCard));
    expect(fincySnackClearance.value, card.height + ShellTokens.snackGap);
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
    final card = tester.getRect(find.byType(FincyCard));
    expect(fincySnackClearance.value, card.height + ShellTokens.snackGap);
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
    expect(first, greaterThan(ShellTokens.snackGap));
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
    final card = tester.getRect(find.byType(FincyCard));
    expect(card.height + ShellTokens.snackGap, greaterThan(before));
    expect(fincySnackClearance.value, card.height + ShellTokens.snackGap);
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
      await tester.drag(find.byType(FincyCard), drag.value);
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
    });
  }

  testWidgets('a drag upward does not dismiss it', (tester) async {
    await _show(tester, const Size(390, 844));
    await tester.drag(find.byType(FincyCard), const Offset(0, -100));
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
    final card = tester.getRect(find.byType(FincyCard));
    expect(card.bottom, 780 - 24 - 72 - ShellTokens.snackGap);
    expect(card.top, greaterThan(0));
  });

  testWidgets('it is a lit card with the message, on a clear snackbar', (
    tester,
  ) async {
    final snack = await _show(tester, const Size(390, 844));
    expect(snack.backgroundColor, ShellTokens.snackClear);
    expect(snack.elevation, 0);
    final card = find.ancestor(
      of: find.text('Saved'),
      matching: find.byType(FincyCard),
    );
    expect(card, findsOneWidget);
    final text = tester.widget<Text>(find.text('Saved'));
    final context = tester.element(find.text('Saved'));
    expect(text.maxLines, snackMaxLines);
    expect(
      text.style,
      Theme.of(
        context,
      ).textTheme.bodyMedium!.copyWith(color: context.fincyColors.text),
    );
  });

  testWidgets(
    'the card is raised, radius small, and the snack is not clipped',
    (tester) async {
      final snack = await _show(tester, const Size(390, 844));
      expect(snack.clipBehavior, Clip.none);
      final card = tester.widget<FincyCard>(find.byType(FincyCard));
      expect(card.raised, isTrue);
      expect(card.radius, Radii.small);
      final context = tester.element(find.byType(FincyCard));
      final colors = context.fincyColors;
      final box =
          tester
                  .widget<DecoratedBox>(
                    find
                        .descendant(
                          of: find.byType(FincyCard),
                          matching: find.byType(DecoratedBox),
                        )
                        .first,
                  )
                  .decoration
              as BoxDecoration;
      final gradient = box.gradient! as LinearGradient;
      expect(gradient.colors, [colors.surface2, colors.surface]);
      expect(box.boxShadow, isNotEmpty);
    },
  );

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

  testWidgets('the action shows in the accent, is 48 dp and runs once', (
    tester,
  ) async {
    var calls = 0;
    await _show(
      tester,
      const Size(390, 844),
      actionLabel: 'Undo',
      onAction: () => calls++,
    );
    final context = tester.element(find.text('Undo'));
    final label = tester.widget<Text>(find.text('Undo'));
    expect(label.style!.color, context.fincyColors.accent);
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
}
