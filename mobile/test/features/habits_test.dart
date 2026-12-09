import 'dart:async';

import 'package:fincy/app/providers.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/features/insights/habits_page.dart';
import 'package:fincy/features/insights/insights_providers.dart';
import 'package:fincy/features/insights/pattern_rows.dart';
import 'package:fincy/widgets/dot_digits.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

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

  shellTest('shows the heatmap, peak, salary, patterns and tiles', (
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
    expect(find.text('6 am'), findsOneWidget);
    expect(find.text('Mon'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('After salary day'),
      200,
      scrollable: scroll,
    );
    // The after-salary figure, plus the same five habit cards View all has.
    expect(find.byType(DotDigits), findsNWidgets(6));
    expect(find.byType(HabitTile), findsNWidgets(5));
    expect(find.text('W1'), findsOneWidget);
    expect(find.text('W4'), findsOneWidget);

    // Five rows at most, however many wait.
    await tester.scrollUntilVisible(
      find.text('View all'),
      200,
      scrollable: scroll,
    );
    expect(find.byType(PatternAskCard), findsNWidgets(5));
    expect(find.byKey(const ValueKey('pattern-yes')), findsNWidgets(5));

    await tester.scrollUntilVisible(
      find.text('of your spending lands on Saturdays'),
      200,
      scrollable: scroll,
    );
    expect(find.textContaining('Food delivery: 4 orders'), findsOneWidget);
    expect(find.textContaining('Quick delivery: 2.5 orders'), findsOneWidget);
    expect(find.text('your typical payment, in ₹'), findsOneWidget);
    expect(find.text('goes to people, not shops'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.scrollUntilVisible(
      find.text('View all'),
      -200,
      scrollable: scroll,
    );
    await tester.tap(find.text('View all'));
    await tester.pumpAndSettle();
  });

  shellTest('answering: a failure shows the snack, a category is asked for', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    await _open(
      tester,
      engine,
      overrides: [
        _habits(() async => _data()),
        _patterns([_ask('rides:1'), _ask('rides:2', category: null)]),
      ],
    );
    final scroll = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('View all'),
      200,
      scrollable: scroll,
    );

    // The engine does not know these ids, so answering fails and says so.
    final notThis = find.byKey(const ValueKey('pattern-not-this')).first;
    await tester.ensureVisible(notThis);
    await tester.tap(notThis);
    await tester.pumpAndSettle();
    expect(find.text('Could not save that. Try again.'), findsOneWidget);

    // No suggested category: the picker opens first; closing it answers nothing.
    final lastYes = find.byKey(const ValueKey('pattern-yes')).last;
    await tester.ensureVisible(lastYes);
    await tester.tap(lastYes);
    await tester.pumpAndSettle();
    expect(find.text('Food'), findsWidgets);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    final firstYes = find.byKey(const ValueKey('pattern-yes')).first;
    await tester.ensureVisible(firstYes);
    await tester.tap(firstYes);
    await tester.pumpAndSettle();
    expect(find.text('Could not save that. Try again.'), findsWidgets);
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

  test('afterSalaryOf averages the weeks and shares the first one', () {
    expect(afterSalaryOf(const []), isNull);
    SalaryCycle cycle(List<int> weeks) => SalaryCycle(
      payer: 'ACME',
      creditedAt: DateTime.utc(2026, 10),
      amount: const Paise(5000000),
      weekSpend: [for (final w in weeks) Paise(w)],
    );
    expect(
      afterSalaryOf([
        cycle([0, 0, 0, 0]),
      ]),
      isNull,
    );
    final r = afterSalaryOf([
      cycle([400, 300, 200, 100]),
      cycle([600, 100, 100, 100]),
    ])!;
    expect(r.firstWeekPercent, 53);
    expect(r.weeks.map((w) => w.value), [500, 200, 150, 100]);
    expect(r.lastCycleStart, DateTime.utc(2026, 10));
  });
}
