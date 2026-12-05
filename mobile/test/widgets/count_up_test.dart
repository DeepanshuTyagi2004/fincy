import 'package:fincy/widgets/count_up.dart';
import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

class _Harness extends StatefulWidget {
  const _Harness();

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  Paise value = const Paise(100000);

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(
      children: [
        CountUp(
          value: value,
          builder: (context, shown) => Text('${shown.value}'),
        ),
        TextButton(
          onPressed: () => setState(() => value = const Paise(30000)),
          child: const Text('lower'),
        ),
        TextButton(onPressed: () => setState(() {}), child: const Text('same')),
      ],
    ),
  );
}

int _shown(WidgetTester tester) => int.parse(
  tester
      .widget<Text>(
        find.byWidgetPredicate(
          (w) => w is Text && int.tryParse(w.data ?? '') != null,
        ),
      )
      .data!,
);

void main() {
  testWidgets('counts up from 0 and lands on the exact value', (tester) async {
    await pumpFincy(tester, const _Harness(), settle: false);
    expect(_shown(tester), 0);
    await tester.pump(const Duration(milliseconds: 300));
    final mid = _shown(tester);
    expect(mid, inInclusiveRange(1, 99999));
    await tester.pump(const Duration(milliseconds: 599));
    expect(_shown(tester), lessThanOrEqualTo(100000));
    await tester.pump(const Duration(milliseconds: 2));
    expect(_shown(tester), 100000);
    await tester.pumpAndSettle();
    expect(_shown(tester), 100000);
  });

  testWidgets('a new value counts from the old one, not from 0', (
    tester,
  ) async {
    await pumpFincy(tester, const _Harness());
    await tester.tap(find.text('same'));
    await tester.pump();
    expect(_shown(tester), 100000);
    await tester.tap(find.text('lower'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(_shown(tester), inInclusiveRange(30000, 100000));
    await tester.pumpAndSettle();
    expect(_shown(tester), 30000);
  });

  testWidgets('reduced motion shows the value at once', (tester) async {
    await pumpFincy(
      tester,
      const _Harness(),
      disableAnimations: true,
      settle: false,
    );
    await tester.pump();
    expect(_shown(tester), 100000);
    expect(isStill(tester), isTrue);
    await tester.tap(find.text('lower'));
    await tester.pump();
    expect(_shown(tester), 30000);
  });
}
