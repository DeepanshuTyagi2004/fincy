import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/inbox/inbox_store.dart';
import 'package:fincy/features/inbox/notice_prefs.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/app/theme/fincy_colors.dart';
import 'package:fincy/app/theme/tokens.dart';
import 'package:fincy/features/insights/insights_providers.dart';
import 'package:fincy/features/insights/pattern_rows.dart';
import 'package:fincy/features/insights/patterns_page.dart';
import 'package:fincy/features/insights/patterns_section.dart';
import 'package:fincy/features/transaction/pattern_label.dart';
import 'package:fincy/l10n/gen/app_localizations.dart';
import 'package:fincy/widgets/dot_digits.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/store/database.dart'
    show TransactionsCompanion;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';
import '../support/shell_harness.dart';

PatternRule _rule({
  Set<int> weekdays = const {1, 2, 3, 4, 5},
  int startHour = 8,
  int endHour = 10,
}) => PatternRule(
  weekdays: weekdays,
  startHour: startHour,
  endHour: endHour,
  minPaise: 8000,
  maxPaise: 15000,
  scope: PayeeScope.newPayees,
);

PatternCandidate _candidate({
  String id = 'rides:12345:8:1-3:',
  PatternKind kind = PatternKind.rides,
  PatternRule? rule,
  String? category = 'transport',
  PatternStatus status = PatternStatus.suggested,
  Map<String, int>? facts,
}) => PatternCandidate(
  id: id,
  kind: kind,
  rule: rule ?? _rule(),
  category: category,
  status: status,
  evidence: 75,
  facts:
      facts ??
      const {
        'count': 75,
        'minPaise': 8000,
        'maxPaise': 15000,
        'medianPaise': 11000,
        'startHour': 8,
        'endHour': 10,
      },
);

final _foodHabit = _candidate(
  id: 'foodDelivery::::',
  kind: PatternKind.foodDelivery,
  rule: null,
  category: null,
  status: PatternStatus.insight,
  facts: const {
    'count': 30,
    'perWeekX10': 40,
    'peakHour': 19,
    'medianPaise': 40000,
  },
);

/// A regular payee with one amount and no category: Yes asks for one.
final _canteenAsk = _candidate(
  id: 'regularPayee:canteen',
  kind: PatternKind.regularPayee,
  category: null,
  facts: const {
    'count': 12,
    'minPaise': 25000,
    'maxPaise': 25000,
    'startHour': 12,
    'endHour': 14,
  },
);

Override _patterns(Stream<List<PatternCandidate>> s) =>
    patternsProvider.overrideWith((ref) => s);

final _yes = find.byKey(const ValueKey('pattern-yes'));
final _notThis = find.byKey(const ValueKey('pattern-not-this'));
final _turnOff = find.byKey(const ValueKey('pattern-turn-off'));

Future<void> _pump(
  WidgetTester tester,
  FincyEngine engine, {
  List<Override> overrides = const [],
  Size size = const Size(390, 844),
  double textScale = 1,
  bool dark = true,
  bool settle = true,
  Widget section = const PatternsSection(),
}) => pumpFincy(
  tester,
  ProviderScope(
    overrides: [
      engineProvider.overrideWithValue(engine),
      // Habit facts are not what these tests are about: none, fixed.
      habitsProvider.overrideWith((ref) async => null),
      // patternsProvider follows the settled snapshot (#115): settled here.
      settledProvider.overrideWith((ref) => Stream.value(true)),
      ...overrides,
    ],
    child: Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: section,
      ),
    ),
  ),
  size: size,
  textScale: textScale,
  dark: dark,
  padding: notch,
  settle: settle,
);

/// Twelve weekday payments to twelve different people at about 08:30 IST,
/// 5 to 8 weeks back: a rides candidate with the category transport.
Future<void> _seedRides(WidgetTester tester, FincyEngine engine) =>
    _seed(tester, engine, hours: 3, amount: null, payee: (i) => 'Person $i');

/// Twelve lunchtime payments of one amount to one canteen: a regular-payee
/// candidate with no category, as the amount is not small.
Future<void> _seedCanteen(WidgetTester tester, FincyEngine engine) => _seed(
  tester,
  engine,
  hours: 7,
  minutes: 30,
  amount: 25000,
  payee: (_) => 'Canteen',
);

Future<void> _seed(
  WidgetTester tester,
  FincyEngine engine, {
  required int hours,
  int minutes = 0,
  required int? amount,
  required String Function(int i) payee,
}) async {
  final today = DateTime.now().toUtc();
  final monday = DateTime.utc(
    today.year,
    today.month,
    today.day,
  ).subtract(Duration(days: today.weekday - 1 + 35));
  await tester.runAsync(() async {
    for (var i = 0; i < 12; i++) {
      await engine.database
          .into(engine.database.transactions)
          .insert(
            TransactionsCompanion.insert(
              amountPaise: amount ?? 8000 + i * 1000,
              direction: 'debit',
              ledgerClass: 'spend',
              occurredAt: monday
                  .subtract(Duration(days: 7 * (i % 4)))
                  .add(
                    Duration(days: i % 5, hours: hours, minutes: minutes + i),
                  ),
              bank: 'HDFC',
              method: 'upi',
              counterparty: Value(payee(i)),
            ),
          );
    }
    await engine.reclassify();
  });
}

void main() {
  group('text', () {
    late AppLocalizations l10n;
    setUp(() async {
      l10n = await AppLocalizations.delegate.load(const Locale('en'));
    });

    test('a rides pattern reads like the design', () {
      final c = _candidate();
      expect(patternTitle(l10n, c), 'Weekday morning rides');
      expect(patternFacts(l10n, c), '75 payments · usually ₹80-150 · 8-10am');
    });

    test('one amount reads as a single value, not a range', () {
      expect(
        patternFacts(l10n, _canteenAsk),
        '12 payments · usually ₹250 · 12-2pm',
      );
      expect(patternReadouts(l10n, _canteenAsk), [
        ('Count', '12'),
        ('Amount', '₹250'),
        ('Window', '12-2pm'),
      ]);
      expect(patternReadouts(l10n, _candidate()), [
        ('Count', '75'),
        ('Typical', '₹80-150'),
        ('Window', '8-10am'),
      ]);
    });

    test('rides name their days and part of the day', () {
      expect(
        patternTitle(
          l10n,
          _candidate(rule: _rule(weekdays: {6, 7}, startHour: 18, endHour: 21)),
        ),
        'Weekend evening rides',
      );
      for (final (hour, part) in [
        (11, 'morning'),
        (13, 'afternoon'),
        (16, 'afternoon'),
        (17, 'evening'),
      ]) {
        expect(
          patternTitle(
            l10n,
            _candidate(
              rule: _rule(
                weekdays: {1, 2, 3, 4, 5},
                startHour: hour,
                endHour: hour + 2,
              ),
            ),
          ),
          'Weekday $part rides',
        );
      }
      expect(
        patternTitle(
          l10n,
          _candidate(rule: _rule(weekdays: {1, 2, 3, 4, 5, 6, 7})),
        ),
        'Daily morning rides',
      );
      expect(
        patternTitle(l10n, _candidate(rule: _rule(weekdays: {1, 3}))),
        'Regular morning rides',
      );
    });

    test('a ride with no rule still has a name', () {
      const c = PatternCandidate(
        id: 'rides::::',
        kind: PatternKind.rides,
        rule: null,
        category: null,
        status: PatternStatus.insight,
        evidence: 0,
        facts: {},
      );
      expect(patternTitle(l10n, c), 'Regular morning rides');
      expect(patternFacts(l10n, c), '0 payments · usually ₹0 · 12-12am');
    });

    test('every kind has a title and facts', () {
      final kinds = {
        PatternKind.regularPayee: ('Regular payments', '75 payments'),
        PatternKind.recurring: ('Recurring payments', '75 payments · usually'),
        PatternKind.foodDelivery: ('Food delivery', 'Food delivery: 0'),
        PatternKind.quickCommerce: ('Quick delivery', 'Quick delivery: 0'),
        PatternKind.dayParts: ('Daily routine', 'Most of your spending'),
      };
      for (final MapEntry(key: kind, value: (title, facts)) in kinds.entries) {
        final c = _candidate(kind: kind);
        expect(patternTitle(l10n, c), title);
        expect(patternFacts(l10n, c), startsWith(facts));
      }
    });

    test('regular and recurring payments name the payee', () {
      PatternRule payee({String? key, String? name}) => PatternRule(
        weekdays: const {1, 2, 3},
        startHour: 8,
        endHour: 10,
        minPaise: 8000,
        maxPaise: 15000,
        scope: PayeeScope.onePayee,
        payeeKey: key,
        payeeName: name,
      );
      String title(PatternKind kind, PatternRule rule) =>
          patternTitle(l10n, _candidate(kind: kind, rule: rule));
      expect(
        title(
          PatternKind.regularPayee,
          payee(key: 'ramesh kumar', name: 'Ramesh Kumar'),
        ),
        'Regular payments to Ramesh Kumar',
      );
      // Without a stored display name the matching key stands in.
      expect(
        title(PatternKind.recurring, payee(key: 'ramesh@ybl')),
        'Recurring payments to ramesh@ybl',
      );
      expect(
        title(PatternKind.recurring, payee(key: ' ', name: '')),
        'Recurring payments',
      );
    });

    test('a habit says orders a week, with the peak hours', () {
      expect(
        patternFacts(l10n, _foodHabit),
        'Food delivery: 4 orders a week, mostly 7-10pm',
      );
    });

    test('orders a week: one, a fraction and quick delivery baskets', () {
      PatternCandidate habit(PatternKind kind, int x10) => _candidate(
        kind: kind,
        facts: {'perWeekX10': x10, 'peakHour': 11, 'medianPaise': 45000},
      );
      expect(
        patternFacts(l10n, habit(PatternKind.foodDelivery, 10)),
        'Food delivery: 1 order a week, mostly 11am-2pm',
      );
      expect(
        patternFacts(l10n, habit(PatternKind.foodDelivery, 25)),
        'Food delivery: 2.5 orders a week, mostly 11am-2pm',
      );
      expect(
        patternFacts(l10n, habit(PatternKind.quickCommerce, 20)),
        'Quick delivery: 2 orders a week, usually ₹450 each',
      );
    });

    test('day parts name the busiest part and the weekend share', () {
      final c = _candidate(
        kind: PatternKind.dayParts,
        facts: const {
          'morningPct': 10,
          'afternoonPct': 20,
          'eveningPct': 55,
          'nightPct': 15,
          'weekendPct': 30,
        },
      );
      expect(
        patternFacts(l10n, c),
        'Most of your spending is in the evening: 55% of it. 30% falls on '
        'weekends.',
      );
      expect(
        patternFacts(
          l10n,
          _candidate(kind: PatternKind.dayParts, facts: const {'nightPct': 9}),
        ),
        contains('in the night: 9%'),
      );
    });
  });

  group('states', () {
    shellTest('loading shows a message', (tester) async {
      final engine = await openEngine(tester);
      final never = StreamController<List<PatternCandidate>>();
      addTearDown(never.close);
      await _pump(
        tester,
        engine,
        overrides: [_patterns(never.stream)],
        settle: false,
      );
      expect(find.text('Your patterns'), findsOneWidget);
      expect(find.text('Looking for your patterns'), findsOneWidget);
    });

    shellTest('empty explains itself', (tester) async {
      final engine = await openEngine(tester);
      await _pump(
        tester,
        engine,
        overrides: [_patterns(Stream.value(const []))],
      );
      expect(find.text('No patterns yet'), findsOneWidget);
    });

    shellTest('an error offers a retry that works', (tester) async {
      final engine = await openEngine(tester);
      var calls = 0;
      await _pump(
        tester,
        engine,
        overrides: [
          patternsProvider.overrideWith(
            (ref) => calls++ == 0
                ? Stream.error(StateError('boom'))
                : Stream.value([_candidate()]),
          ),
        ],
      );
      expect(find.text('Could not load your patterns'), findsOneWidget);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Weekday morning rides'), findsOneWidget);
    });
  });

  group('cards', () {
    shellTest('a suggested pattern shows its facts with Yes and Not this', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await _pump(
        tester,
        engine,
        overrides: [
          _patterns(Stream.value([_candidate()])),
        ],
      );
      expect(find.text('Weekday morning rides'), findsOneWidget);
      expect(find.text('75'), findsOneWidget);
      expect(find.text('₹80-150'), findsOneWidget);
      expect(find.text('8-10am'), findsOneWidget);
      expect(find.text('Needs your OK'), findsOneWidget);
      expect(find.text('DETECTED · GOES TO TRANSPORT'), findsOneWidget);
      expect(_yes, findsOneWidget);
      expect(_notThis, findsOneWidget);
    });

    shellTest('insight-only cards show facts and no buttons', (tester) async {
      final engine = await openEngine(tester);
      await _pump(
        tester,
        engine,
        overrides: [
          _patterns(Stream.value([_foodHabit])),
        ],
      );
      expect(
        find.text('Food delivery: 4 orders a week, mostly 7-10pm'),
        findsOneWidget,
      );
      expect(_yes, findsNothing);
      expect(_notThis, findsNothing);
      expect(find.text('Turn off'), findsNothing);
      expect(find.textContaining('GOES TO'), findsNothing);
    });

    shellTest('questions come first, then what is applied', (tester) async {
      final engine = await openEngine(tester);
      await _pump(
        tester,
        engine,
        overrides: [
          _patterns(
            Stream.value([
              _foodHabit,
              _candidate(id: 'b', status: PatternStatus.off),
              _candidate(id: 'a', status: PatternStatus.confirmed),
              _candidate(id: 'c'),
            ]),
          ),
        ],
      );
      final order = [
        'Needs your OK',
        'Sorting automatically',
        'Habits',
        'Food delivery: 4 orders a week, mostly 7-10pm',
      ];
      final tops = [for (final t in order) tester.getTopLeft(find.text(t)).dy];
      expect(tops, [...tops]..sort());
      // Applied before switched off, and Turn off waits behind a tap.
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('pattern-a'))).dy,
        lessThan(tester.getTopLeft(find.byKey(const ValueKey('pattern-b'))).dy),
      );
      expect(find.text('Turned off'), findsOneWidget);
      expect(_turnOff, findsNothing);
    });

    shellTest('Yes confirms; the card then says Auto-categorising', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await _seedRides(tester, engine);
      await _pump(tester, engine);
      expect(find.text('Needs your OK'), findsOneWidget);

      await tester.tap(_yes);
      await tester.pumpAndSettle();

      expect(find.text('Sorting automatically'), findsOneWidget);
      expect(_yes, findsNothing);
      expect(_turnOff, findsNothing);

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(_turnOff, findsOneWidget);
      await tester.tap(_turnOff);
      await tester.pumpAndSettle();
      // Only a switched-off row is left, so nothing is sorting by itself.
      expect(find.text('Turned off'), findsNWidgets(2));
      expect(find.text('Sorting automatically'), findsNothing);
      expect(_turnOff, findsNothing);
    });

    shellTest('a pattern without a category asks for one on Yes', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await _seedCanteen(tester, engine);
      await _pump(tester, engine);
      expect(find.text('Needs your OK'), findsOneWidget);
      expect(find.textContaining('GOES TO'), findsNothing);
      expect(find.text('DETECTED · REGULAR PAYEE'), findsOneWidget);
      expect(find.text('Pick category'), findsOneWidget);
      // One amount shows once, under "Amount".
      expect(find.text('AMOUNT'), findsOneWidget);
      expect(find.text('₹250'), findsOneWidget);

      await tester.tap(_yes);
      await tester.pumpAndSettle();
      expect(find.text('Choose a category'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('cat-food')));
      await tester.pumpAndSettle();

      final c = (await tester.runAsync(
        () => engine.watchPatterns().first,
      ))!.singleWhere((c) => c.kind == PatternKind.regularPayee);
      expect(c.status, PatternStatus.confirmed);
      expect(c.category, 'food');
      expect(find.text('Sorting automatically'), findsOneWidget);
      expect(find.text('Food'), findsOneWidget);
    });

    shellTest('closing the category sheet answers nothing', (tester) async {
      final engine = await openEngine(tester);
      await _seedCanteen(tester, engine);
      await _pump(tester, engine);
      await tester.tap(_yes);
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.text('Choose a category'), findsNothing);
      expect(find.text('Needs your OK'), findsOneWidget);
      expect(find.text('Could not save that. Try again.'), findsNothing);
    });

    shellTest('Not this hides the card', (tester) async {
      final engine = await openEngine(tester);
      await _seedRides(tester, engine);
      await _pump(tester, engine);
      await tester.tap(_notThis);
      await tester.pumpAndSettle();
      expect(find.text('Weekday morning rides'), findsNothing);
      expect(_notThis, findsNothing);
    });

    shellTest('a failed answer shows the snack and the buttons work again', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await _pump(
        tester,
        engine,
        overrides: [
          // The engine has no such pattern, so it refuses.
          _patterns(Stream.value([_candidate(id: 'rides:missing')])),
        ],
      );
      await tester.tap(_yes);
      await tester.pumpAndSettle();
      expect(find.text('Could not save that. Try again.'), findsOneWidget);
      expect(_yes, findsOneWidget);

      await tester.tap(_notThis);
      await tester.pumpAndSettle();
      expect(find.text('Weekday morning rides'), findsOneWidget);
    });

    shellTest('a double tap sends one answer', (tester) async {
      final engine = await openEngine(tester);
      await _seedRides(tester, engine);
      await _pump(tester, engine);
      await tester.tap(_yes);
      await tester.tap(_yes, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text('Sorting automatically'), findsOneWidget);
      expect(find.text('Could not save that. Try again.'), findsNothing);
    });
  });

  group('groups', () {
    final ask = _candidate();
    final auto = _candidate(id: 'a', status: PatternStatus.confirmed);
    final off = _candidate(id: 'b', status: PatternStatus.off);

    shellTest('three groups, and a count on the questions', (tester) async {
      final engine = await openEngine(tester);
      await _pump(
        tester,
        engine,
        overrides: [
          _patterns(
            Stream.value([ask, _candidate(id: 'c'), auto, off, _foodHabit]),
          ),
        ],
      );
      expect(find.text('Needs your OK'), findsOneWidget);
      expect(find.text('Sorting automatically'), findsOneWidget);
      expect(find.text('Habits'), findsOneWidget);
      expect(
        find.text(
          'Habits Fincy noticed on this phone. Confirm once and '
          'they sort themselves.',
        ),
        findsOneWidget,
      );
      // A dot, as on the Insights tile; the count is only spoken.
      expect(find.byKey(const ValueKey('pattern-count')), findsOneWidget);
      expect(find.text('2'), findsNothing);
      expect(
        tester.getSize(find.byKey(const ValueKey('pattern-count'))),
        const Size.square(Sizes.badgeDot),
      );
      expect(find.bySemanticsLabel('2 to confirm'), findsOneWidget);
      expect(find.byType(PatternAskCard), findsNWidgets(2));
      expect(find.byType(HabitTile), findsOneWidget);
      // A pattern with a category says where it goes; Yes names it.
      expect(find.bySemanticsLabel('Yes, Transport'), findsWidgets);
      expect(find.bySemanticsLabel('Not this'), findsWidgets);
    });

    for (final (name, list, hidden) in [
      ('questions only', [ask], ['Sorting automatically', 'Habits']),
      ('automatic only', [auto], ['Needs your OK', 'Habits']),
      ('habits only', [_foodHabit], ['Needs your OK', 'Sorting automatically']),
    ]) {
      shellTest('$name hides the other groups', (tester) async {
        final engine = await openEngine(tester);
        await _pump(tester, engine, overrides: [_patterns(Stream.value(list))]);
        for (final label in hidden) {
          expect(find.text(label), findsNothing);
        }
      });
    }

    shellTest('the count only shows with questions', (tester) async {
      final engine = await openEngine(tester);
      await _pump(
        tester,
        engine,
        overrides: [
          _patterns(Stream.value([auto, _foodHabit])),
        ],
      );
      expect(find.byKey(const ValueKey('pattern-count')), findsNothing);
    });

    shellTest('a turned-off pattern has no action and a grey Off pill', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await _pump(
        tester,
        engine,
        overrides: [
          _patterns(Stream.value([off])),
        ],
      );
      // The group heading and the row's pill.
      expect(find.text('Turned off'), findsNWidgets(2));
      expect(find.byIcon(Icons.chevron_right_rounded), findsNothing);
      // Its switch is dimmed and cannot turn it back on; the card itself
      // opens its payments (#130, covered in payments_behind_cards_test).
      expect(tester.widget<Switch>(find.byType(Switch)).onChanged, isNull);
      expect(_turnOff, findsNothing);
    });

    shellTest('ask card shows tag, readouts, weekday dots and small buttons', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await _pump(
        tester,
        engine,
        overrides: [
          _patterns(Stream.value([ask])),
        ],
      );
      final card = tester.getRect(find.byType(PatternAskCard));
      expect(find.text('DETECTED · GOES TO TRANSPORT'), findsOneWidget);
      for (final label in ['COUNT', 'TYPICAL', 'WINDOW']) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.text('75'), findsOneWidget);
      expect(find.text('₹80-150'), findsOneWidget);
      expect(find.text('8-10am'), findsOneWidget);
      expect(find.text('Yes'), findsOneWidget);
      final yes = tester.getRect(_yes);
      final no = tester.getRect(_notThis);
      // Small buttons on the right, on one row, 48 dp touch targets.
      expect(yes.top, no.top);
      expect(card.right - yes.right, greaterThanOrEqualTo(Space.s16));
      expect(no.right, yes.left);
      expect(yes.height, Space.minTarget);
      final dot = tester.getRect(find.byKey(const ValueKey('pattern-day-1')));
      expect(dot.left - card.left, greaterThanOrEqualTo(Space.s16));
    });

    shellTest('weekday dots are lit for the pattern days only', (tester) async {
      final engine = await openEngine(tester);
      await _pump(
        tester,
        engine,
        overrides: [
          _patterns(Stream.value([ask])),
        ],
      );
      final accent = tester
          .element(find.byType(PatternAskCard))
          .fincyColors
          .accent;
      Color dotColor(int day) =>
          (tester
                      .widget<DecoratedBox>(
                        find.byKey(ValueKey('pattern-day-$day')),
                      )
                      .decoration
                  as BoxDecoration)
              .color!;
      for (var day = 1; day <= 5; day++) {
        expect(dotColor(day), accent);
      }
      expect(dotColor(6), isNot(accent));
      expect(dotColor(7), isNot(accent));
      expect(find.text('M'), findsOneWidget);
      expect(find.text('S'), findsNWidgets(2));
    });

    shellTest('a pattern with no rule lights no weekday', (tester) async {
      final engine = await openEngine(tester);
      await _pump(
        tester,
        engine,
        overrides: [
          _patterns(
            Stream.value([
              const PatternCandidate(
                id: 'recurring::::',
                kind: PatternKind.recurring,
                rule: null,
                category: 'bills',
                status: PatternStatus.suggested,
                evidence: 3,
                facts: {'count': 3, 'minPaise': 5000, 'maxPaise': 9000},
              ),
            ]),
          ),
        ],
      );
      final accent = tester
          .element(find.byType(PatternAskCard))
          .fincyColors
          .accent;
      for (var day = 1; day <= 7; day++) {
        final box = tester.widget<DecoratedBox>(
          find.byKey(ValueKey('pattern-day-$day')),
        );
        expect((box.decoration as BoxDecoration).color, isNot(accent));
      }
      // A recurring payment has count and amount, no window.
      expect(find.text('WINDOW'), findsNothing);
      expect(find.text('COUNT'), findsOneWidget);
    });

    shellTest('a kind with no payment facts shows no readouts', (tester) async {
      final engine = await openEngine(tester);
      await _pump(
        tester,
        engine,
        overrides: [
          _patterns(
            Stream.value([
              _candidate(kind: PatternKind.foodDelivery, rule: null),
            ]),
          ),
        ],
      );
      expect(find.text('COUNT'), findsNothing);
      expect(_yes, findsOneWidget);
    });

    shellTest('ask card wraps at large text without overflow', (tester) async {
      final engine = await openEngine(tester);
      await _pump(
        tester,
        engine,
        size: smallPhone,
        textScale: 2,
        overrides: [
          _patterns(Stream.value([ask, _canteenAsk])),
        ],
      );
      expect(tester.takeException(), isNull);
      // The buttons sit below the weekday dots, side by side.
      final dot = tester.getRect(
        find.byKey(const ValueKey('pattern-day-1')).first,
      );
      final yes = tester.getRect(_yes.first);
      final no = tester.getRect(_notThis.first);
      expect(yes.top, greaterThanOrEqualTo(dot.bottom));
      expect(no.top, greaterThanOrEqualTo(dot.bottom));
    });

    shellTest('auto row switch turns the pattern off', (tester) async {
      final engine = await openEngine(tester);
      await _seedRides(tester, engine);
      await _pump(tester, engine);
      await tester.tap(_yes);
      await tester.pumpAndSettle();
      expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      await tester.tap(_turnOff);
      await tester.pumpAndSettle();
      expect(find.text('Turned off'), findsNWidgets(2));
      expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
      expect(tester.widget<Switch>(find.byType(Switch)).onChanged, isNull);
    });

    shellTest('habit tiles are inset and sit two to a row', (tester) async {
      final engine = await openEngine(tester);
      await _pump(
        tester,
        engine,
        overrides: [
          _patterns(
            Stream.value([
              _foodHabit,
              _candidate(
                id: 'quick',
                kind: PatternKind.quickCommerce,
                category: null,
                status: PatternStatus.insight,
                facts: const {'perWeekX10': 20, 'medianPaise': 45000},
              ),
            ]),
          ),
        ],
      );
      final tiles = find.byType(HabitTile);
      expect(tiles, findsNWidgets(2));
      final a = tester.getRect(tiles.at(0));
      final b = tester.getRect(tiles.at(1));
      expect(a.top, b.top);
      expect(b.left, greaterThan(a.right));
      final text = tester.getTopLeft(
        find.descendant(of: tiles.at(0), matching: find.byType(Text)),
      );
      expect(text.dx - a.left, Space.s16);
      // The big number sits above the sentence.
      expect(text.dy - a.top, greaterThan(Space.s16));
      expect(
        find.descendant(of: tiles.at(0), matching: find.byType(DotDigits)),
        findsOneWidget,
      );
    });

    shellTest('habit tiles fall back to one column at large text', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await _pump(
        tester,
        engine,
        size: smallPhone,
        textScale: 2,
        overrides: [
          _patterns(
            Stream.value([
              _foodHabit,
              _candidate(
                id: 'quick',
                kind: PatternKind.quickCommerce,
                category: null,
                status: PatternStatus.insight,
                facts: const {'perWeekX10': 20, 'medianPaise': 45000},
              ),
            ]),
          ),
        ],
      );
      expect(tester.takeException(), isNull);
      final tiles = find.byType(HabitTile);
      expect(
        tester.getTopLeft(tiles.at(1)).dy,
        greaterThan(tester.getRect(tiles.at(0)).bottom - 1),
      );
      expect(
        tester.getTopLeft(tiles.at(1)).dx,
        tester.getTopLeft(tiles.at(0)).dx,
      );
    });

    shellTest('light theme renders every group', (tester) async {
      final engine = await openEngine(tester);
      await _pump(
        tester,
        engine,
        dark: false,
        overrides: [
          _patterns(Stream.value([ask, auto, off, _foodHabit])),
        ],
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Needs your OK'), findsOneWidget);
      expect(find.text('Sorting automatically'), findsOneWidget);
      expect(find.text('Habits'), findsOneWidget);
    });
  });

  group('cap and page', () {
    final eight = [
      for (var i = 0; i < 4; i++) _candidate(id: 'ask$i'),
      for (var i = 0; i < 3; i++)
        _candidate(id: 'auto$i', status: PatternStatus.confirmed),
      _foodHabit,
    ];
    int rows() =>
        find.byType(PatternAskCard).evaluate().length +
        find.byType(PatternAutoRow).evaluate().length +
        find.byType(HabitTile).evaluate().length;

    shellTest('Insights shows five rows, questions first, then View all', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await _pump(tester, engine, overrides: [_patterns(Stream.value(eight))]);
      expect(rows(), 6);
      expect(find.byType(PatternAskCard), findsNWidgets(4));
      expect(find.byType(PatternAutoRow), findsOneWidget);
      expect(find.byType(HabitTile), findsOneWidget);
      // The old bottom button is gone; the link sits in the header.
      expect(find.byKey(const ValueKey('patterns-view-all')), findsNothing);
      expect(find.text('View all ›'), findsOneWidget);
    });

    List<PatternCandidate> mix(int asks, int auto, int habits) => [
      for (var i = 0; i < asks; i++) _candidate(id: 'ask$i'),
      for (var i = 0; i < auto; i++)
        _candidate(id: 'auto$i', status: PatternStatus.confirmed),
      for (var i = 0; i < habits; i++)
        _candidate(
          id: 'habit$i',
          kind: PatternKind.foodDelivery,
          rule: null,
          category: null,
          status: PatternStatus.insight,
          facts: _foodHabit.facts,
        ),
    ];

    shellTest('habits get their own cap of four on Insights', (tester) async {
      final engine = await openEngine(tester);
      await _pump(
        tester,
        engine,
        overrides: [_patterns(Stream.value(mix(3, 2, 6)))],
      );
      expect(find.byType(PatternAskCard), findsNWidgets(3));
      expect(find.byType(PatternAutoRow), findsNWidgets(2));
      expect(find.byType(HabitTile), findsNWidgets(PatternsSection.habitLimit));
    });

    shellTest('many questions fill the shared cap but not the habits', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await _pump(
        tester,
        engine,
        overrides: [_patterns(Stream.value(mix(6, 0, 6)))],
      );
      expect(find.byType(PatternAskCard), findsNWidgets(5));
      expect(find.byType(PatternAutoRow), findsNothing);
      expect(find.byType(HabitTile), findsNWidgets(4));
    });

    shellTest('the full list shows every row', (tester) async {
      final engine = await openEngine(tester);
      await _pump(
        tester,
        engine,
        section: const PatternsSection.all(),
        overrides: [_patterns(Stream.value(mix(6, 2, 6)))],
      );
      expect(rows(), 14);
    });

    shellTest('View all shows in the header on Insights even for few rows', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await _pump(
        tester,
        engine,
        overrides: [_patterns(Stream.value(eight.take(2).toList()))],
      );
      expect(rows(), 2);
      expect(find.text('View all ›'), findsOneWidget);
      final accent = tester
          .element(find.byType(PatternsSection))
          .fincyColors
          .accent;
      expect(tester.widget<Text>(find.text('View all ›')).style!.color, accent);
      // Same line as the title, at the right.
      final title = tester.getRect(find.text('Your patterns'));
      final link = tester.getRect(find.text('View all ›'));
      expect(link.center.dy, closeTo(title.center.dy, 4));
      expect(link.left, greaterThan(title.right));
    });

    shellTest('View all opens the full list on its own page', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        reducedMotion: true,
        initialLocation: '/insights',
        overrides: [_patterns(Stream.value(eight))],
      );
      final viewAll = find.text('View all ›');
      await tester.scrollUntilVisible(
        viewAll,
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(viewAll);
      await tester.pumpAndSettle();
      expect(find.byType(PatternsPage), findsOneWidget);
      expect(rows(), 8);
      expect(find.text('View all ›'), findsNothing);
      expect(find.text('Habits'), findsOneWidget);
    });

    shellTest('the page opens directly at /insights/patterns', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        reducedMotion: true,
        initialLocation: Routes.insightsPatterns,
        overrides: [_patterns(Stream.value(eight))],
      );
      expect(find.byType(PatternsPage), findsOneWidget);
      expect(find.text('Your patterns'), findsOneWidget);
      expect(find.text('View all ›'), findsNothing);
      expect(find.text('Needs your OK'), findsOneWidget);
      expect(find.text('Sorting automatically'), findsOneWidget);
    });
  });

  group('layout', () {
    for (final dark in [true, false]) {
      shellTest(
        '320 x 568 at text scale 2, ${dark ? 'dark' : 'light'}: no overflow',
        (tester) async {
          final engine = await openEngine(tester);
          await _pump(
            tester,
            engine,
            size: smallPhone,
            textScale: 2,
            dark: dark,
            overrides: [
              _patterns(Stream.value([_candidate(), _foodHabit])),
            ],
          );
          expect(tester.takeException(), isNull);
          expect(_yes, findsOneWidget);
          expect(_notThis, findsOneWidget);
        },
      );
    }
  });

  group('inbox', () {
    ProviderContainer container(
      StreamController<List<PatternCandidate>> patterns,
    ) {
      final c = ProviderContainer(
        overrides: [
          _patterns(patterns.stream),
          nowProvider.overrideWithValue(DateTime.utc(2026, 12, 9, 6)),
        ],
      );
      addTearDown(c.dispose);
      c.listen(inboxProvider, (_, _) {});
      return c;
    }

    Future<void> emit(
      StreamController<List<PatternCandidate>> s,
      List<PatternCandidate> list,
    ) async {
      s.add(list);
      await Future<void>.delayed(Duration.zero);
    }

    test('a new suggestion appears once', () async {
      final s = StreamController<List<PatternCandidate>>();
      addTearDown(s.close);
      final c = container(s);
      await emit(s, [_candidate(), _foodHabit]);
      expect(c.read(inboxProvider), hasLength(1));
      final item = c.read(inboxProvider).single;
      expect(item.kind, InboxKind.pattern);
      expect(item.pattern!.id, 'rides:12345:8:1-3:');

      // The same candidate again, and one that is not a question.
      await emit(s, [
        _candidate(),
        _candidate(id: 'x', status: PatternStatus.off),
      ]);
      expect(c.read(inboxProvider), hasLength(1));

      // Gone and back: still the one notice.
      await emit(s, const []);
      await emit(s, [_candidate()]);
      expect(c.read(inboxProvider), hasLength(1));

      // A different one adds a second.
      await emit(s, [_candidate(), _candidate(id: 'rides:other')]);
      expect(c.read(inboxProvider), hasLength(2));
      expect(c.read(inboxUnreadProvider), 2);
    });

    test('a user who turned pattern notices off gets none', () async {
      final s = StreamController<List<PatternCandidate>>();
      addTearDown(s.close);
      final c = container(s);
      c.read(noticePrefsProvider.notifier).state = {
        for (final k in InboxKind.values)
          if (k != InboxKind.pattern) k,
      };
      await emit(s, [_candidate()]);
      expect(c.read(inboxProvider), isEmpty);
    });

    shellTest('the inbox words it in the current language', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        reducedMotion: true,
        initialLocation: '/inbox',
        overrides: [
          _patterns(Stream.value([_candidate()])),
        ],
      );
      expect(find.text('New pattern: Weekday morning rides'), findsOneWidget);
      expect(find.text('Open Insights to say yes or no.'), findsOneWidget);
      expect(find.byIcon(Icons.auto_awesome_outlined), findsOneWidget);
      await tester.tap(find.text('New pattern: Weekday morning rides'));
      await tester.pumpAndSettle();
      expect(find.byType(PatternsPage), findsOneWidget);
    });
  });
}
