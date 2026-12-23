import 'package:fincy/app/dealt.dart';
import 'package:fincy/widgets/asking_card.dart';
import 'package:fincy/widgets/silk.dart';
import 'package:fincy/widgets/swipe_deck.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

class _Harness {
  final answered = <(String, SwipeDirection)>[];
  var items = <String>['rent', 'tea'];
  late StateSetter set;

  Widget build({double? height = 296, bool Function(String)? allowed}) =>
      Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) {
            set = setState;
            return Column(
              children: [
                Expanded(
                  flex: height == null ? 1 : 0,
                  child: AskingStack<String>(
                    items: items,
                    height: height,
                    itemKey: (item) => item,
                    yesLabel: 'Yes',
                    laterLabel: 'Later',
                    canSwipe: allowed == null
                        ? null
                        : (item, dir) => allowed(item),
                    blockedHint: (item, dir) => 'Pick first',
                    onEmpty: (_) => const Text('All done'),
                    onSwiped: (item, dir) async {
                      answered.add((item, dir));
                      setState(() => items = [...items]..remove(item));
                    },
                    cardBuilder: (context, item, deck) => AskingCard(
                      dealt: Dealt.derived(item),
                      header: Text('about $item'),
                      title: '₹99,99,99,999 for $item?',
                      body: 'You sorted the last four this way.',
                      actions: [
                        AskingButton(
                          label: 'Yes, $item',
                          filled: true,
                          onPressed: () => deck.swipe(SwipeDirection.right),
                        ),
                        AskingButton(
                          label: 'Not now',
                          onPressed: () => deck.swipe(SwipeDirection.left),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      );
}

void main() {
  testWidgets('swipe right is yes, left is later, buttons do the same', (
    tester,
  ) async {
    final h = _Harness();
    await pumpFincy(tester, h.build());
    expect(find.byType(Silk), findsWidgets);
    await tester.drag(find.text('about rent'), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(h.answered, [('rent', SwipeDirection.right)]);
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(h.answered.last, ('tea', SwipeDirection.left));
    expect(find.text('All done'), findsOneWidget);

    // Undo is putting the item back.
    h.set(() => h.items = ['tea']);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yes, tea'));
    await tester.pumpAndSettle();
    expect(h.answered.last, ('tea', SwipeDirection.right));
  });

  testWidgets('a blocked swipe makes room for its hint', (tester) async {
    final h = _Harness();
    await pumpFincy(tester, h.build(allowed: (_) => false));
    final height = tester.getSize(find.byType(AskingStack<String>)).height;
    await tester.drag(find.text('about rent'), const Offset(300, 0));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Pick first'), findsOneWidget);
    expect(
      tester.getSize(find.byType(AskingStack<String>)).height,
      height + 48,
    );
    expect(h.answered, isEmpty);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('a screen reader answers with the same two actions', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final h = _Harness();
    await pumpFincy(tester, h.build(height: null));
    final node = tester.getSemantics(find.byType(AskingCard).last);
    final labels = <String>[];
    var at = node as SemanticsNode?;
    while (at != null) {
      for (final id
          in at.getSemanticsData().customSemanticsActionIds ?? <int>[]) {
        labels.add(CustomSemanticsAction.getAction(id)!.label!);
      }
      at = at.parent;
    }
    expect(labels, containsAll(['Yes', 'Later']));
    semantics.dispose();
  });

  for (final dark in [true, false]) {
    testWidgets('big text scrolls inside the stack, dark: $dark', (
      tester,
    ) async {
      final h = _Harness();
      await pumpFincy(
        tester,
        h.build(),
        textScale: 2,
        size: smallPhone,
        dark: dark,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a lone card is its own height', (tester) async {
    await pumpFincy(
      tester,
      Scaffold(
        body: ListView(
          children: [AskingCard(dealt: Dealt.derived('a'), title: 'One?')],
        ),
      ),
    );
    expect(tester.getSize(find.byType(AskingCard)).height, 296);
  });
}
