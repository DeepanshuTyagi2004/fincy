import 'package:fincy/features/splits/split_date_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/pump_fincy.dart';

Future<void> _show(WidgetTester tester, DateTime day) => pumpFincy(
  tester,
  Scaffold(
    body: SplitDateRow(
      day: day,
      today: DateTime.utc(2026, 12, 12),
      onChanged: (_) {},
    ),
  ),
);

void main() {
  testWidgets('today and yesterday read as words', (tester) async {
    await _show(tester, DateTime.utc(2026, 12, 12));
    expect(find.text('Today'), findsOneWidget);
    await _show(tester, DateTime.utc(2026, 12, 11));
    expect(find.text('Yesterday'), findsOneWidget);
  });

  testWidgets('a day this year omits the year, another year shows it', (
    tester,
  ) async {
    await _show(tester, DateTime.utc(2026, 3, 6));
    expect(find.text('6 Mar'), findsOneWidget);
    await _show(tester, DateTime.utc(2025, 3, 6));
    expect(find.text('6 Mar 2025'), findsOneWidget);
  });
}
