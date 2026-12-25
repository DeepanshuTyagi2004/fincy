import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:fincy/app/providers.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/features/insights/insights_providers.dart';
import 'package:fincy/features/insights/pattern_rows.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/store/database.dart'
    show TransactionsCompanion;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/shell_harness.dart';

final _settled = settledProvider.overrideWith((ref) => Stream.value(true));

/// The route the app is showing now.
Uri _where(WidgetTester tester) => Uri.parse(
  GoRouterState.of(tester.element(find.byType(Scaffold).last)).uri.toString(),
);

Set<int> _idsOf(Uri uri) => {
  for (final id in uri.queryParameters['ids']!.split(',')) int.parse(id),
};

/// Twelve weekday payments to twelve different people at about 08:30 IST,
/// 5 to 8 weeks back: a rides candidate. Returns the payments' ids.
Future<List<int>> _seedRides(WidgetTester tester, FincyEngine engine) async {
  final today = DateTime.now().toUtc();
  final monday = DateTime.utc(
    today.year,
    today.month,
    today.day,
  ).subtract(Duration(days: today.weekday - 1 + 35));
  final ids = <int>[];
  await tester.runAsync(() async {
    for (var i = 0; i < 12; i++) {
      ids.add(
        await engine.database
            .into(engine.database.transactions)
            .insert(
              TransactionsCompanion.insert(
                amountPaise: 8000 + i * 1000,
                direction: 'debit',
                ledgerClass: 'spend',
                occurredAt: monday
                    .subtract(Duration(days: 7 * (i % 4)))
                    .add(Duration(days: i % 5, hours: 3, minutes: i)),
                bank: 'HDFC',
                method: 'upi',
                counterparty: Value('Person $i'),
              ),
            ),
      );
    }
    await engine.reclassify();
  });
  return ids;
}

Future<void> _open(
  WidgetTester tester,
  FincyEngine engine, {
  List<Override> overrides = const [],
  DateTime? now,
}) => pumpApp(
  tester,
  engine,
  initialLocation: Routes.insightsPatterns,
  reducedMotion: true,
  now: now ?? DateTime.now().toUtc(),
  size: const Size(390, 3600),
  overrides: [_settled, ...overrides],
);

void main() {
  group('a pattern card opens its payments (#130)', () {
    shellTest('an ask card opens exactly the detector\'s payments', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      final seeded = await _seedRides(tester, engine);
      await _open(tester, engine);
      final c = (await tester.runAsync(
        () => engine.watchPatterns().first,
      ))!.singleWhere((c) => c.kind == PatternKind.rides);
      expect(c.txnIds.toSet(), seeded.toSet());

      // The row opens the pattern's sheet, which lists them.
      await tester.tap(find.text('Weekday morning rides'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('pattern-see-all')));
      await tester.pumpAndSettle();

      final uri = _where(tester);
      expect(uri.path, Routes.transactions);
      expect(_idsOf(uri), seeded.toSet());
      expect(uri.queryParameters['title'], 'Weekday morning rides');
      // The list shows the card's count, under the card's name.
      expect(find.text('Weekday morning rides'), findsOneWidget);
      expect(find.byKey(const ValueKey('txn-row-${0}')), findsNothing);
      for (final id in seeded) {
        expect(find.byKey(ValueKey('txn-row-$id')), findsOneWidget);
      }
    });

    shellTest('Yes and Not this still answer and do not navigate', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await _seedRides(tester, engine);
      await _open(tester, engine);
      await tester.tap(find.byKey(const ValueKey('pattern-yes')));
      await tester.pumpAndSettle();
      expect(_where(tester).path, Routes.insightsPatterns);
      expect(find.text('Sorting automatically'), findsOneWidget);
    });

    shellTest('a confirmed card opens the list; its switch asks first', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      final seeded = await _seedRides(tester, engine);
      await _open(tester, engine);
      await tester.tap(find.byKey(const ValueKey('pattern-yes')));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('pattern-turn-off')), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(PatternAutoRow));
      await tester.pumpAndSettle();
      expect(_where(tester).path, Routes.transactions);
      expect(_idsOf(_where(tester)), seeded.toSet());
    });

    shellTest('a confirmed card counts what its list shows after payments are '
        'deleted, and opens nothing once none are left', (tester) async {
      final engine = await openEngine(tester);
      final seeded = (await _seedRides(tester, engine)).toList();
      await _open(tester, engine);
      await tester.tap(find.byKey(const ValueKey('pattern-yes')));
      await tester.pumpAndSettle();
      Future<void> delete(Iterable<int> ids) async {
        // Pumped, not `runAsync`: the app's own queries hold the database.
        for (final id in ids) {
          var deleted = false;
          unawaited(engine.deleteManualEntry(id).then((_) => deleted = true));
          for (var i = 0; i < 20 && !deleted; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(deleted, isTrue);
        }
        await tester.pumpAndSettle();
      }

      await delete(seeded.skip(3));
      expect(find.textContaining('3 payments ·'), findsOneWidget);
      await tester.tap(find.byType(PatternAutoRow));
      await tester.pumpAndSettle();
      expect(_idsOf(_where(tester)), seeded.take(3).toSet());
      for (final id in seeded.take(3)) {
        expect(find.byKey(ValueKey('txn-row-$id')), findsOneWidget);
      }
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      await delete(seeded.take(3));
      expect(find.textContaining('No payments right now'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('^Show payments for')), findsNothing);
      await tester.tap(find.byType(PatternAutoRow));
      await tester.pumpAndSettle();
      expect(_where(tester).path, Routes.insightsPatterns);
      // The answer still holds, so it can still be turned off.
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('pattern-turn-off')), findsOneWidget);
    });

    shellTest('the row is one button for a screen reader', (tester) async {
      final engine = await openEngine(tester);
      await _seedRides(tester, engine);
      await _open(tester, engine);
      final handle = tester.ensureSemantics();
      final row = find.bySemanticsLabel(RegExp('^Weekday morning rides'));
      expect(row, findsOneWidget);
      // The answer buttons stay their own targets.
      expect(find.bySemanticsLabel('Not this'), findsOneWidget);
      // A screen reader's activate opens the sheet, and from it the list.
      tester.semantics.tap(
        find.semantics.byPredicate(
          (n) => n.label.startsWith('Weekday morning rides'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('pattern-see-all')));
      await tester.pumpAndSettle();
      expect(_where(tester).path, Routes.transactions);
      handle.dispose();
    });
  });

  group('a habit card opens its payments (#130)', () {
    final now = DateTime.utc(2026, 12, 9, 6);

    PatternCandidate food(List<int> ids) => PatternCandidate(
      id: 'foodDelivery::::',
      kind: PatternKind.foodDelivery,
      rule: null,
      category: null,
      status: PatternStatus.insight,
      evidence: ids.length,
      facts: {'count': ids.length, 'perWeekX10': 40, 'peakHour': 19},
      txnIds: ids,
    );

    shellTest('a pattern habit opens its ids under its name', (tester) async {
      final engine = await openEngine(tester);
      await _open(
        tester,
        engine,
        now: now,
        overrides: [
          patternsProvider.overrideWith(
            (ref) => Stream.value([
              food([7, 8, 9]),
            ]),
          ),
          habitsProvider.overrideWith((ref) async => null),
        ],
      );
      await tester.tap(find.byType(HabitRow));
      await tester.pumpAndSettle();
      final uri = _where(tester);
      expect(uri.path, Routes.transactions);
      expect(_idsOf(uri), {7, 8, 9});
      expect(uri.queryParameters['title'], 'Food delivery');
    });

    shellTest('each fact opens the spend its figure was worked out from', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await _open(
        tester,
        engine,
        now: now,
        overrides: [
          patternsProvider.overrideWith((ref) => Stream.value(const [])),
          habitsProvider.overrideWith(
            (ref) async => const HabitsData(
              heat: [],
              peak: null,
              afterSalary: null,
              medianPayment: Paise(125000),
              peoplePercent: 32,
              biggestDay: (weekday: 5, percent: 31),
            ),
          ),
        ],
      );
      Future<Map<String, String>> tapCard(String key) async {
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
        final q = _where(tester).queryParameters;
        expect(_where(tester).path, Routes.transactions);
        await tester.pageBack();
        await tester.pumpAndSettle();
        return q;
      }

      // The habits window: this IST month and the two before, to today.
      final day = await tapCard('habit-biggest-day');
      expect(day['from'], '2026-10-01');
      expect(day['to'], '2026-12-09');
      expect(day['weekday'], '5');
      expect(day['dir'], 'spent');

      final median = await tapCard('habit-median');
      expect(median['from'], '2026-10-01');
      expect(median['to'], '2026-12-09');
      expect(median.containsKey('weekday'), isFalse);
      expect(median.containsKey('pk'), isFalse);

      final people = await tapCard('habit-people');
      expect(people['pk'], 'person');
      expect(people['from'], '2026-10-01');
    });

    shellTest('a fact card is one button for a screen reader', (tester) async {
      final engine = await openEngine(tester);
      await _open(
        tester,
        engine,
        now: now,
        overrides: [
          patternsProvider.overrideWith((ref) => Stream.value(const [])),
          habitsProvider.overrideWith(
            (ref) async => const HabitsData(
              heat: [],
              peak: null,
              afterSalary: null,
              medianPayment: Paise(125000),
              peoplePercent: null,
              biggestDay: null,
            ),
          ),
        ],
      );
      final handle = tester.ensureSemantics();
      expect(
        find.bySemanticsLabel(RegExp('Typical payment\\s+₹1,250')),
        findsOneWidget,
      );
      handle.dispose();
    });
  });
}
