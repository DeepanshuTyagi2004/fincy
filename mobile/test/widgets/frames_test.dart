import 'package:fincy/app/theme/fincy_colors.dart';
import 'package:fincy/app/theme/frame_tokens.dart';
import 'package:fincy/app/theme/tokens.dart';
import 'package:fincy/widgets/confirm_dialog.dart';
import 'package:fincy/widgets/fincy_banner.dart';
import 'package:fincy/widgets/fincy_bottom_sheet.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:fincy/widgets/fincy_wave.dart';
import 'package:fincy/widgets/hint_bubble.dart';
import 'package:fincy/widgets/silk.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';
import '../support/shoot.dart';

const _noop = _nothing;
void _nothing() {}

Widget _banners() => Scaffold(
  body: SingleChildScrollView(
    child: Column(
      children: [
        for (final style in FincyBannerStyle.values)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.s12),
            child: FincyBanner(
              style: style,
              title: '₹480 came in without a message from your bank account',
              detail: 'slice account, 20 to 21 December.',
              actionLabel: 'Check it',
              onAction: _noop,
              dismissLabel: 'Not now',
              onDismiss: _noop,
            ),
          ),
        const Center(child: HintBubble('Swipe right for yes, left for later')),
        const FincyWave(),
      ],
    ),
  ),
);

Widget _opener(void Function(BuildContext) open) => Scaffold(
  body: Builder(
    builder: (context) => TextButton(
      onPressed: () => open(context),
      child: const Text('Open'),
    ),
  ),
);

void main() {
  for (final dark in [true, false]) {
    final theme = dark ? 'ink' : 'paper';

    testWidgets('banners, hint and wave draw ($theme)', (tester) async {
      await pumpFincy(tester, _banners(), dark: dark, disableAnimations: true);
      expect(tester.takeException(), isNull);
      expect(find.text('Check it'), findsNWidgets(4));
      // The strip puts it away with a button, the others with the words.
      expect(find.text('Not now'), findsNWidgets(3));
      expect(find.byTooltip('Not now'), findsOneWidget);
      expect(find.byType(Silk), findsOneWidget);
      await shoot(tester, 'banners-$theme');
    });

    testWidgets('banners fit 320 wide at 2.0 text ($theme)', (tester) async {
      await pumpFincy(
        tester,
        _banners(),
        dark: dark,
        textScale: 2,
        size: smallPhone,
        disableAnimations: true,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('the dialog sits at the foot, confirm first ($theme)', (
      tester,
    ) async {
      bool? answer;
      await pumpFincy(
        tester,
        _opener(
          (context) async => answer = await confirmDestructive(
            context,
            title: 'Delete this payment?',
            message: 'It leaves your totals. The bank message stays.',
            confirmLabel: 'Delete',
            cancelLabel: 'Keep',
          ),
        ),
        dark: dark,
        padding: notch,
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await shoot(tester, 'dialog-$theme');
      final dialog = tester.getRect(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.byType(Material),
        ).first,
      );
      expect(dialog.left, FrameTokens.dialogMargin);
      expect(dialog.right, 390 - FrameTokens.dialogMargin);
      expect(dialog.bottom, 844 - 34 - FrameTokens.dialogMargin);
      expect(
        tester.getCenter(find.text('Delete')).dx,
        lessThan(tester.getCenter(find.text('Keep')).dx),
      );
      // The red reads on the inverted card: it is the other theme's.
      final other = dark ? FincyColors.light : FincyColors.dark;
      expect(tester.widget<Text>(find.text('Delete')).style!.color, other.error);
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(answer, isTrue);
    });

    testWidgets('the dialog scrolls at 2.0 on 320x568 ($theme)', (
      tester,
    ) async {
      bool? answer;
      await pumpFincy(
        tester,
        _opener(
          (context) async => answer = await confirmDestructive(
            context,
            title: 'Delete your whole account?',
            message:
                'Your splits and groups go. Payments on this phone stay where '
                'they are.',
            confirmLabel: 'Delete account',
            cancelLabel: 'Keep it',
          ),
        ),
        dark: dark,
        textScale: 2,
        size: smallPhone,
        padding: notch,
        disableAnimations: true,
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Keep it'));
      await tester.tap(find.text('Keep it'));
      await tester.pumpAndSettle();
      expect(answer, isFalse);
    });

    testWidgets('the sheet floats clear of the edges and closes ($theme)', (
      tester,
    ) async {
      await pumpFincy(
        tester,
        _opener(
          (context) => showFincyBottomSheet<void>(
            context,
            title: 'What was it for?',
            builder: (context) => Column(
              children: [
                const TextField(),
                FincyButton(label: 'Save', onPressed: () {}),
              ],
            ),
          ),
        ),
        dark: dark,
        padding: notch,
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await shoot(tester, 'sheet-$theme');
      final card = tester.getRect(
        find
            .descendant(
              of: find.byType(FincyBottomSheet),
              matching: find.byType(ClipRRect),
            )
            .first,
      );
      expect(card.left, FrameTokens.sheetMargin);
      expect(card.right, 390 - FrameTokens.sheetMargin);
      expect(card.bottom, 844 - FrameTokens.sheetMargin);
      // The button stays above the home indicator.
      expect(
        tester.getRect(find.byType(FincyButton)).bottom,
        lessThanOrEqualTo(844 - 34),
      );
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.byType(FincyBottomSheet), findsNothing);
    });

    testWidgets('the sheet rides above the keyboard at 320 and 2.0 ($theme)', (
      tester,
    ) async {
      await pumpFincy(
        tester,
        _opener(
          (context) => showFincyBottomSheet<void>(
            context,
            title: 'Name',
            builder: (context) => const TextField(),
          ),
        ),
        dark: dark,
        textScale: 2,
        size: smallPhone,
        padding: notch,
        viewInsets: const EdgeInsets.only(bottom: 250),
        disableAnimations: true,
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        tester.getRect(find.byType(TextField)).bottom,
        lessThanOrEqualTo(568 - 250),
      );
    });
  }

  testWidgets('the wave moves, and holds still under reduced motion', (
    tester,
  ) async {
    await pumpFincy(
      tester,
      const Scaffold(body: Center(child: FincyWave())),
      settle: false,
    );
    await tester.pump(const Duration(seconds: 1));
    expect(isStill(tester), isFalse);
    await pumpFincy(
      tester,
      const Scaffold(body: Center(child: FincyWave())),
      disableAnimations: true,
    );
    expect(isStill(tester), isTrue);
  });
}
