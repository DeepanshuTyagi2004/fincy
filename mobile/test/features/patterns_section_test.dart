import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/inbox/inbox_store.dart';
import 'package:fincy/features/inbox/notice_prefs.dart';
import 'package:fincy/features/insights/patterns_section.dart';
import 'package:fincy/features/transaction/pattern_label.dart';
import 'package:fincy/l10n/gen/app_localizations.dart';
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

Override _patterns(Stream<List<PatternCandidate>> s) =>
    patternsProvider.overrideWith((ref) => s);

Future<void> _pump(
  WidgetTester tester,
  FincyEngine engine, {
  List<Override> overrides = const [],
  Size size = const Size(390, 844),
  double textScale = 1,
  bool dark = true,
  bool settle = true,
}) => pumpFincy(
  tester,
  ProviderScope(
    overrides: [engineProvider.overrideWithValue(engine), ...overrides],
    child: const Scaffold(
      body: SingleChildScrollView(
        padding: EdgeInsets.all(20),
        child: PatternsSection(),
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

    test('rides name their days and part of the day', () {
      expect(
        patternTitle(
          l10n,
          _candidate(rule: _rule(weekdays: {6, 7}, startHour: 18, endHour: 21)),
        ),
        'Weekend evening rides',
      );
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
      expect(patternFacts(l10n, c), '0 payments · usually ₹0-0 · 12-12am');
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
      expect(
        find.text('75 payments · usually ₹80-150 · 8-10am'),
        findsOneWidget,
      );
      expect(find.text('Needs your OK'), findsOneWidget);
      expect(find.text('Goes to Transport'), findsOneWidget);
      expect(find.text('Yes'), findsOneWidget);
      expect(find.text('Not this'), findsOneWidget);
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
      expect(find.text('Yes'), findsNothing);
      expect(find.text('Not this'), findsNothing);
      expect(find.text('Turn off'), findsNothing);
      expect(find.text('Goes to Transport'), findsNothing);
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
        'Auto-categorising',
        'Turned off',
        'Food delivery: 4 orders a week, mostly 7-10pm',
      ];
      final tops = [for (final t in order) tester.getTopLeft(find.text(t)).dy];
      expect(tops, [...tops]..sort());
      expect(find.text('Turn off'), findsOneWidget);
    });

    shellTest('Yes confirms; the card then says Auto-categorising', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await _seedRides(tester, engine);
      await _pump(tester, engine);
      expect(find.text('Needs your OK'), findsOneWidget);

      await tester.tap(find.text('Yes'));
      await tester.pumpAndSettle();

      expect(find.text('Auto-categorising'), findsOneWidget);
      expect(find.text('Turn off'), findsOneWidget);
      expect(find.text('Yes'), findsNothing);

      await tester.tap(find.text('Turn off'));
      await tester.pumpAndSettle();
      expect(find.text('Turned off'), findsOneWidget);
      expect(find.text('Turn off'), findsNothing);
    });

    shellTest('a pattern without a category asks for one on Yes', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await _seedCanteen(tester, engine);
      await _pump(tester, engine);
      expect(find.text('Needs your OK'), findsOneWidget);
      expect(find.textContaining('Goes to'), findsNothing);

      await tester.tap(find.text('Yes'));
      await tester.pumpAndSettle();
      expect(find.text('Choose a category'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('cat-food')));
      await tester.pumpAndSettle();

      final c = (await tester.runAsync(
        () => engine.watchPatterns().first,
      ))!.singleWhere((c) => c.kind == PatternKind.regularPayee);
      expect(c.status, PatternStatus.confirmed);
      expect(c.category, 'food');
      expect(find.text('Auto-categorising'), findsOneWidget);
      expect(find.text('Goes to Food'), findsOneWidget);
    });

    shellTest('closing the category sheet answers nothing', (tester) async {
      final engine = await openEngine(tester);
      await _seedCanteen(tester, engine);
      await _pump(tester, engine);
      await tester.tap(find.text('Yes'));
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
      await tester.tap(find.text('Not this'));
      await tester.pumpAndSettle();
      expect(find.text('Weekday morning rides'), findsNothing);
      expect(find.text('Not this'), findsNothing);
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
      await tester.tap(find.text('Yes'));
      await tester.pumpAndSettle();
      expect(find.text('Could not save that. Try again.'), findsOneWidget);
      expect(find.text('Yes'), findsOneWidget);

      await tester.tap(find.text('Not this'));
      await tester.pumpAndSettle();
      expect(find.text('Weekday morning rides'), findsOneWidget);
    });

    shellTest('a double tap sends one answer', (tester) async {
      final engine = await openEngine(tester);
      await _seedRides(tester, engine);
      await _pump(tester, engine);
      await tester.tap(find.text('Yes'));
      await tester.tap(find.text('Yes'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text('Auto-categorising'), findsOneWidget);
      expect(find.text('Could not save that. Try again.'), findsNothing);
    });
  });

  group('layout', () {
    for (final dark in [true, false]) {
      shellTest(
        '320 x 568 at text scale 2, ${dark ? 'dark' : 'light'}: buttons stack',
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
          final yes = tester.getTopLeft(find.text('Yes'));
          final no = tester.getTopLeft(find.text('Not this'));
          expect(no.dy, greaterThan(yes.dy));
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
    });
  });
}
