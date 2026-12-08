import 'dart:async';

import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy/app/format.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/home/hero_card.dart';
import 'package:fincy/features/calendar/month_calendar_card.dart';
import 'package:fincy/features/transaction/transaction_row.dart';
import 'package:fincy/widgets/states.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/widgets.dart' show Semantics;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../support/premium_support.dart';
import '../support/shell_harness.dart';

/// "No wrong data" (#95, #115): during the first read every on-device total
/// says "Reading your messages" and shows no amount; when the settled signal
/// turns true the real total takes its place by itself. A later read keeps
/// the last settled numbers and switches to the new ones in one step.
final _reading = find.text('Reading your messages');

// Two debits of 120.00 and 250.00 in December 2026 (see sampleMessages).
const _spent = Paise(37000);

/// The engine of the app [_open] pumped.
late FincyEngine _engine;

Future<StreamController<bool>> _open(
  WidgetTester tester,
  String path, {
  List<Override> extra = const [],
}) async {
  final settled = StreamController<bool>();
  addTearDown(settled.close);
  final rig = await PremiumRig.create();
  final engine = _engine = await openEngine(tester, messages: sampleMessages);
  await tester.runAsync(() => engine.setBudget(monthlyPaise: 100000000));
  await pumpApp(
    tester,
    engine,
    initialLocation: path,
    reducedMotion: true,
    keys: rig.keys,
    settle: false,
    overrides: [
      ...rig.screenOverrides(),
      entitlementProvider.overrideWithValue(const Entitlement(premium: true)),
      settledProvider.overrideWith((ref) => settled.stream),
      ...extra,
    ],
  );
  return settled;
}

Future<void> _set(
  WidgetTester tester,
  StreamController<bool> settled,
  bool value,
) async {
  settled.add(value);
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
}

Finder _money(Paise p) =>
    find.text(formatRupees(p, paise: true), findRichText: true);

/// A payment that arrives while a read runs: 99.00 to a shop, on 9 Dec.
final _newDebit = fixtureSms(
  'hdfc_upi_sent',
  receivedAt: DateTime.utc(2026, 12, 9, 3),
  rename: {
    'SWIGGY': 'RAMESH STALL',
    'Rs.250.00': 'Rs.99.00',
    '634512345678': '634599999999',
  },
);

/// Saves [_newDebit] on the app's own clock: drift's watch queries run in the
/// test's fake zone, so a write from `runAsync` would wait on them forever.
Future<void> _ingest(WidgetTester tester) async {
  var saved = false;
  unawaited(_engine.ingest([_newDebit]).then((_) => saved = true));
  for (var i = 0; i < 20 && !saved; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(saved, isTrue);
}

/// The overall budget card's spoken label: "Overall, ₹x of ₹y, …".
String? _overall(WidgetTester tester) => tester
    .widget<Semantics>(
      find.byWidgetPredicate(
        (w) =>
            w is Semantics &&
            (w.properties.label?.startsWith('Overall') ?? false),
      ),
    )
    .properties
    .label;

Paise? _hero(WidgetTester tester) =>
    tester.widget<HeroCard>(find.byType(HeroCard)).amount;

void main() {
  shellTest('Home: a later read keeps the settled total, then switches once', (
    tester,
  ) async {
    final settled = await _open(tester, '/home');
    await _set(tester, settled, true);
    final before = _hero(tester);
    expect(before, isNotNull);

    await _set(tester, settled, false);
    await _ingest(tester);
    expect(_hero(tester), before, reason: 'the snapshot holds');
    expect(_reading, findsNothing);
    expect(find.byType(MonthCalendarCard), findsOneWidget);

    await _set(tester, settled, true);
    final after = _hero(tester);
    expect(after, isNotNull);
    expect(after!.value, greaterThan(before!.value));
  });

  shellTest('Budgets: a later read keeps the usage on screen', (tester) async {
    final settled = await _open(tester, '/budgets');
    await _set(tester, settled, true);
    final shown = _overall(tester);
    expect(shown, contains(' of '));

    await _set(tester, settled, false);
    await _ingest(tester);
    expect(_reading, findsNothing);
    expect(_overall(tester), shown);

    await _set(tester, settled, true);
    expect(_overall(tester), isNot(shown));
  });

  shellTest('Home: reading while unsettled, then the real totals', (
    tester,
  ) async {
    final settled = await _open(tester, '/home');
    await _set(tester, settled, false);
    expect(_reading, findsWidgets);
    expect(find.byType(MonthCalendarCard), findsNothing);
    expect(
      find.descendant(
        of: find.byType(HeroCard),
        matching: find.textContaining('₹', findRichText: true),
      ),
      findsNothing,
    );

    await _set(tester, settled, true);
    expect(find.byType(MonthCalendarCard), findsOneWidget);
    expect(find.byType(ReadingState), findsNothing);
    expect(
      find.descendant(
        of: find.byType(HeroCard),
        matching: find.textContaining('₹', findRichText: true),
      ),
      findsOneWidget,
    );
  });

  shellTest('Home: before the first signal nothing is drawn as a total', (
    tester,
  ) async {
    await _open(tester, '/home');
    await tester.pump(const Duration(seconds: 1));
    expect(_reading, findsWidgets);
    expect(find.byType(MonthCalendarCard), findsNothing);
  });

  shellTest('Insights: reading, then the figures', (tester) async {
    final settled = await _open(tester, '/insights');
    await _set(tester, settled, false);
    expect(_reading, findsWidgets);
    expect(_money(_spent), findsNothing);

    await _set(tester, settled, true);
    expect(find.byType(ReadingState), findsNothing);
  });

  shellTest('Budgets: reading, then the usage', (tester) async {
    final settled = await _open(tester, '/budgets');
    await _set(tester, settled, false);
    expect(_reading, findsOneWidget);
    expect(find.textContaining('left of'), findsNothing);

    await _set(tester, settled, true);
    expect(_reading, findsNothing);
    expect(find.textContaining('left of'), findsOneWidget);
  });

  shellTest('Transactions: month card reads, rows still show', (tester) async {
    final settled = await _open(tester, '/transactions');
    await _set(tester, settled, false);
    expect(_reading, findsOneWidget);
    expect(find.byType(TransactionRow), findsWidgets);

    await _set(tester, settled, true);
    expect(_reading, findsNothing);
  });

  shellTest('Trends: reading, then the bars', (tester) async {
    final settled = await _open(tester, '/trends');
    await _set(tester, settled, false);
    expect(_reading, findsOneWidget);

    await _set(tester, settled, true);
    expect(_reading, findsNothing);
  });

  shellTest('Recurring: reading, then the list', (tester) async {
    final settled = await _open(tester, '/recurring');
    await _set(tester, settled, false);
    expect(_reading, findsOneWidget);

    await _set(tester, settled, true);
    expect(_reading, findsNothing);
  });
}
