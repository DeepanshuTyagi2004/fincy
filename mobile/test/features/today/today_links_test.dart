import 'package:fincy/features/add/add_expense_page.dart';
import 'package:fincy/features/calendar/calendar_page.dart';
import 'package:fincy/features/calendar/calendar_providers.dart';
import 'package:fincy/features/home/home_page.dart';
import 'package:fincy/features/splits/split_form.dart';
import 'package:fincy/features/today/today_providers.dart';
import 'package:fincy/features/transaction/transaction_page.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../../support/entries.dart';
import '../../support/pick_just.dart';
import '../../support/shell_harness.dart';

const _tall = Size(390, 2400);

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
  await tester.tap(finder.first);
  await _settle(tester);
}

Finder _starting(String prefix) => find.byWidgetPredicate(
  (w) => switch (w.key) {
    ValueKey<String>(:final value) => value.startsWith(prefix),
    _ => false,
  },
);

/// A payment of today to a store Fincy does not know.
final _asked = fixtureSms(
  'hdfc_upi_sent',
  receivedAt: DateTime.utc(2026, 12, 9, 5),
  rename: const {'SWIGGY': 'RAJU STORE'},
);

/// A payment of today a known merchant sorted already.
final _sorted = fixtureSms(
  'icici_upi_debit',
  receivedAt: DateTime.utc(2026, 12, 9, 4),
);

Future<FincyEngine> _open(
  WidgetTester tester, {
  List<IncomingSms> messages = const [],
  List<Override> overrides = const [],
}) async {
  final engine = await openEngine(tester, messages: messages);
  await pumpApp(
    tester,
    engine,
    size: _tall,
    reducedMotion: true,
    initialLocation: '/today',
    overrides: overrides,
  );
  await _settle(tester);
  return engine;
}

/// Nothing left to ask, with the month's daily spend as [days].
Future<void> _receipt(
  WidgetTester tester,
  Map<int, int> days, {
  List<LedgerEntry> ledger = const [],
}) => _open(
  tester,
  overrides: [
    todayPaymentsProvider.overrideWith((ref) => Stream.value(const [])),
    ledgerOf(ledger),
    monthSpendProvider.overrideWith(
      (ref, m) async => {for (final d in days.entries) d.key: Paise(d.value)},
    ),
  ],
);

void main() {
  shellTest('an asked payment opens its page', (tester) async {
    await _open(tester, messages: [_asked]);
    await _tap(tester, find.text('RAJU STORE'));
    expect(find.byType(TransactionPage), findsOneWidget);
  });

  shellTest('Change on an asked payment saves the pick', (tester) async {
    final engine = await _open(tester, messages: [_asked]);
    await _tap(tester, _starting('change-'));
    await pickJust(tester, 'transport');
    await _settle(tester);
    final ledger = await tester.runAsync(() => engine.watchLedger().first);
    expect(ledger!.single.category, 'transport');
  });

  shellTest('a sorted payment opens, splits and undoes its change', (
    tester,
  ) async {
    final engine = await _open(tester, messages: [_sorted, _asked]);
    final row = find.descendant(
      of: _starting('today-sorted-'),
      matching: _starting('split-'),
    );
    await _tap(tester, row);
    expect(find.byType(SplitForm), findsOneWidget);
    await tester.binding.handlePopRoute();
    await _settle(tester);
    Future<String> category() async => (await tester.runAsync(
      () => engine.watchLedger().first,
    ))!.firstWhere((e) => e.counterparty != 'RAJU STORE').category;
    final before = await category();
    await _tap(
      tester,
      find.descendant(
        of: _starting('today-sorted-'),
        matching: _starting('change-'),
      ),
    );
    await pickJust(tester, 'transport');
    await _settle(tester);
    expect(await category(), 'transport');
    await _tap(tester, find.text('Undo'));
    expect(await category(), before);
    await _tap(
      tester,
      find.descendant(
        of: _starting('today-sorted-'),
        matching: find.text('AMAZON PAY'),
      ),
    );
    expect(find.byType(TransactionPage), findsOneWidget);
  });

  // Today's total against eight days of ₹100 before it.
  for (final (total, words) in [
    (5000, '₹50 less than a usual day'),
    (50000, '₹400 more than a usual day'),
    (10000, 'The same as a usual day'),
  ]) {
    shellTest('the day card says $words', (tester) async {
      await _open(
        tester,
        messages: [_asked],
        overrides: [
          monthSpendProvider.overrideWith(
            (ref, m) async => {
              for (var d = 1; d < 9; d++) d: const Paise(10000),
              9: Paise(total),
            },
          ),
        ],
      );
      expect(find.textContaining(words), findsOneWidget);
      expect(find.text('Usual'), findsOneWidget);
    });
  }

  shellTest('the receipt has the usual day and what is not counted', (
    tester,
  ) async {
    final at = DateTime.utc(2026, 12, 9, 5);
    await _receipt(
      tester,
      {for (var d = 1; d <= 9; d++) d: 10000},
      ledger: [
        entry(id: 1, paise: 10000, at: at),
        entry(id: 2, paise: 7700, at: at, counterparty: 'Held', excluded: true),
      ],
    );
    expect(find.text('A usual day'), findsOneWidget);
    expect(find.text('Held'), findsOneWidget);
    expect(find.text('₹77'), findsOneWidget);
  });

  shellTest('Back to Home leaves the receipt', (tester) async {
    await _receipt(tester, const {});
    await _tap(tester, find.text('Back to Home'));
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.byType(AddExpensePage), findsNothing);
  });

  shellTest('the receipt opens the calendar', (tester) async {
    await _receipt(tester, const {});
    await _tap(tester, find.byKey(const ValueKey('today-calendar')));
    expect(find.byType(CalendarPage), findsOneWidget);
  });
}
