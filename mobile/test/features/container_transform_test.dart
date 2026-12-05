import 'package:fincy/app/theme/fincy_motion.dart';
import 'package:fincy/features/transaction/container_transform.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/pump_fincy.dart';

void main() {
  test('opens in 500 ms and closes in 420 ms', () {
    final page = containerTransformPage(
      key: const ValueKey('p'),
      child: const SizedBox(),
    );
    expect(page.transitionDuration, FincyDurations.containerOpen);
    expect(page.reverseTransitionDuration, FincyDurations.containerClose);
  });

  test('reduced motion makes it instant', () {
    final page = containerTransformPage(
      key: const ValueKey('p'),
      child: const SizedBox(),
      reduced: true,
    );
    expect(page.transitionDuration, Duration.zero);
    expect(page.reverseTransitionDuration, Duration.zero);
  });

  Future<GoRouter> pumpRouter(
    WidgetTester tester, {
    Rect? origin,
    bool disableAnimations = false,
  }) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(body: Text('A')),
        ),
        GoRoute(
          path: '/b',
          pageBuilder: (_, state) => containerTransformPage(
            key: state.pageKey,
            origin: origin,
            child: const Scaffold(body: Text('B')),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await pumpFincy(
      tester,
      Builder(
        builder: (context) => Router(
          routerDelegate: router.routerDelegate,
          routeInformationParser: router.routeInformationParser,
          routeInformationProvider: router.routeInformationProvider,
          backButtonDispatcher: RootBackButtonDispatcher(),
        ),
      ),
      disableAnimations: disableAnimations,
    );
    return router;
  }

  testWidgets('the box grows out of the tapped row and back', (tester) async {
    final router = await pumpRouter(
      tester,
      origin: const Rect.fromLTWH(20, 300, 350, 60),
    );
    router.push('/b');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final early = tester.getSize(find.byType(ClipRRect).last);
    expect(early.height, lessThan(844));
    expect(find.text('B'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 399));
    expect(
      tester.getSize(find.byType(ClipRRect).last).height,
      greaterThan(early.height),
    );
    await tester.pumpAndSettle();
    expect(find.text('B'), findsOneWidget);
    router.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('B'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('B'), findsNothing);
  });

  testWidgets('without a row it fades in', (tester) async {
    final router = await pumpRouter(tester);
    router.push('/b');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(FadeTransition), findsWidgets);
    await tester.pumpAndSettle();
    expect(find.text('B'), findsOneWidget);
  });

  testWidgets('reduced motion read at build skips the growing box', (
    tester,
  ) async {
    final router = await pumpRouter(
      tester,
      origin: const Rect.fromLTWH(20, 300, 350, 60),
      disableAnimations: true,
    );
    router.push('/b');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('B'), findsOneWidget);
    expect(find.byType(ClipRRect), findsNothing);
  });
}
