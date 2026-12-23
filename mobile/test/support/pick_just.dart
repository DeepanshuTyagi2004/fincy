import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Picks the plain [category] in an open picker: its row, unless it is open
/// already, then "Just …".
Future<void> pickJust(WidgetTester tester, String category) async {
  Future<void> tap(Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
  }

  final chip = find.byKey(ValueKey('sub-just-$category'));
  if (chip.evaluate().isEmpty) {
    await tap(find.byKey(ValueKey('cat-$category')));
    await tester.pumpAndSettle();
  }
  await tap(chip);
}
