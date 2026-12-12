import 'package:fincy/features/splits/split_calendar_picker.dart';
import 'package:fincy/features/splits/split_date_row.dart';
import 'package:fincy/widgets/fincy_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/pump_fincy.dart';

final _today = DateTime.utc(2026, 12, 12);

/// The picker alone; [done] hears the chosen day.
Future<void> _show(
  WidgetTester tester, {
  DateTime? day,
  DateTime? payment,
  List<DateTime>? done,
  double textScale = 1,
  Size size = const Size(390, 844),
}) => pumpFincy(
  tester,
  Scaffold(
    body: SingleChildScrollView(
      child: SplitCalendarPicker(
        day: day ?? _today,
        today: _today,
        paymentDay: payment,
        onDone: (d) => done?.add(d),
      ),
    ),
  ),
  textScale: textScale,
  size: size,
);

Finder _day(int d) => find.byKey(ValueKey('split-cal-day-$d'));

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

String _title(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const ValueKey('split-cal-title'))).data!;

void main() {
  testWidgets('opens on the payment day\'s month with the day marked', (
    tester,
  ) async {
    await _show(
      tester,
      day: DateTime.utc(2026, 11, 20),
      payment: DateTime.utc(2026, 11, 20),
    );
    expect(_title(tester), 'November 2026');
    expect(find.byKey(const ValueKey('split-cal-pay-20')), findsOneWidget);
    expect(find.byKey(const ValueKey('split-cal-pay-19')), findsNothing);
    // The chosen day is the selected FincyCard.
    expect(
      tester
          .widgetList<FincyCard>(find.byType(FincyCard))
          .where((c) => c.selected),
      hasLength(1),
    );
    expect(find.text('M'), findsOneWidget);
    expect(find.text('T'), findsNWidgets(2));
  });

  testWidgets('a tap chooses a day and Done hands it back', (tester) async {
    final done = <DateTime>[];
    await _show(tester, done: done);
    await _tap(tester, _day(5));
    expect(done, isEmpty);
    await _tap(tester, find.byKey(const ValueKey('split-cal-done')));
    expect(done, [DateTime(2026, 12, 5)]);
  });

  testWidgets('a day to come cannot be picked and there is no next month', (
    tester,
  ) async {
    final done = <DateTime>[];
    await _show(tester, done: done);
    expect(_day(12), findsOneWidget);
    expect(_day(13), findsNothing);
    expect(
      tester
          .widget<IconButton>(find.byKey(const ValueKey('split-cal-next')))
          .onPressed,
      isNull,
    );
    await tester.tap(find.text('13'), warnIfMissed: false);
    await _tap(tester, find.byKey(const ValueKey('split-cal-done')));
    expect(done, [DateTime(2026, 12, 12)]);
  });

  testWidgets('a day after today at the start shows today chosen', (
    tester,
  ) async {
    final done = <DateTime>[];
    await _show(tester, day: DateTime.utc(2026, 12, 20), done: done);
    await _tap(tester, find.byKey(const ValueKey('split-cal-done')));
    expect(done, [DateTime(2026, 12, 12)]);
  });

  testWidgets('the arrows move a month back and forth', (tester) async {
    await _show(tester);
    await _tap(tester, find.byKey(const ValueKey('split-cal-prev')));
    expect(_title(tester), 'November 2026');
    expect(_day(30), findsOneWidget);
    expect(_day(31), findsNothing);
    await _tap(tester, find.byKey(const ValueKey('split-cal-next')));
    expect(_title(tester), 'December 2026');
  });

  testWidgets('the arrow back stops at 2000', (tester) async {
    await _show(tester, day: DateTime.utc(2000, 1, 5));
    expect(_title(tester), 'January 2000');
    expect(
      tester
          .widget<IconButton>(find.byKey(const ValueKey('split-cal-prev')))
          .onPressed,
      isNull,
    );
  });

  testWidgets('Today and Yesterday choose their day and jump to its month', (
    tester,
  ) async {
    final done = <DateTime>[];
    await _show(tester, day: DateTime.utc(2026, 12, 1), done: done);
    await _tap(tester, find.byKey(const ValueKey('split-cal-yesterday')));
    await _tap(tester, find.byKey(const ValueKey('split-cal-done')));
    expect(done.last, DateTime(2026, 12, 11));

    // Yesterday across a month edge shows the month before.
    final edge = <DateTime>[];
    await pumpFincy(
      tester,
      Scaffold(
        body: SplitCalendarPicker(
          day: DateTime.utc(2026, 11, 3),
          today: DateTime.utc(2026, 12, 1),
          onDone: edge.add,
        ),
      ),
    );
    expect(_title(tester), 'November 2026');
    await _tap(tester, find.byKey(const ValueKey('split-cal-today')));
    expect(_title(tester), 'December 2026');
    await _tap(tester, find.byKey(const ValueKey('split-cal-yesterday')));
    expect(_title(tester), 'November 2026');
    await _tap(tester, find.byKey(const ValueKey('split-cal-done')));
    expect(edge, [DateTime(2026, 11, 30)]);
  });

  testWidgets('the date row opens the sheet and reports the chosen day', (
    tester,
  ) async {
    final changed = <DateTime>[];
    await pumpFincy(
      tester,
      Scaffold(
        body: SplitDateRow(
          day: _today,
          today: _today,
          paymentDay: DateTime.utc(2026, 12, 8),
          onChanged: changed.add,
        ),
      ),
    );
    await _tap(tester, find.byKey(const ValueKey('split-date-row')));
    expect(find.byKey(const ValueKey('split-cal-pay-8')), findsOneWidget);
    await _tap(tester, _day(8));
    await _tap(tester, find.byKey(const ValueKey('split-cal-done')));
    expect(changed, [DateTime(2026, 12, 8)]);
    expect(find.byKey(const ValueKey('split-cal-done')), findsNothing);

    // Dismissed without Done: nothing changes.
    await _tap(tester, find.byKey(const ValueKey('split-date-row')));
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(changed, hasLength(1));
  });

  testWidgets('fits 320 dp at 200% text with 48 dp day rows', (tester) async {
    await _show(
      tester,
      payment: DateTime.utc(2026, 12, 8),
      textScale: 2,
      size: smallPhone,
    );
    expect(tester.takeException(), isNull);
    expect(tester.getSize(_day(8)).height, greaterThanOrEqualTo(48));
    expect(
      tester.getSize(find.byKey(const ValueKey('split-cal-prev'))),
      const Size(48, 48),
    );
  });
}
