import 'package:fincy/widgets/fincy_date_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';

// Wednesday 23 December 2026.
final _today = DateTime(2026, 12, 23);

Finder _k(String key) => find.byKey(ValueKey(key));

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.ensureVisible(_k(key));
  await tester.tap(_k(key));
  await tester.pumpAndSettle();
}

String _says(WidgetTester tester) => tester.widget<Text>(_k('date-says')).data!;

Future<List<Object?>> _open(
  WidgetTester tester,
  Future<Object?> Function(BuildContext context) show, {
  double textScale = 1,
  Size size = const Size(390, 844),
  bool dark = true,
}) async {
  final results = <Object?>[];
  await pumpFincy(
    tester,
    Scaffold(
      body: Builder(
        builder: (context) => TextButton(
          onPressed: () async => results.add(await show(context)),
          child: const Text('open'),
        ),
      ),
    ),
    textScale: textScale,
    size: size,
    dark: dark,
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return results;
}

void main() {
  testWidgets('one day: today, presets, future off, Done hands it back', (
    tester,
  ) async {
    final results = await _open(
      tester,
      (c) => showFincyDatePicker(c, today: _today),
    );
    expect(find.text('Pick a date'), findsOneWidget);
    expect(_says(tester), 'Today');
    await _tap(tester, 'date-day-24');
    expect(_says(tester), 'Today');
    await _tap(tester, 'date-preset-1');
    expect(_says(tester), 'Yesterday');
    await _tap(tester, 'date-day-3');
    expect(_says(tester), 'Thu 3 Dec');
    await _tap(tester, 'date-done');
    expect(results, [DateTime(2026, 12, 3)]);
  });

  testWidgets('close returns nothing', (tester) async {
    final results = await _open(
      tester,
      (c) => showFincyDatePicker(c, today: _today, title: 'Paid on'),
    );
    expect(find.text('Paid on'), findsOneWidget);
    await _tap(tester, 'date-close');
    expect(results, [null]);
  });

  testWidgets('a range closed returns nothing; days out of bounds clamp', (
    tester,
  ) async {
    final results = await _open(
      tester,
      (c) => showFincyDateRangePicker(
        c,
        today: _today,
        first: DateTime(2026, 12, 10),
        initial: DateTimeRange(start: DateTime(2026, 12), end: DateTime(2027)),
      ),
    );
    expect(_says(tester), '10 to 23 Dec');
    await _tap(tester, 'date-close');
    expect(results, [null]);
  });

  testWidgets('a year step stays inside the allowed months', (tester) async {
    await _open(
      tester,
      (c) => showFincyDatePicker(
        c,
        today: DateTime(2026, 6, 15),
        first: DateTime(2025, 9),
      ),
    );
    await _tap(tester, 'date-title');
    await _tap(tester, 'date-prev');
    await _tap(tester, 'date-title');
    expect(find.text('September 2025'), findsOneWidget);
    await _tap(tester, 'date-title');
    await _tap(tester, 'date-next');
    await _tap(tester, 'date-title');
    expect(find.text('June 2026'), findsOneWidget);
  });

  testWidgets('the title jumps to month and year, back to 2000', (
    tester,
  ) async {
    final results = await _open(
      tester,
      (c) => showFincyDatePicker(c, today: _today),
    );
    expect(find.text('December 2026'), findsOneWidget);
    expect(tester.widget<IconButton>(_k('date-next')).onPressed, isNull);
    await _tap(tester, 'date-prev');
    expect(find.text('November 2026'), findsOneWidget);
    await _tap(tester, 'date-title');
    expect(tester.widget<IconButton>(_k('date-next')).onPressed, isNull);
    for (var year = 2026; year > 2000; year--) {
      await _tap(tester, 'date-prev');
    }
    expect(tester.widget<IconButton>(_k('date-prev')).onPressed, isNull);
    await _tap(tester, 'date-month-2');
    expect(find.text('February 2000'), findsOneWidget);
    await _tap(tester, 'date-day-29');
    expect(_says(tester), 'Tue 29 Feb 2000');
    await _tap(tester, 'date-done');
    expect(results, [DateTime(2000, 2, 29)]);
  });

  testWidgets('a range: two taps in either order, one day when not ended', (
    tester,
  ) async {
    final results = await _open(
      tester,
      (c) => showFincyDateRangePicker(c, today: _today),
    );
    await _tap(tester, 'date-day-9');
    expect(_says(tester), '9 Dec to …');
    await _tap(tester, 'date-day-3');
    expect(_says(tester), '3 to 9 Dec');
    await _tap(tester, 'date-day-5');
    expect(_says(tester), '5 Dec to …');
    await _tap(tester, 'date-done');
    expect(results, [
      DateTimeRange(start: DateTime(2026, 12, 5), end: DateTime(2026, 12, 5)),
    ]);
  });

  testWidgets('range presets and an initial range across months', (
    tester,
  ) async {
    final results = await _open(
      tester,
      (c) => showFincyDateRangePicker(
        c,
        today: _today,
        initial: DateTimeRange(
          start: DateTime(2026, 11, 28),
          end: DateTime(2026, 12, 5),
        ),
      ),
    );
    expect(_says(tester), '28 Nov to 5 Dec');
    await _tap(tester, 'date-preset-0');
    expect(_says(tester), '17 to 23 Dec');
    await _tap(tester, 'date-preset-1');
    expect(_says(tester), '1 to 23 Dec');
    await _tap(tester, 'date-preset-2');
    expect(_says(tester), '1 to 30 Nov');
    expect(find.text('November 2026'), findsOneWidget);
    await _tap(tester, 'date-done');
    expect((results.single! as DateTimeRange).start, DateTime(2026, 11));
  });

  testWidgets('future days only when allowed; earlier than first are off', (
    tester,
  ) async {
    final results = await _open(
      tester,
      (c) => showFincyDateRangePicker(
        c,
        today: _today,
        first: DateTime(2026, 12, 10),
        allowFuture: true,
      ),
    );
    expect(find.byType(ChoiceChip), findsNothing);
    expect(tester.widget<IconButton>(_k('date-prev')).onPressed, isNull);
    await _tap(tester, 'date-day-2');
    await _tap(tester, 'date-day-28');
    await _tap(tester, 'date-next');
    expect(find.text('January 2027'), findsOneWidget);
    await _tap(tester, 'date-day-4');
    await _tap(tester, 'date-done');
    expect(results, [
      DateTimeRange(start: DateTime(2026, 12, 28), end: DateTime(2027, 1, 4)),
    ]);
  });

  testWidgets('a marked day is named, days say their state', (tester) async {
    final semantics = tester.ensureSemantics();
    await _open(
      tester,
      (c) => showFincyDatePicker(
        c,
        today: _today,
        marked: DateTime(2026, 12, 4),
        markedLabel: 'payment day',
      ),
    );
    expect(
      find.bySemanticsLabel(RegExp('4 December, payment day')),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp('Choose month and year')),
      findsOneWidget,
    );
    semantics.dispose();
  });

  for (final dark in [true, false]) {
    testWidgets('fits a small phone at 200% text, dark: $dark', (tester) async {
      await _open(
        tester,
        (c) => showFincyDateRangePicker(c, today: _today),
        textScale: 2,
        size: smallPhone,
        dark: dark,
      );
      expect(tester.takeException(), isNull);
      await _tap(tester, 'date-title');
      expect(tester.takeException(), isNull);
    });
  }
}
