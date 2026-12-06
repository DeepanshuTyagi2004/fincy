import 'package:fincy/widgets/fincy_bottom_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

Widget _opener({
  String? title,
  Widget? content,
  void Function(String?)? onResult,
}) => Scaffold(
  body: Builder(
    builder: (context) => TextButton(
      onPressed: () async {
        final result = await showFincyBottomSheet<String>(
          context,
          title: title,
          builder: (context) =>
              content ??
              TextButton(
                onPressed: () => Navigator.of(context).pop('done'),
                child: const Text('Save'),
              ),
        );
        onResult?.call(result);
      },
      child: const Text('Open'),
    ),
  ),
);

void main() {
  testWidgets('rises, shows title and content, returns a result', (
    tester,
  ) async {
    String? result;
    await pumpFincy(
      tester,
      _opener(title: 'Categorise', onResult: (r) => result = r),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Categorise'), findsOneWidget);
    expect(find.byType(FincyBottomSheet), findsOneWidget);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(result, 'done');
    expect(find.byType(FincyBottomSheet), findsNothing);
  });

  testWidgets('without a title', (tester) async {
    await pumpFincy(tester, _opener());
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Save'), findsOneWidget);
  });

  testWidgets('reduced motion: sheet is up after one frame', (tester) async {
    await pumpFincy(
      tester,
      _opener(title: 'Categorise'),
      disableAnimations: true,
    );
    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Categorise'), findsOneWidget);
    expect(find.byType(FincyBottomSheet), findsOneWidget);
  });

  testWidgets('keeps content clear of the keyboard and the home indicator', (
    tester,
  ) async {
    await pumpFincy(
      tester,
      _opener(),
      padding: notch,
      viewInsets: const EdgeInsets.only(bottom: 300),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.text('Save')).bottom,
      lessThanOrEqualTo(844 - 300),
    );
    expect(tester.takeException(), isNull);
  });

  for (final dark in [true, false]) {
    testWidgets('tall content scrolls at 2.0 / 320x568 / notch (dark: $dark)', (
      tester,
    ) async {
      await pumpFincy(
        tester,
        _opener(
          title: 'Split a payment between friends and family',
          content: Column(
            children: [
              for (var i = 0; i < 20; i++)
                Text('Option number $i for the split'),
            ],
          ),
        ),
        dark: dark,
        textScale: 2,
        size: smallPhone,
        padding: notch,
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(SingleChildScrollView), findsWidgets);
    });
  }
}
