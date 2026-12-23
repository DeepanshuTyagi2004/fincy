import 'package:fincy/app/mask_amounts.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/insights/habit_card.dart';
import 'package:fincy/features/insights/insights_providers.dart';
import 'package:fincy/features/insights/pattern_rows.dart';
import 'package:fincy/features/insights/patterns_section.dart';
import 'package:fincy/l10n/gen/app_localizations.dart';
import 'package:fincy/widgets/dot_digits.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../support/pump_fincy.dart';
import '../support/shell_harness.dart';

final _now = DateTime.utc(2026, 12, 9, 6);

PatternCandidate _insight(String id, {int tenths = 40}) => PatternCandidate(
  id: id,
  kind: PatternKind.foodDelivery,
  rule: null,
  category: null,
  status: PatternStatus.insight,
  evidence: 30,
  facts: {'count': 30, 'perWeekX10': tenths, 'peakHour': 19},
);

PatternCandidate _ask(String id) => PatternCandidate(
  id: id,
  kind: PatternKind.rides,
  rule: const PatternRule(
    weekdays: {1, 2, 3, 4, 5},
    startHour: 8,
    endHour: 10,
    minPaise: 8000,
    maxPaise: 15000,
    scope: PayeeScope.newPayees,
  ),
  category: 'transport',
  status: PatternStatus.suggested,
  evidence: 75,
  facts: const {'count': 75, 'minPaise': 8000, 'maxPaise': 15000},
);

HabitsData _data({
  Paise? median = const Paise(125000),
  int? people = 32,
  ({int weekday, int percent})? day = (weekday: 5, percent: 31),
}) => HabitsData(
  heat: const [],
  peak: null,
  afterSalary: null,
  medianPayment: median,
  peoplePercent: people,
  biggestDay: day,
);

Override _patterns(List<PatternCandidate> list) =>
    patternsProvider.overrideWith((ref) => Stream.value(list));

Override _habits(HabitsData? data) =>
    habitsProvider.overrideWith((ref) async => data);

/// The provider's list for fixed sources, read the way the app reads it.
Future<List<HabitCard>> _cards(
  WidgetTester tester,
  List<PatternCandidate> patterns,
  HabitsData? data,
) async {
  final c = ProviderContainer(overrides: [_patterns(patterns), _habits(data)]);
  // Listening keeps the sources running while the events are delivered.
  c
    ..listen(patternsProvider, (_, _) {})
    ..listen(habitsProvider, (_, _) {})
    ..listen(habitCardsProvider, (_, _) {});
  await tester.runAsync(pumpEventQueue);
  final cards = c.read(habitCardsProvider);
  c.dispose();
  return cards;
}

Future<void> _pump(
  WidgetTester tester,
  FincyEngine engine,
  Widget child, {
  List<Override> overrides = const [],
  double textScale = 1,
  Size size = const Size(390, 844),
}) => pumpFincy(
  tester,
  ProviderScope(
    overrides: [engineProvider.overrideWithValue(engine), ...overrides],
    child: Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: child,
      ),
    ),
  ),
  textScale: textScale,
  size: size,
);

void main() {
  group('habitCardsProvider', () {
    testWidgets('insight patterns first, then the three facts', (tester) async {
      final cards = await _cards(tester, [
        _ask('rides:1'),
        _insight('food'),
        _insight('food2', tenths: 25),
      ], _data());
      expect(cards.map((c) => c.key).toList(), [
        'pattern-food',
        'pattern-food2',
        'habit-biggest-day',
        'habit-median',
        'habit-people',
      ]);
      expect(cards.map((c) => c.figure).toList(), [
        '4',
        '2.5',
        '31%',
        '1,250',
        '32%',
      ]);
      expect(cards.map((c) => c.isAmount).toList(), [
        false,
        false,
        false,
        true,
        false,
      ]);
    });

    testWidgets('a fact with nothing to say is left out', (tester) async {
      final none = await _cards(
        tester,
        const [],
        _data(median: null, people: null, day: null),
      );
      expect(none, isEmpty);
      final onlyPeople = await _cards(
        tester,
        const [],
        _data(median: null, day: null),
      );
      expect(onlyPeople.map((c) => c.key).toList(), ['habit-people']);
    });

    testWidgets('no habits data yet: patterns only', (tester) async {
      final cards = await _cards(tester, [_insight('food')], null);
      expect(cards.map((c) => c.key).toList(), ['pattern-food']);
    });

    testWidgets('the sentences', (tester) async {
      await tester.runAsync(() => initializeDateFormatting('en'));
      final l10n = (await tester.runAsync(
        () => AppLocalizations.delegate.load(const Locale('en')),
      ))!;
      final cards = await _cards(tester, [_insight('food')], _data());
      expect(cards.map((c) => c.facts(l10n, 'en')).skip(1).toList(), [
        'of your spending lands on Fridays',
        'your typical payment, in ₹',
        'goes to people, not shops',
      ]);
    });
  });

  group('HabitTile', () {
    shellTest('a rupee figure hides while amounts are hidden', (tester) async {
      final engine = await openEngine(tester);
      final median = habitCardsOf(
        const [],
        _data(),
        _now,
      ).firstWhere((c) => c.key == 'habit-median');
      Widget tile(bool masked) => AmountMask(
        masked: masked,
        child: Builder(
          builder: (context) => HabitTile.card(median, context: context),
        ),
      );
      final semantics = tester.ensureSemantics();
      await _pump(tester, engine, tile(true));
      // A screen reader hears the figure, but not while it is hidden.
      expect(
        find.bySemanticsLabel('your typical payment, in ₹'),
        findsOneWidget,
      );
      expect(find.text(maskedAmount), findsOneWidget);
      expect(find.byType(DotDigits), findsNothing);
      expect(find.text('your typical payment, in ₹'), findsOneWidget);
      await _pump(tester, engine, tile(false));
      expect(find.text(maskedAmount), findsNothing);
      expect(find.byType(DotDigits), findsOneWidget);
      expect(
        find.bySemanticsLabel('${median.figure} your typical payment, in ₹'),
        findsOneWidget,
      );
      semantics.dispose();
    });

    shellTest('a percent figure is not masked', (tester) async {
      final engine = await openEngine(tester);
      final people = habitCardsOf(const [], _data(), _now).last;
      await _pump(
        tester,
        engine,
        AmountMask(
          masked: true,
          child: Builder(
            builder: (context) => HabitTile.card(people, context: context),
          ),
        ),
      );
      expect(find.byType(DotDigits), findsOneWidget);
      expect(find.text(maskedAmount), findsNothing);
    });
  });

  group('one list, one card', () {
    final patterns = [for (var i = 0; i < 3; i++) _insight('food$i')];

    shellTest('Insights shows four, View all shows every habit', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      final overrides = [_patterns(patterns), _habits(_data())];
      await _pump(
        tester,
        engine,
        const PatternsSection(),
        overrides: overrides,
      );
      expect(find.byType(HabitTile), findsNWidgets(PatternsSection.habitLimit));
      await _pump(
        tester,
        engine,
        const PatternsSection.all(),
        overrides: overrides,
      );
      expect(find.byType(HabitTile), findsNWidgets(6));
      expect(find.byKey(const ValueKey('habit-median')), findsOneWidget);
      expect(find.byKey(const ValueKey('pattern-food2')), findsOneWidget);
    });

    shellTest('only facts, no patterns: the habits still show', (tester) async {
      final engine = await openEngine(tester);
      await _pump(
        tester,
        engine,
        const PatternsSection.all(),
        overrides: [_patterns(const []), _habits(_data())],
      );
      expect(find.text('No patterns yet'), findsNothing);
      expect(find.byType(HabitTile), findsNWidgets(3));
    });

    shellTest('HabitGrid: same cards, no overflow at large text', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      final cards = habitCardsOf(patterns, _data(), _now);
      await _pump(
        tester,
        engine,
        HabitGrid(cards),
        textScale: 2,
        size: const Size(320, 640),
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(HabitTile), findsNWidgets(cards.length));
    });
  });
}
