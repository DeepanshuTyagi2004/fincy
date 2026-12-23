import 'package:fincy/app/dealt.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the deck changing under a page does not throw on return', (
    tester,
  ) async {
    var reads = 0;
    final container = ProviderContainer(
      overrides: [
        dealDeckProvider.overrideWith((ref) async {
          reads++;
          throw StateError('unread');
        }),
      ],
      retry: (_, _) => null,
    );
    addTearDown(container.dispose);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          navigatorKey: navigator,
          home: Consumer(
            builder: (context, ref, _) => Text(
              '${ref.dealt('payment:1').flow} ${ref.groupDealt('group:1').flow}',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    navigator.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => const Scaffold()),
    );
    await tester.pumpAndSettle();
    container.invalidate(dealDeckProvider);
    await tester.pump();
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(reads, greaterThan(1));
  });
}
