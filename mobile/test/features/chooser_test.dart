import 'package:fincy/features/shell/chooser.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

/// Counts status listeners added to and removed from it.
class _CountingController extends AnimationController {
  _CountingController({required super.vsync, super.duration});

  int added = 0;
  int removed = 0;

  @override
  void addStatusListener(AnimationStatusListener listener) {
    added++;
    super.addStatusListener(listener);
  }

  @override
  void removeStatusListener(AnimationStatusListener listener) {
    removed++;
    super.removeStatusListener(listener);
  }
}

void main() {
  testWidgets(
    'rebuilding the chooser adds no listeners; disposing frees them',
    (tester) async {
      final controller = _CountingController(
        vsync: tester,
        duration: const Duration(milliseconds: 100),
      );
      addTearDown(controller.dispose);
      Widget chooser() => Scaffold(
        body: Chooser(
          animation: controller,
          recents: const [],
          onChip: (_) {},
          onSplit: () {},
          onAddExpense: () {},
        ),
      );

      await pumpFincy(tester, chooser(), settle: false);
      final afterFirst = controller.added;
      expect(afterFirst, greaterThan(0));
      controller.forward();
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 30));
        await pumpFincy(tester, chooser(), settle: false);
      }
      controller.reverse();
      await tester.pumpAndSettle();
      expect(controller.added, afterFirst);

      await tester.pumpWidget(const SizedBox());
      expect(controller.removed, afterFirst);
    },
  );
}
