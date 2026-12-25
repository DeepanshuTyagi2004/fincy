import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/features/insights/insights_providers.dart';
import 'package:fincy/features/premium/trends_data.dart';
import 'package:fincy/widgets/month_wave.dart';
import 'package:fincy/widgets/section_header.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/entries.dart';
import '../support/profile_harness.dart' show containerOf, settleReal;
import '../support/shell_harness.dart';

final _premium = entitlementProvider.overrideWithValue(
  const Entitlement(premium: true),
);

class _Plan extends Notifier<Entitlement> {
  @override
  Entitlement build() => const Entitlement(premium: true);

  void lapse() => state = Entitlement.free;
}

final _planProvider = NotifierProvider<_Plan, Entitlement>(_Plan.new);

Future<FincyEngine> _open(
  WidgetTester tester,
  String location, {
  List<LedgerEntry>? ledger,
  List<IncomingSms> messages = const [],
  List<Override> overrides = const [],
  Size size = const Size(390, 2400),
  double textScale = 1,
}) async {
  final engine = await openEngine(tester, messages: messages);
  await pumpApp(
    tester,
    engine,
    initialLocation: location,
    reducedMotion: true,
    size: size,
    textScale: textScale,
    overrides: [if (ledger != null) ledgerOf(ledger), ...overrides],
  );
  await settleReal(tester);
  return engine;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await settleReal(tester);
}

/// The address of the page on top.
String _where(WidgetTester tester) =>
    GoRouterState.of(tester.element(find.byType(Scaffold).last)).uri.toString();

LedgerEntry _food(int id, int paise, DateTime at) => entry(
  id: id,
  paise: paise,
  at: at,
  category: 'food',
  counterparty: 'Chai Point',
);

final _dec = DateTime.utc(2026, 12, 3, 6);
final _nov = DateTime.utc(2026, 11, 3, 6);

SavingsTip _tip(TipKind kind, String subject, int rupees) => SavingsTip(
  kind: kind,
  subject: subject,
  monthlySaving: Paise(rupees * 100),
  evidenceTxnIds: const [1],
  facts: const {
    'count': 16,
    'totalPaise': 640000,
    'weekendPaise': 900000,
    'weekdayPaise': 1200000,
    'amountPaise': 49900,
    'months': 4,
  },
);

Override _report(List<SavingsTip> tips) => savingsReportProvider.overrideWith(
  (ref) async => SavingsReport(
    dismissedThisMonth: 0,
    tips: tips,
    totalMonthly: Paise(tips.fold(0, (s, t) => s + t.monthlySaving.value)),
    settled: true,
    savingsRate: 18,
    couldReach: 26,
  ),
);

void main() {
  group('A category\'s page', () {
    final food = Routes.insightsCategoryOf('food');

    shellTest('a failed read can be tried again', (tester) async {
      var reads = 0;
      await _open(
        tester,
        food,
        overrides: [
          ledgerProvider.overrideWith(
            (ref) => ++reads == 1
                ? Stream.error(StateError('broken'))
                : Stream.value([_food(1, 5000, _dec)]),
          ),
        ],
      );
      await _tap(tester, find.text('Try again'));
      expect(reads, 2);
      expect(find.text('Try again'), findsNothing);
    });

    shellTest('says it is still reading on the first read', (tester) async {
      await _open(
        tester,
        food,
        ledger: const [],
        overrides: [firstReadProvider.overrideWithValue(true)],
      );
      expect(find.text('Reading your messages'), findsOneWidget);
    });

    shellTest('a category with nothing this month says so', (tester) async {
      await _open(
        tester,
        Routes.insightsCategoryOf('travel'),
        ledger: const [],
      );
      expect(find.text('Nothing here this month'), findsOneWidget);
    });

    shellTest('compares with last month, and opens one place\'s payments', (
      tester,
    ) async {
      await _open(
        tester,
        food,
        ledger: [_food(1, 15000, _dec), _food(2, 10000, _nov)],
      );
      expect(find.text('+50% vs same days of Nov'), findsOneWidget);
      await _tap(tester, find.text('Chai Point').first);
      expect(_where(tester), contains('payee=chai+point'));
    });

    shellTest('says how far over its budget it is', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await tester.runAsync(
        () => engine.setBudget(category: 'food', monthlyPaise: 100),
      );
      await pumpApp(
        tester,
        engine,
        initialLocation: food,
        reducedMotion: true,
        size: const Size(390, 2400),
      );
      await settleReal(tester);
      final row = find.byKey(const ValueKey('slice-budget'));
      expect(
        find.descendant(of: row, matching: find.textContaining('over')),
        findsOneWidget,
      );
    });
  });

  group('Insights', () {
    final spends = [_food(1, 15000, _dec), _food(2, 15000, _nov)];

    shellTest('the header opens this month\'s calendar', (tester) async {
      await _open(tester, Routes.insights, ledger: spends);
      await _tap(tester, find.byTooltip('Open the calendar'));
      expect(_where(tester), Routes.calendarOf(2026, 12));
    });

    shellTest('Compare and All payments lead on', (tester) async {
      await _open(tester, Routes.insights, ledger: spends);
      // The section's own action, not the tile of the same name.
      await _tap(
        tester,
        find.descendant(
          of: find.byType(SectionHeader),
          matching: find.text('Compare'),
        ),
      );
      expect(_where(tester), Routes.insightsCompare);
      await _tap(tester, find.byType(BackButton));
      await _tap(tester, find.byKey(const ValueKey('insights-all-payments')));
      expect(_where(tester), startsWith(Routes.transactions));
    });

    shellTest('a category the same as last month says so', (tester) async {
      await _open(tester, Routes.insights, ledger: spends);
      expect(find.text('same as Nov'), findsOneWidget);
    });

    shellTest('a category that grew says by how much', (tester) async {
      await _open(
        tester,
        Routes.insights,
        ledger: [_food(1, 15000, _dec), _food(2, 10000, _nov)],
      );
      expect(find.text('+50% on Nov'), findsOneWidget);
    });

    shellTest('money received leads on to what went out', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(
        tester,
        engine,
        initialLocation: Routes.insights,
        reducedMotion: true,
        size: const Size(390, 2400),
        overrides: [
          _report([_tip(TipKind.foodDelivery, 'delivery', 1600)]),
        ],
      );
      await settleReal(tester);
      await _tap(tester, find.text('Received'));
      await _tap(tester, find.byKey(const ValueKey('insights-spent-row')));
      expect(_where(tester), Routes.calendarOf(2026, 12));
      await _tap(tester, find.byType(BackButton));
      await _tap(tester, find.byKey(const ValueKey('insights-save-row')));
      expect(_where(tester), Routes.saveMore);
      await _tap(tester, find.byType(BackButton));
      await _tap(tester, find.text('By category'));
      expect(find.byKey(const ValueKey('insights-spent-row')), findsNothing);
      expect(
        find.byKey(const ValueKey('insights-all-payments')),
        findsOneWidget,
      );
    });

    shellTest('the savings tile draws a tip that has no category', (
      tester,
    ) async {
      await _open(
        tester,
        Routes.insights,
        ledger: spends,
        overrides: [
          _report([
            _tip(TipKind.foodDelivery, 'delivery', 1600),
            _tip(TipKind.weekendSpend, 'weekend', 700),
          ]),
        ],
      );
      await _tap(tester, find.byKey(const ValueKey('entry-save')));
      expect(_where(tester), Routes.saveMore);
    });

    shellTest('the habits tile opens Your habits', (tester) async {
      await _open(tester, Routes.insights, ledger: spends);
      await _tap(tester, find.byKey(const ValueKey('entry-habits')));
      expect(_where(tester), Routes.insightsHabits);
    });

    shellTest('Premium: the trends tile gives a usual month and opens them', (
      tester,
    ) async {
      await _open(
        tester,
        Routes.insights,
        ledger: [...spends, _food(99, 100, DateTime.utc(2026, 1, 1))],
        overrides: [
          _premium,
          trendsProvider.overrideWith(
            (ref) async => [
              for (final (month, spend) in [
                (10, 200000),
                (11, 400000),
                (12, 1),
              ])
                (
                  year: 2026,
                  month: month,
                  spend: Paise(spend),
                  income: const Paise(0),
                ),
            ],
          ),
        ],
      );
      final tile = find.byKey(const ValueKey('entry-trends'));
      expect(
        find.descendant(of: tile, matching: find.text('₹3,000')),
        findsOneWidget,
      );
      await _tap(tester, tile);
      expect(_where(tester), Routes.trends);
    });
  });

  shellTest('Trends: a month equal to the usual one says so', (tester) async {
    await _open(
      tester,
      Routes.trends,
      ledger: [_food(99, 100, DateTime.utc(2025, 1, 1))],
      overrides: [
        _premium,
        trendsProvider.overrideWith(
          (ref) async => [
            for (var month = 1; month <= 12; month++)
              (
                year: 2026,
                month: month,
                spend: const Paise(500000),
                income: const Paise(0),
              ),
          ],
        ),
      ],
    );
    expect(find.text('The same as a usual month.'), findsOneWidget);
  });

  shellTest('a day picked on the wave does not outlive its month', (
    tester,
  ) async {
    var clock = DateTime.utc(2026, 12, 31, 6);
    final engine = await openEngine(tester);
    await pumpApp(
      tester,
      engine,
      initialLocation: Routes.insights,
      reducedMotion: true,
      clock: () => clock,
      overrides: [
        ledgerOf([
          _food(1, 15000, DateTime.utc(2026, 12, 20, 6)),
          _food(2, 15000, DateTime.utc(2027, 1, 1, 6)),
        ]),
      ],
    );
    await settleReal(tester);
    final wave = find.byType(MonthWave);
    await tester.tapAt(tester.getRect(wave).centerRight - const Offset(2, 0));
    await tester.pumpAndSettle();
    expect(tester.widget<MonthWave>(wave).picked, isNotNull);
    clock = DateTime.utc(2027, 1, 1, 9);
    containerOf(tester).invalidate(nowProvider);
    await tester.pumpAndSettle();
    expect(tester.widget<MonthWave>(wave).picked, isNull);
  });

  shellTest('Save more: a smaller tip shows its payments or is dismissed', (
    tester,
  ) async {
    final engine = await _open(
      tester,
      Routes.saveMore,
      ledger: const [],
      overrides: [
        _premium,
        _report([
          _tip(TipKind.foodDelivery, 'delivery', 1600),
          _tip(TipKind.subscription, 'netflix', 499),
        ]),
      ],
    );
    await _tap(tester, find.text('See the payments').last);
    expect(_where(tester), contains('ids=1'));
    await _tap(tester, find.byType(BackButton));
    await _tap(tester, find.text('Not for me').last);
    final dismissed = (await tester.runAsync(
      () => engine.database.select(engine.database.tipDismissals).get(),
    ))!;
    expect(dismissed, hasLength(1));
  });

  shellTest('Compare: a lapsed Premium falls back to the free period', (
    tester,
  ) async {
    await _open(
      tester,
      Routes.insightsCompare,
      messages: sampleMessages,
      overrides: [
        entitlementProvider.overrideWith((ref) => ref.watch(_planProvider)),
      ],
      size: const Size(390, 844),
    );
    await _tap(tester, find.byKey(const ValueKey('compare-period')));
    await _tap(tester, find.byKey(const ValueKey('compare-period-average3')));
    final picked = tester
        .widget<Text>(
          find
              .descendant(
                of: find.byKey(const ValueKey('compare-period')),
                matching: find.byType(Text),
              )
              .first,
        )
        .data;
    containerOf(tester).read(_planProvider.notifier).lapse();
    await settleReal(tester);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('compare-period')),
        matching: find.text(picked!),
      ),
      findsNothing,
    );
  });

  shellTest(
    'Habits: lakhs are cut short with no decimal point, and large text scrolls the table',
    (tester) async {
      await _open(
        tester,
        Routes.insightsHabits,
        ledger: [_food(1, 25000000, DateTime.utc(2026, 12, 4, 13))],
        size: const Size(320, 2400),
        textScale: 2,
        overrides: [
          habitsProvider.overrideWith(
            (ref) async => HabitsData(
              heat: [
                for (var r = 0; r < 7; r++)
                  [
                    for (var c = 0; c < 12; c++)
                      Paise(r == 4 && c == 6 ? 25000000 : 0),
                  ],
              ],
              peak: (weekday: 5, band: 6, category: 'food'),
              afterSalary: null,
              medianPayment: const Paise(25000000),
              peoplePercent: 0,
              biggestDay: (weekday: 5, percent: 100),
            ),
          ),
        ],
      );
      final table = find.byKey(const ValueKey('habits-table-scroll'));
      expect(table, findsOneWidget);
      expect(find.text('250k'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );
}
