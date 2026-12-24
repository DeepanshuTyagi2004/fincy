import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Types [query] into the search field of a long list.
Future<void> searchList(WidgetTester tester, String query) async {
  final field = find.byKey(const ValueKey('list-search'));
  await tester.ensureVisible(field);
  await tester.enterText(field, query);
  await tester.pumpAndSettle();
}

/// The search field filters [kept] from [gone], and says when nothing matches.
Future<void> expectSearches(
  WidgetTester tester,
  String query, {
  required Finder kept,
  required Finder gone,
}) async {
  expect(find.byKey(const ValueKey('list-search')), findsOneWidget);
  expect(gone, findsWidgets);
  await searchList(tester, query);
  expect(kept, findsWidgets);
  expect(gone, findsNothing);
  await searchList(tester, 'zzz');
  expect(find.byKey(const ValueKey('list-search-none')), findsOneWidget);
  expect(kept, findsNothing);
}
