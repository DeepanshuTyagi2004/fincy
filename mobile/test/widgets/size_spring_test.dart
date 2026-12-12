import 'package:fincy/app/theme/fincy_motion.dart';
import 'package:fincy/widgets/size_spring.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

void main() {
  Future<(BuildContext, AnimationController)> mount(
    WidgetTester tester, {
    required bool reduced,
  }) async {
    late BuildContext context;
    await pumpFincy(
      tester,
      Builder(
        builder: (c) {
          context = c;
          return const SizedBox.shrink();
        },
      ),
      disableAnimations: reduced,
    );
    final c = AnimationController.unbounded(vsync: const TestVSync());
    addTearDown(c.dispose);
    return (context, c);
  }

  testWidgets('reduced motion jumps and is done at once', (tester) async {
    final (context, c) = await mount(tester, reduced: true);
    var done = 0;
    springTo(context, c, 120, FincySprings.sizeSettle, onDone: () => done++);
    expect(c.value, 120);
    expect(done, 1);
  });

  testWidgets('a spring lands exactly on its target, then is done', (
    tester,
  ) async {
    final (context, c) = await mount(tester, reduced: false);
    var done = 0;
    springTo(context, c, 120, FincySprings.sizeSettle, onDone: () => done++);
    await tester.pump(); // the spring's first frame, at 0 ms
    await tester.pump(const Duration(milliseconds: 16));
    expect(c.value, inExclusiveRange(0, 120 * .2));
    expect(done, 0);
    await tester.pumpAndSettle();
    expect(c.value, 120);
    expect(done, 1);
  });
}
