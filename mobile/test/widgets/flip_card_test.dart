import 'package:fincy/app/theme/fincy_motion.dart';
import 'package:fincy/widgets/flip_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

Widget _flip({
  required bool showBack,
  VoidCallback? onFront,
  VoidCallback? onBack,
}) => Scaffold(
  body: FlipCard(
    showBack: showBack,
    front: TextButton(onPressed: onFront, child: const Text('front')),
    back: TextButton(onPressed: onBack, child: const Text('back')),
  ),
);

bool _rotated(WidgetTester tester) => tester
    .widgetList<Transform>(find.byType(Transform))
    .any((t) => t.transform.storage[2] != 0 || t.transform.storage[8] != 0);

void main() {
  testWidgets('shows back after flip, front after flipping back', (
    tester,
  ) async {
    await pumpFincy(tester, _flip(showBack: false));
    expect(find.text('front'), findsOneWidget);
    expect(find.text('back'), findsNothing);
    await pumpFincy(tester, _flip(showBack: true), settle: false);
    await tester.pump(FincyDurations.flipHalf);
    expect(_rotated(tester), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('back'), findsOneWidget);
    expect(find.text('front'), findsNothing);
    await pumpFincy(tester, _flip(showBack: false), settle: false);
    await tester.pumpAndSettle();
    expect(find.text('front'), findsOneWidget);
  });

  testWidgets('starts on the back when showBack is set', (tester) async {
    await pumpFincy(tester, _flip(showBack: true));
    expect(find.text('back'), findsOneWidget);
    expect(find.text('front'), findsNothing);
  });

  testWidgets('cross-fades under reduced motion, no rotation', (tester) async {
    await pumpFincy(tester, _flip(showBack: false), disableAnimations: true);
    await pumpFincy(
      tester,
      _flip(showBack: true),
      disableAnimations: true,
      settle: false,
    );
    await tester.pump(FincyDurations.flipHalf);
    expect(_rotated(tester), isFalse);
    expect(find.text('front'), findsOneWidget);
    expect(find.text('back'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(_rotated(tester), isFalse);
  });

  testWidgets('hidden face takes no taps and has no semantics', (tester) async {
    var front = 0;
    var back = 0;
    final handle = tester.ensureSemantics();
    await pumpFincy(
      tester,
      _flip(showBack: false, onFront: () => front++, onBack: () => back++),
      disableAnimations: true,
    );
    // Reduced motion keeps both faces in the tree, so the guard is tested.
    // The faces overlap, so a tap lands on the front only.
    await tester.tap(find.text('back'), warnIfMissed: false);
    expect((front, back), (1, 0));
    expect(find.bySemanticsLabel('back'), findsNothing);
    expect(find.bySemanticsLabel('front'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('state does not carry over between faces', (tester) async {
    Widget flip(bool showBack) => Scaffold(
      body: FlipCard(
        showBack: showBack,
        front: const TextField(key: ValueKey('f')),
        back: const TextField(key: ValueKey('b')),
      ),
    );
    await pumpFincy(tester, flip(false));
    await tester.enterText(find.byType(TextField), 'typed');
    await pumpFincy(tester, flip(true), settle: false);
    await tester.pumpAndSettle();
    expect(find.text('typed'), findsNothing);
    await tester.enterText(find.byType(TextField), 'other');
    await pumpFincy(tester, flip(false), settle: false);
    await tester.pumpAndSettle();
    expect(find.text('other'), findsNothing);
  });

  group('keepHidden', () {
    Widget flip(bool showBack, {List<String>? laidOut, bool spinner = false}) =>
        Scaffold(
          // A spinner keeps something moving all the time (an ambient loop).
          appBar: spinner
              ? AppBar(title: const CircularProgressIndicator())
              : null,
          body: FlipCard(
            showBack: showBack,
            keepHidden: true,
            front: LayoutBuilder(
              builder: (context, _) {
                laidOut?.add('front');
                return const TextField(key: ValueKey('f'));
              },
            ),
            back: LayoutBuilder(
              builder: (context, _) {
                laidOut?.add('back');
                return const TextField(key: ValueKey('b'));
              },
            ),
          ),
        );

    testWidgets('lays the hidden face out before the turn, unseen', (
      tester,
    ) async {
      final laidOut = <String>[];
      await pumpFincy(tester, flip(false, laidOut: laidOut));
      // Measured already, so a size that depends on it is known up front.
      expect(laidOut, containsAll(['front', 'back']));
      // Offstage: no finder, tap or screen reader sees it.
      expect(find.byKey(const ValueKey('b')), findsNothing);
      expect(
        find.byKey(const ValueKey('b'), skipOffstage: false),
        findsOneWidget,
      );
      // The turn builds no face at its edge: both are there already.
      await pumpFincy(tester, flip(true, laidOut: laidOut), settle: false);
      laidOut.clear();
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(laidOut, isEmpty);
      expect(find.byKey(const ValueKey('b')), findsOneWidget);
      expect(find.byKey(const ValueKey('f')), findsNothing);
      await tester.pumpAndSettle();
    });

    testWidgets('a face turned away loses focus and shows fresh next time', (
      tester,
    ) async {
      await pumpFincy(tester, flip(true));
      await tester.enterText(find.byKey(const ValueKey('b')), 'typed');
      final field = find.descendant(
        of: find.byKey(const ValueKey('b'), skipOffstage: false),
        matching: find.byType(EditableText, skipOffstage: false),
      );
      expect(tester.widget<EditableText>(field).focusNode.hasFocus, isTrue);
      await pumpFincy(tester, flip(false), settle: false);
      // Past the edge the back is hidden: no focus (the keyboard closes).
      await tester.pump(FincyDurations.flipHalf);
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.widget<EditableText>(field).focusNode.hasFocus, isFalse);
      await tester.pumpAndSettle();
      await pumpFincy(tester, flip(true), settle: false);
      await tester.pumpAndSettle();
      expect(find.text('typed'), findsNothing);
    });

    testWidgets('the back resets only once still, or after a while', (
      tester,
    ) async {
      await pumpFincy(tester, flip(true, spinner: true), settle: false);
      await tester.pump(const Duration(milliseconds: 16));
      await tester.enterText(find.byKey(const ValueKey('b')), 'typed');
      await pumpFincy(tester, flip(false, spinner: true), settle: false);
      // The turn ends; the spinner never stops, so it waits a while.
      await tester.pump(FincyDurations.flipHalf * 2);
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.text('typed', skipOffstage: false), findsOneWidget);
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(find.text('typed', skipOffstage: false), findsNothing);
    });

    testWidgets('a back shown again before its reset keeps its text', (
      tester,
    ) async {
      await pumpFincy(tester, flip(true, spinner: true), settle: false);
      await tester.pump(const Duration(milliseconds: 16));
      await tester.enterText(find.byKey(const ValueKey('b')), 'typed');
      await pumpFincy(tester, flip(false, spinner: true), settle: false);
      await tester.pump(FincyDurations.flipHalf * 2);
      await tester.pump(const Duration(milliseconds: 16));
      await pumpFincy(tester, flip(true, spinner: true), settle: false);
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(find.text('typed'), findsOneWidget);
    });
  });
}
