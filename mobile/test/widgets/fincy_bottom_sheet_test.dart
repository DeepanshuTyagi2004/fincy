import 'package:fincy/widgets/fincy_bottom_sheet.dart';
import 'package:fincy/widgets/fincy_card.dart';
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

  group('swipe down dismisses', () {
    Widget tall() =>
        Column(children: [for (var i = 0; i < 40; i++) Text('Row number $i')]);

    Future<void> open(
      WidgetTester tester, {
      bool reduced = false,
      void Function(String?)? onResult,
    }) async {
      await pumpFincy(
        tester,
        _opener(title: 'Pick', content: tall(), onResult: onResult),
        disableAnimations: reduced,
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
    }

    final grab = find.byKey(const ValueKey('sheet-grab'));

    testWidgets('a long drag on the handle pops it', (tester) async {
      var popped = 0;
      await open(tester, onResult: (_) => popped++);
      await tester.drag(grab, const Offset(0, 400));
      await tester.pumpAndSettle();
      expect(popped, 1);
      expect(find.byType(FincyBottomSheet), findsNothing);
    });

    testWidgets('a short drag springs back', (tester) async {
      var popped = 0;
      await open(tester, onResult: (_) => popped++);
      final top = tester.getTopLeft(find.byType(FincyCard)).dy;
      await tester.drag(grab, const Offset(0, 60));
      await tester.pump();
      expect(tester.getTopLeft(find.byType(FincyCard)).dy, greaterThan(top));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byType(FincyCard)).dy, top);
      expect(popped, 0);
    });

    testWidgets('a pull down at the top of the content pops it', (
      tester,
    ) async {
      var popped = 0;
      await open(tester, onResult: (_) => popped++);
      await tester.drag(find.text('Row number 3'), const Offset(0, 400));
      await tester.pumpAndSettle();
      expect(popped, 1);
    });

    testWidgets('a drag cancelled past the dismiss point springs back', (
      tester,
    ) async {
      var popped = 0;
      await open(tester, onResult: (_) => popped++);
      final top = tester.getTopLeft(find.byType(FincyCard)).dy;
      final g = await tester.startGesture(tester.getCenter(grab));
      await g.moveBy(const Offset(0, 50));
      await g.moveBy(const Offset(0, 350));
      await tester.pump();
      expect(tester.getTopLeft(find.byType(FincyCard)).dy, greaterThan(top));
      await g.cancel();
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byType(FincyCard)).dy, top);
      expect(popped, 0);
    });

    testWidgets('a short pull at the top springs back', (tester) async {
      var popped = 0;
      await open(tester, onResult: (_) => popped++);
      final top = tester.getTopLeft(find.byType(FincyCard)).dy;
      await tester.drag(find.text('Row number 3'), const Offset(0, 60));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byType(FincyCard)).dy, top);
      expect(popped, 0);
    });

    testWidgets('a pull down while scrolled mid-list only scrolls', (
      tester,
    ) async {
      var popped = 0;
      await open(tester, onResult: (_) => popped++);
      await tester.drag(find.text('Row number 3'), const Offset(0, -300));
      await tester.pumpAndSettle();
      final top = tester.getTopLeft(find.byType(FincyCard)).dy;
      await tester.drag(find.text('Row number 12'), const Offset(0, 100));
      await tester.pumpAndSettle();
      expect(popped, 0);
      expect(tester.getTopLeft(find.byType(FincyCard)).dy, top);
    });

    testWidgets('a cancelled drag springs back', (tester) async {
      var popped = 0;
      await open(tester, onResult: (_) => popped++);
      final top = tester.getTopLeft(find.byType(FincyCard)).dy;
      final g = await tester.startGesture(tester.getCenter(grab));
      await g.moveBy(const Offset(0, 60));
      await g.moveBy(const Offset(0, 60));
      await g.cancel();
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byType(FincyCard)).dy, top);
      expect(popped, 0);
    });

    testWidgets('a fast flick from mid-list that reaches the top stays', (
      tester,
    ) async {
      var popped = 0;
      await open(tester, onResult: (_) => popped++);
      await tester.drag(find.text('Row number 3'), const Offset(0, -150));
      await tester.pumpAndSettle();
      await tester.fling(find.text('Row number 8'), const Offset(0, 200), 3000);
      await tester.pumpAndSettle();
      expect(popped, 0);
      expect(find.byType(FincyBottomSheet), findsOneWidget);
    });

    testWidgets('reversing the finger takes the pull back first', (
      tester,
    ) async {
      await open(tester);
      final top = tester.getTopLeft(find.byType(FincyCard)).dy;
      final row = find.text('Row number 3');
      final rowTop = tester.getTopLeft(row).dy;
      final g = await tester.startGesture(tester.getCenter(row));
      await g.moveBy(const Offset(0, 30));
      await g.moveBy(const Offset(0, 100));
      await g.moveBy(const Offset(0, -60));
      await tester.pump();
      final pull = tester.getTopLeft(find.byType(FincyCard)).dy - top;
      expect(pull, closeTo(40, 5));
      // The content did not scroll: the row moved with the sheet only.
      expect(tester.getTopLeft(row).dy - rowTop, closeTo(pull, 2));
      await g.up();
      await tester.pumpAndSettle();
    });

    testWidgets('a fling down on the handle pops it', (tester) async {
      var popped = 0;
      await open(tester, onResult: (_) => popped++);
      await tester.fling(grab, const Offset(0, 60), 1500);
      await tester.pumpAndSettle();
      expect(popped, 1);
    });

    testWidgets('a fling down at the top of the content pops it', (
      tester,
    ) async {
      var popped = 0;
      await open(tester, onResult: (_) => popped++);
      await tester.fling(find.text('Row number 3'), const Offset(0, 60), 1500);
      await tester.pumpAndSettle();
      expect(popped, 1);
    });

    testWidgets('reduced motion: pops with no animation', (tester) async {
      var popped = 0;
      await open(tester, reduced: true, onResult: (_) => popped++);
      await tester.drag(grab, const Offset(0, 400));
      await tester.pump();
      await tester.pump();
      expect(popped, 1);
      expect(find.byType(FincyBottomSheet), findsNothing);
    });

    testWidgets('reduced motion: a short drag snaps back at once', (
      tester,
    ) async {
      await open(tester, reduced: true);
      final top = tester.getTopLeft(find.byType(FincyCard)).dy;
      await tester.drag(grab, const Offset(0, 60));
      await tester.pump();
      expect(tester.getTopLeft(find.byType(FincyCard)).dy, top);
    });

    testWidgets('onDismiss replaces the pop', (tester) async {
      var dismissed = 0;
      await pumpFincy(
        tester,
        FincyBottomSheet(
          onDismiss: () => dismissed++,
          child: const SizedBox(height: 100),
        ),
        disableAnimations: true,
      );
      await tester.drag(grab, const Offset(0, 300));
      await tester.pump();
      expect(dismissed, 1);
    });

    testWidgets('a FincySheetDismiss above supplies the close', (tester) async {
      var dismissed = 0;
      await pumpFincy(
        tester,
        FincySheetDismiss(
          onDismiss: () => dismissed++,
          child: const FincyBottomSheet(child: SizedBox(height: 100)),
        ),
        disableAnimations: true,
      );
      await tester.drag(grab, const Offset(0, 300));
      await tester.pump();
      expect(dismissed, 1);
    });

    testWidgets('a changed FincySheetDismiss rebuilds its readers', (
      tester,
    ) async {
      var first = 0;
      var second = 0;
      Widget host(VoidCallback close) => FincySheetDismiss(
        onDismiss: close,
        child: const FincyBottomSheet(child: SizedBox(height: 100)),
      );
      await pumpFincy(tester, host(() => first++), disableAnimations: true);
      await pumpFincy(tester, host(() => second++), disableAnimations: true);
      await tester.drag(grab, const Offset(0, 300));
      await tester.pump();
      expect([first, second], [0, 1]);
    });
  });
}
