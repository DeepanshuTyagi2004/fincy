import 'package:fincy/app/page_morph.dart';
import 'package:fincy/app/theme/fincy_theme.dart';
import 'package:fincy/widgets/container_transform.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _app(WidgetTester tester) => tester.pumpWidget(
  MaterialApp(
    theme: FincyTheme.light(),
    builder: (context, child) => TapOrigin(child: child!),
    home: Builder(
      builder: (context) => Scaffold(
        body: ListView(
          children: [
            const SizedBox(height: 200),
            TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const Scaffold(body: Text('next')),
                ),
              ),
              child: const Text('open'),
            ),
          ],
        ),
      ),
    ),
  ),
);

ContainerTransform _transform(WidgetTester tester) => tester.widget(
  find.ancestor(
    of: find.text('next'),
    matching: find.byType(ContainerTransform),
  ),
);

void main() {
  testWidgets('a page grows from the control that was tapped', (tester) async {
    await _app(tester);
    final button = tester.getRect(find.byType(TextButton));
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    final from = _transform(tester).origin!;
    expect(from.overlaps(button), isTrue);
    expect(from.height, lessThanOrEqualTo(button.height));
    await tester.pumpAndSettle();
    expect(find.text('next'), findsOneWidget);
    Navigator.of(tester.element(find.text('next'))).pop();
    await tester.pumpAndSettle();
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('a touch on no control leaves no origin', (tester) async {
    await _app(tester);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(TapOrigin.last, isNotNull);
    await tester.tapAt(const Offset(400, 500));
    expect(TapOrigin.last, isNull);
  });

  testWidgets(
    'the swipe from the edge goes back on iOS',
    (tester) async {
      await _app(tester);
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      final finger = await tester.startGesture(const Offset(5, 300));
      await finger.moveBy(const Offset(300, 0));
      await tester.pump();
      expect(tester.getTopLeft(find.text('next')).dx, greaterThan(100));
      await finger.moveBy(const Offset(300, 0));
      await finger.up();
      await tester.pumpAndSettle();
      expect(find.text('next'), findsNothing);
      expect(find.text('open'), findsOneWidget);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );
}
