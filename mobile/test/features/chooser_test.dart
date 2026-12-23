import 'package:fincy/features/shell/chooser.dart';
import 'package:fincy/widgets/control_tap.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/entries.dart';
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
          onAddReceived: () {},
          onImport: () {},
          onClose: () {},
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

  for (final scale in [1.0, 2.0]) {
    testWidgets('recent-payment text is vertically centred at scale $scale', (
      tester,
    ) async {
      final controller = AnimationController(
        vsync: tester,
        value: 1,
        duration: const Duration(milliseconds: 100),
      );
      addTearDown(controller.dispose);
      await pumpFincy(
        tester,
        Scaffold(
          body: SingleChildScrollView(
            child: Chooser(
              animation: controller,
              recents: [entry(paise: 18900)],
              onChip: (_) {},
              onSplit: () {},
              onAddExpense: () {},
              onAddReceived: () {},
              onImport: () {},
              onClose: () {},
            ),
          ),
        ),
        textScale: scale,
      );
      final label = find.textContaining('Swiggy');
      final card = find.ancestor(of: label, matching: find.byType(ControlTap));
      final box = tester.getRect(card.first);
      final text = tester.getRect(label);
      expect(
        ((text.top - box.top) - (box.bottom - text.bottom)).abs(),
        lessThanOrEqualTo(1),
      );
    });
  }

  testWidgets('each choice is offered once, split first, scan only when on', (
    tester,
  ) async {
    final controller = AnimationController(
      vsync: tester,
      value: 1,
      duration: const Duration(milliseconds: 100),
    );
    addTearDown(controller.dispose);
    final tapped = <String>[];
    Widget chooser({VoidCallback? onScan}) => Scaffold(
      body: SingleChildScrollView(
        child: Chooser(
          animation: controller,
          recents: const [],
          onChip: (_) {},
          onSplit: () => tapped.add('split'),
          onAddExpense: () => tapped.add('add'),
          onAddReceived: () => tapped.add('received'),
          onImport: () => tapped.add('import'),
          onClose: () => tapped.add('close'),
          onScan: onScan,
        ),
      ),
    );
    await pumpFincy(tester, chooser(), size: const Size(390, 1200));
    expect(find.text('Scan to pay'), findsNothing);
    for (final label in [
      'Split a bill',
      'Add a payment',
      'Add money received',
      'Import a statement',
    ]) {
      await tester.tap(find.text(label));
    }
    await tester.tap(find.byKey(const ValueKey('chooser-close')));
    expect(tapped, ['split', 'add', 'received', 'import', 'close']);
    expect(
      tester.getTopLeft(find.text('Split a bill')).dy,
      lessThan(tester.getTopLeft(find.text('Add a payment')).dy),
    );
    await pumpFincy(
      tester,
      chooser(onScan: () => tapped.add('scan')),
      size: const Size(390, 1200),
    );
    await tester.tap(find.byIcon(Icons.qr_code_scanner));
    expect(tapped.last, 'scan');
  });
}
