import 'package:fincy/app/theme/fincy_colors.dart';
import 'package:fincy/app/theme/home_tokens.dart';
import 'package:fincy/app/theme/tokens.dart';
import 'package:fincy/widgets/fincy_card.dart';
import 'package:fincy/features/shell/fincy_snack.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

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
  testWidgets('a tall screen lifts the note above the nav bar', (tester) async {
    final snack = await _show(tester, const Size(390, 844));
    expect((snack.margin! as EdgeInsets).bottom, ShellTokens.snackLift);
  });

  testWidgets('a short screen lifts it less so it stays on screen', (
    tester,
  ) async {
    const height = 400.0;
    final snack = await _show(tester, const Size(320, height));
    expect((snack.margin! as EdgeInsets).bottom, height * snackMaxLiftShare);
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
