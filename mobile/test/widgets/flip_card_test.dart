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
}
