import 'package:fincy/features/splits/split_date_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/pump_fincy.dart';

final _today = DateTime.utc(2026, 12, 12);

Future<void> _show(WidgetTester tester, List<DateTime> picked) => pumpFincy(
  tester,
  Scaffold(
    body: SplitDateRow(
      day: DateTime.utc(2026, 12, 10),
      today: _today,
      paymentDay: DateTime.utc(2026, 12, 10),
      onChanged: picked.add,
    ),
  ),
);

Future<void> _showDay(WidgetTester tester, DateTime day) => pumpFincy(
  tester,
  Scaffold(
    body: SplitDateRow(
      day: day,
      today: DateTime.utc(2026, 12, 12),
      onChanged: (_) {},
    ),
  ),
);

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.tap(find.byKey(ValueKey(key)));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('today and yesterday read as words', (tester) async {
    await _showDay(tester, DateTime.utc(2026, 12, 12));
    expect(find.text('Today'), findsOneWidget);
    await _showDay(tester, DateTime.utc(2026, 12, 11));
    expect(find.text('Yesterday'), findsOneWidget);
  });

  testWidgets('a day this year omits the year, another year shows it', (
    tester,
  ) async {
    await _showDay(tester, DateTime.utc(2026, 3, 6));
    expect(find.text('6 Mar'), findsOneWidget);
    await _showDay(tester, DateTime.utc(2025, 3, 6));
    expect(find.text('6 Mar 2025'), findsOneWidget);
  });

  testWidgets('opens the shared picker with the payment day named', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final picked = <DateTime>[];
    await _show(tester, picked);
    await _tap(tester, 'split-date-row');

    // The card and the day in the grid.
    expect(find.bySemanticsLabel(RegExp('the day you paid')), findsNWidgets(2));
    expect(find.text('10 Dec'), findsWidgets);
    expect(find.text('Thursday, the day you paid'), findsOneWidget);
    await _tap(tester, 'date-day-7');
    expect(find.text('Monday'), findsOneWidget);
    await _tap(tester, 'date-done');

    expect(picked, [DateTime(2026, 12, 7)]);
    handle.dispose();
  });

  testWidgets('a day after today cannot be picked', (tester) async {
    final picked = <DateTime>[];
    await _show(tester, picked);
    await _tap(tester, 'split-date-row');

    await tester.tap(
      find.byKey(const ValueKey('date-day-20')),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    await _tap(tester, 'date-done');

    expect(picked, [DateTime(2026, 12, 10)]);
  });
}
