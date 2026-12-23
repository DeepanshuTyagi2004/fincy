import 'dart:async';

import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy/app/format.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/features/insights/compare_periods.dart';
import 'package:fincy/features/insights/habits_page.dart';
import 'package:fincy/features/insights/insights_providers.dart';
import 'package:fincy/features/insights/pattern_rows.dart';
import 'package:fincy/features/transactions/transaction_filter.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../support/entries.dart';
import '../support/shell_harness.dart';

List<List<Paise>> _heat({int friday = 4000}) => [
  for (var d = 0; d < 7; d++)
    [
      for (var b = 0; b < 12; b++)
        Paise(d == 4 && b == 7 ? friday : (b == 3 ? 700 : 0)),
    ],
];

HabitsData _data({
  List<List<Paise>>? heat,
  HeatPeak? peak = (weekday: 5, band: 7, category: 'food'),
  bool salary = true,
}) => HabitsData(
  heat: heat ?? _heat(),
  peak: peak,
  afterSalary: salary
      ? (
          firstWeekPercent: 41,
          weeks: const [Paise(1420000), Paise(910000), Paise(640000), Paise(0)],
          lastCycleStart: DateTime.utc(2026, 11, 30, 20),
        )
      : null,
  medianPayment: const Paise(18000),
  peoplePercent: 32,
  biggestDay: (weekday: 6, percent: 31),
);

PatternCandidate _ask(String id, {String? category = 'transport'}) =>
    PatternCandidate(
      id: id,
      kind: PatternKind.rides,
      rule: const PatternRule(
        weekdays: {1, 2, 3, 4, 5},
        startHour: 18,
        endHour: 21,
        minPaise: 8700,
        maxPaise: 25700,
        scope: PayeeScope.newPayees,
      ),
      category: category,
      status: PatternStatus.suggested,
      evidence: 38,
      facts: const {
        'count': 38,
        'minPaise': 8700,
        'maxPaise': 25700,
        'startHour': 18,
        'endHour': 21,
      },
    );

PatternCandidate _insight(PatternKind kind, int tenths) => PatternCandidate(
  id: '${kind.name}::::',
  kind: kind,
  rule: null,
  category: null,
  status: PatternStatus.insight,
  evidence: 30,
  facts: {
    'count': 30,
    'perWeekX10': tenths,
    'peakHour': 20,
    'medianPaise': 400,
  },
);

Future<void> _open(
  WidgetTester tester,
  FincyEngine engine, {
  required List<Override> overrides,
  bool settle = true,
}) => pumpApp(
  tester,
  engine,
  initialLocation: Routes.insightsHabits,
  overrides: overrides,
  settle: settle,
);

Override _habits(Future<HabitsData?> Function() read) =>
    habitsProvider.overrideWith((ref) => read());

Override _patterns(List<PatternCandidate> list) =>
    patternsProvider.overrideWith((ref) => Stream.value(list));

void main() {
  test('heat levels: none, then 1 to 4 by share of the busiest cell', () {
    const max = Paise(1000);
    expect(heatLevel(const Paise(0), max), 0);
    expect(heatLevel(const Paise(1), max), 1);
    expect(heatLevel(const Paise(250), max), 1);
    expect(heatLevel(const Paise(251), max), 2);
    expect(heatLevel(const Paise(750), max), 3);
    expect(heatLevel(const Paise(1000), max), 4);
  });

  shellTest('shows the grid, peak, salary, facts and what waits', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    await _open(
      tester,
      engine,
      overrides: [
        _habits(() async => _data()),
        _patterns([
          for (var i = 0; i < 7; i++) _ask('rides:$i'),
          _insight(PatternKind.foodDelivery, 40),
          _insight(PatternKind.quickCommerce, 25),
        ]),
      ],
    );
    final scroll = find.byType(Scrollable).first;
    expect(find.text('Your habits'), findsOneWidget);
    expect(find.text('When you spend'), findsOneWidget);
    expect(find.text('Peak: Friday 8-10pm · mostly food'), findsOneWidget);
    for (final part in ['Morning', 'Noon', 'Evening', 'Night', 'Mon']) {
      expect(find.text(part), findsOneWidget);
    }
    // Friday evening holds the 8-10pm band.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('heat-5-2')),
        matching: find.text('40'),
      ),
      findsOneWidget,
    );

    await tester.scrollUntilVisible(
      find.text('After salary day'),
      200,
      scrollable: scroll,
    );
    await tester.scrollUntilVisible(
      find.text('22–28'),
      200,
      scrollable: scroll,
    );
    expect(find.text('1–7'), findsOneWidget);
    expect(find.text('₹14,200'), findsOneWidget);

    // The same five habits "Your patterns" has, then how many wait.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('habits-patterns')),
      200,
      scrollable: scroll,
    );
    expect(find.byType(HabitRow), findsNWidgets(5));
    expect(find.textContaining('Food delivery: 4 orders'), findsOneWidget);
    expect(find.textContaining('Quick delivery: 2.5 orders'), findsOneWidget);
    expect(find.text('your typical payment'), findsOneWidget);
    expect(find.text('₹180'), findsOneWidget);
    expect(find.text('goes to people, not shops'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('habits-patterns')),
        matching: find.text('7'),
      ),
      findsOneWidget,
    );
    expect(find.byType(PatternAskCard), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey('habits-patterns')));
    await tester.pumpAndSettle();
    expect(find.text('Needs your OK'), findsOneWidget);
    expect(find.byType(PatternAskCard), findsWidgets);
  });

  shellTest('answering: a failure shows the snack, a category is asked for', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    await pumpApp(
      tester,
      engine,
      initialLocation: Routes.insightsPatterns,
      overrides: [
        _habits(() async => null),
        _patterns([_ask('rides:1'), _ask('rides:2', category: null)]),
      ],
    );

    // The engine does not know these ids, so answering fails and says so.
    final notThis = find.byKey(const ValueKey('pattern-not-this')).first;
    await tester.ensureVisible(notThis);
    await tester.tap(notThis);
    await tester.pumpAndSettle();
    expect(find.text('Could not save that. Try again.'), findsOneWidget);

    // The message leaves before it can cover the last button.
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();

    // No suggested category: the picker opens first; closing it answers nothing.
    final lastYes = find.byKey(const ValueKey('pattern-yes')).last;
    await tester.ensureVisible(lastYes);
    await tester.pumpAndSettle();
    await tester.tap(lastYes);
    await tester.pumpAndSettle();
    expect(find.text('Food'), findsWidgets);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    final firstYes = find.byKey(const ValueKey('pattern-yes')).first;
    await tester.ensureVisible(firstYes);
    await tester.pumpAndSettle();
    await tester.tap(firstYes);
    await tester.pumpAndSettle();
    expect(find.text('Could not save that. Try again.'), findsWidgets);
  });

  shellTest('a grid cell lists exactly the payments it sums', (tester) async {
    final engine = await openEngine(tester, messages: sampleMessages);
    final entries = (await tester.runAsync(() => engine.watchLedger().first))!;
    final clock = DateTime.utc(2026, 12, 9, 12);
    final data = (await tester.runAsync(
      () => readHabits(engine, entries, clock),
    ))!;
    for (var d = 0; d < 7; d++) {
      for (final (p, part) in DayPart.values.indexed) {
        final sum = data.heat[d]
            .skip(p * 3)
            .take(3)
            .fold(0, (a, v) => a + v.value);
        final route = periodListRoute(
          heatmapRange(clock),
          weekday: d + 1,
          insight: InsightFilters(dayPart: part),
        );
        final listed = filterEntries(
          entries.where((e) => !e.excluded).toList(),
          TransactionFilter.fromQuery(Uri.parse(route).queryParameters),
          clock,
        );
        expect(
          listed.fold(0, (a, e) => a + e.amount.value),
          sum,
          reason: 'day ${d + 1}, ${part.name}',
        );
      }
    }
  });

  shellTest('no spend, no salary, nothing to confirm: each says why', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    await _open(
      tester,
      engine,
      overrides: [
        _habits(
          () async => HabitsData(
            heat: _heat(friday: 0),
            peak: null,
            afterSalary: null,
            medianPayment: null,
            peoplePercent: null,
            biggestDay: null,
          ),
        ),
        _patterns(const []),
      ],
    );
    final scroll = find.byType(Scrollable).first;
    expect(find.text('No spending in the last 3 months yet.'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text("Fincy hasn't spotted a regular salary yet."),
      200,
      scrollable: scroll,
    );
    await tester.scrollUntilVisible(
      find.text('Nothing needs your OK right now.'),
      200,
      scrollable: scroll,
    );
    expect(find.text('₹0'), findsNothing);
    expect(find.textContaining('%'), findsNothing);
  });

  shellTest('not settled: reading, no figures', (tester) async {
    final engine = await openEngine(tester);
    await _open(tester, engine, overrides: [_habits(() async => null)]);
    expect(find.text('Reading your messages'), findsOneWidget);
    expect(find.text('When you spend'), findsNothing);
  });

  shellTest('loading', (tester) async {
    final engine = await openEngine(tester);
    final never = Completer<HabitsData?>();
    await _open(
      tester,
      engine,
      overrides: [_habits(() => never.future)],
      settle: false,
    );
    await tester.pump();
    expect(find.text('Looking at your habits'), findsOneWidget);
  });

  shellTest('an error offers Try again', (tester) async {
    final engine = await openEngine(tester);
    var calls = 0;
    await _open(
      tester,
      engine,
      overrides: [
        _habits(() async {
          calls++;
          throw StateError('x');
        }),
      ],
    );
    expect(find.text('Could not load your habits'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(calls, 2);
  });

  shellTest('real engine: unsettled shows reading, settled shows figures', (
    tester,
  ) async {
    final engine = await openEngine(tester, messages: sampleMessages);
    final entries = (await tester.runAsync(() => engine.watchLedger().first))!;
    Future<void> open(bool settled) async {
      await _open(
        tester,
        engine,
        settle: false,
        overrides: [
          ledgerProvider.overrideWith((ref) => Stream.value(entries)),
          settledProvider.overrideWith((ref) => Stream.value(settled)),
          _patterns(const []),
        ],
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();
    }

    await open(false);
    expect(find.text('Reading your messages'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());

    await open(true);
    expect(find.text('When you spend'), findsOneWidget);
    expect(find.textContaining('Peak:'), findsOneWidget);
  });

  shellTest('readHabits: figures from a real ledger', (tester) async {
    final engine = await openEngine(tester, messages: sampleMessages);
    final entries = (await tester.runAsync(() => engine.watchLedger().first))!;
    final data = (await tester.runAsync(
      () => readHabits(engine, entries, DateTime.utc(2026, 12, 9, 12)),
    ))!;
    expect(data.peak, isNotNull);
    expect(data.afterSalary, isNull);
    expect(data.medianPayment, isNotNull);
    expect(data.peoplePercent, inInclusiveRange(0, 100));
    expect(data.biggestDay, isNotNull);
  });

  test('the default settled provider listens to the engine', () async {
    final engine = await openMemoryEngine();
    addTearDown(engine.close);
    final container = ProviderContainer(
      overrides: [engineProvider.overrideWithValue(engine)],
    );
    addTearDown(container.dispose);
    // Starts the engine's stream; its first value needs real time.
    expect(container.read(settledProvider).isLoading, isTrue);
  });

  test('peakOf sums a cell per category and names the biggest', () {
    LedgerEntry spend(int paise, String category) => LedgerEntry(
      id: paise,
      amount: Paise(paise),
      direction: Direction.debit,
      ledgerClass: LedgerClass.spend,
      // Friday 2026-12-04, 20:30 IST: weekday 5, band 7.
      occurredAt: DateTime.utc(2026, 12, 4, 15),
      bank: 'hdfc',
      method: PaymentMethod.upi,
      category: category,
    );
    final peak = peakOf(_heat(), [
      spend(100, 'food'),
      spend(200, 'food'),
      spend(250, 'transport'),
    ]);
    expect(peak, (weekday: 5, band: 7, category: 'food'));
  });

  group('the salary weeks are the latest cycle', () {
    // Credited 2026-10-01 01:30 IST, so week 1 is IST 10-01 to 10-07.
    final credited = DateTime.utc(2026, 9, 30, 20);
    SalaryCycle cycle(DateTime at) => SalaryCycle(
      payer: 'ACME',
      creditedAt: at,
      amount: const Paise(5000000),
      weekSpend: const [Paise(1), Paise(1), Paise(1), Paise(1)],
    );
    LedgerEntry spend(
      int id,
      int paise,
      DateTime at, {
      bool excluded = false,
    }) => entry(id: id, paise: paise, at: at, excluded: excluded);

    final entries = [
      // Earlier in the credit day: IST calendar days count, not the instant.
      spend(1, 400, DateTime.utc(2026, 9, 30, 19)),
      spend(2, 300, DateTime.utc(2026, 10, 7, 20)),
      spend(3, 200, DateTime.utc(2026, 10, 15, 6)),
      spend(4, 100, DateTime.utc(2026, 10, 28, 6)),
      // Before the credit day, after week 4, excluded and income: none count.
      spend(5, 999, DateTime.utc(2026, 9, 30, 6)),
      spend(6, 999, DateTime.utc(2026, 10, 29, 6)),
      spend(7, 999, DateTime.utc(2026, 10, 2, 6), excluded: true),
      entry(id: 8, paise: 999, direction: Direction.credit, at: credited),
    ];

    test('figure and opened list agree for every week', () {
      expect(afterSalaryOf(const [], entries), isNull);
      expect(afterSalaryOf([cycle(credited)], const []), isNull);
      final r = afterSalaryOf([
        cycle(DateTime.utc(2026, 8, 31, 20)),
        cycle(credited),
        cycle(DateTime.utc(2026, 7, 31, 20)),
      ], entries)!;
      expect(r.weeks.map((w) => w.value), [400, 300, 200, 100]);
      expect(r.firstWeekPercent, 40);
      expect(r.lastCycleStart, credited);
      final now = DateTime.utc(2026, 12, 9);
      for (var w = 0; w < r.weeks.length; w++) {
        final q = Uri.parse(salaryWeekRoute(credited, w)).queryParameters;
        final listed = filterEntries(
          entries.where((e) => !e.excluded).toList(),
          TransactionFilter.fromQuery(q),
          now,
        );
        expect(
          listed.fold(0, (sum, e) => sum + e.amount.value),
          r.weeks[w].value,
          reason: 'week ${w + 1}',
        );
      }
    });
  });

  group('After salary respects the Free history', () {
    // Credited 2026-10-01 01:30 IST; Free from 2026-10-01 00:00 IST.
    final credited = DateTime.utc(2026, 9, 30, 20);
    SalaryCycle cycle(DateTime at) => SalaryCycle(
      payer: 'ACME',
      creditedAt: at,
      amount: const Paise(5000000),
      weekSpend: const [Paise(1), Paise(1), Paise(1), Paise(1)],
    );
    final entries = [entry(id: 1, paise: 400, at: DateTime.utc(2026, 10, 2))];
    final windowStart = istMonthStartUtc(
      DateTime.utc(2026, 12, 9),
      monthsBack: 2,
    );

    test('a cycle credited inside the window shows; outside, none', () {
      expect(
        afterSalaryOf([cycle(credited)], entries, fromUtc: windowStart),
        isNotNull,
      );
      expect(
        afterSalaryOf(
          [cycle(credited)],
          entries,
          fromUtc: windowStart.add(const Duration(days: 1)),
        ),
        isNull,
      );
      // Premium: no limit.
      expect(afterSalaryOf([cycle(credited)], entries), isNotNull);
    });

    for (final premium in [false, true]) {
      shellTest('habitsProvider passes the plan (premium: $premium)', (
        tester,
      ) async {
        final engine = await openEngine(tester, messages: sampleMessages);
        final container = ProviderContainer(
          overrides: [
            engineProvider.overrideWithValue(engine),
            settledProvider.overrideWith((ref) => Stream.value(true)),
            nowProvider.overrideWithValue(DateTime.utc(2026, 12, 9, 12)),
            firstReadProvider.overrideWithValue(false),
            entitlementProvider.overrideWithValue(
              premium
                  ? const Entitlement(premium: true)
                  : Entitlement.unconfirmedFree,
            ),
          ],
        );
        addTearDown(container.dispose);
        final data = await tester.runAsync(() {
          // Listened to in real time: work started on the fake clock may never end.
          addTearDown(container.listen(habitsProvider, (_, _) {}).close);
          return container.read(habitsProvider.future);
        });
        expect(data, isNotNull);
      });
    }
  });

  group('both heatmaps cover the whole of today', () {
    final clock = DateTime.utc(2026, 12, 9, 12);

    test('the window ends at the next IST midnight', () {
      final range = heatmapRange(clock);
      expect(range.fromUtc, istMonthStartUtc(clock, monthsBack: 2));
      expect(range.toUtc, DateTime.utc(2026, 12, 9, 18, 30));
    });

    shellTest('a payment stamped later today is on both', (tester) async {
      final engine = await openEngine(
        tester,
        messages: [
          // 18:00 IST, half an hour after the clock (17:30 IST).
          fixtureSms(
            'hdfc_upi_sent',
            receivedAt: DateTime.utc(2026, 12, 9, 12, 30),
          ),
        ],
      );
      final entries = (await tester.runAsync(
        () => engine.watchLedger().first,
      ))!;
      expect(entries.single.occurredAt.isAfter(clock), isTrue);
      final habits = (await tester.runAsync(
        () => readHabits(engine, entries, clock),
      ))!;
      final container = ProviderContainer(
        overrides: [
          engineProvider.overrideWithValue(engine),
          settledProvider.overrideWith((ref) => Stream.value(true)),
          nowProvider.overrideWithValue(clock),
        ],
      );
      addTearDown(container.dispose);
      final mini = (await tester.runAsync(() {
        // Listened to in real time: work started on the fake clock may never end.
        addTearDown(container.listen(spendHeatmapProvider, (_, _) {}).close);
        return container.read(spendHeatmapProvider.future);
      }))!;
      int total(List<List<Paise>> h) =>
          h.expand((r) => r).fold(0, (a, p) => a + p.value);
      expect(total(habits.heat), entries.single.amount.value);
      expect(total(mini), total(habits.heat));
      expect(habits.medianPayment, entries.single.amount);
    });
  });

  test('engineFilters maps every Compare filter', () {
    final f = engineFilters((
      category: 'food',
      payee: PayeeKind.shop,
      bank: 'HDFC',
      method: PaymentMethod.card,
      day: DayKind.weekend,
      part: DayPart.night,
    ));
    expect(f.categories, {'food'});
    expect(f.payeeKind, PayeeKind.shop);
    expect(f.bank, 'HDFC');
    expect(f.method, PaymentMethod.card);
    expect(f.dayKind, DayKind.weekend);
    expect(f.dayPart, DayPart.night);
    expect(engineFilters(noCompareFilters).categories, isNull);
  });
}
