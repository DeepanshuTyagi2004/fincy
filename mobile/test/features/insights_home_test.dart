import 'package:fincy/app/providers.dart';
import 'package:fincy/features/premium/trends_page.dart';
import 'package:fincy/features/insights/entry_tiles.dart';
import 'package:fincy/widgets/amount_text.dart';
import 'package:fincy/features/insights/compare_page.dart';
import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy/app/format.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/features/insights/compare_periods.dart';
import 'package:fincy/features/sorting/sorting_providers.dart';
import 'package:fincy/features/insights/habits_page.dart'
    show heatLevel, heatLevelColors;
import 'package:fincy/features/insights/insights_providers.dart';
import 'package:fincy/app/theme/fincy_colors.dart';
import 'package:fincy/features/transaction/transaction_page.dart';
import 'package:fincy/features/transaction/txn_tile.dart';
import 'package:fincy/features/transactions/transactions_page.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show AsyncData;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../support/entries.dart' show entry, ledgerOf;
import '../support/profile_harness.dart' show containerOf;
import '../support/shell_harness.dart';

PeriodSummary _sum(int spend, List<int> days) => PeriodSummary(
  spend: Paise(spend),
  income: const Paise(0),
  count: 1,
  byCategory: const {},
  byDay: [for (final d in days) Paise(d)],
  settled: true,
);

CompareResult _compare(int a, int b, {List<int>? days}) {
  final range = (
    fromUtc: DateTime.utc(2026, 12, 1),
    toUtc: DateTime.utc(2026, 12, 2),
  );
  return CompareResult(
    comparison: Comparison(
      a: _sum(a, days ?? [a]),
      b: _sum(b, [b]),
      categoryDeltas: const {},
    ),
    a: range,
    b: [range],
  );
}

TopSpend _top(
  String payee,
  int total,
  int count,
  int id, {
  String? merchant,
  String category = 'food',
  String? merchantId,
  int? merchantColor,
}) => TopSpend(
  payee: payee,
  merchantName: merchant,
  category: category,
  total: Paise(total),
  count: count,
  latestTxnId: id,
  merchantId: merchantId,
  merchantColor: merchantColor,
);

SavingsReport _report({int tips = 0, int monthly = 0, int? rate, int? reach}) =>
    SavingsReport(
      tips: [
        for (var i = 0; i < tips; i++)
          SavingsTip(
            kind: TipKind.values.first,
            subject: 's$i',
            monthlySaving: Paise(monthly ~/ (tips == 0 ? 1 : tips)),
            evidenceTxnIds: const [1],
            facts: const {},
          ),
      ],
      totalMonthly: Paise(monthly),
      settled: true,
      savingsRate: rate,
      couldReach: reach,
    );

List<List<Paise>> _heat({bool spent = true}) => [
  for (var r = 0; r < 7; r++)
    [for (var c = 0; c < 12; c++) Paise(spent && r == 5 && c == 6 ? 50000 : 0)],
];

PatternCandidate _ask(String id) => PatternCandidate(
  id: id,
  kind: PatternKind.recurring,
  rule: null,
  category: 'rent',
  status: PatternStatus.suggested,
  evidence: 4,
  facts: const {'count': 4, 'minPaise': 1500000, 'maxPaise': 1500000},
);

Future<void> _open(
  WidgetTester tester, {
  CompareResult? compare,
  List<TopSpend>? top,
  SavingsReport? report,
  List<List<Paise>>? heat,
  List<PatternCandidate> patterns = const [],
  DateTime? now,
  List<Override> overrides = const [],
  String location = '/insights',
  Future<CompareResult> Function()? compareRead,
  Future<List<TopSpend>> Function()? topRead,
  Future<SavingsReport> Function()? reportRead,
  Future<List<List<Paise>>> Function()? heatRead,
  double textScale = 1,
  Size size = const Size(390, 844),
}) async {
  final engine = await openEngine(tester);
  await pumpApp(
    tester,
    engine,
    initialLocation: location,
    reducedMotion: true,
    textScale: textScale,
    size: size,
    now: now,
    overrides: [
      compareProvider.overrideWith(
        (ref, q) =>
            compareRead?.call() ??
            Future.value(compare ?? _compare(800000, 1000000)),
      ),
      topSpendsProvider.overrideWith(
        (ref) =>
            topRead?.call() ??
            Future.value(top ?? [_top('Swiggy', 40000, 1, 7)]),
      ),
      savingsReportProvider.overrideWith(
        (ref) => reportRead?.call() ?? Future.value(report ?? _report()),
      ),
      spendHeatmapProvider.overrideWith(
        (ref) => heatRead?.call() ?? Future.value(heat ?? _heat()),
      ),
      patternsProvider.overrideWith((ref) => Stream.value(patterns)),
      ...overrides,
    ],
  );
}

Future<void> _see(WidgetTester tester, Finder f) => tester.scrollUntilVisible(
  f,
  200,
  scrollable: find.byType(Scrollable).first,
);

const _dot = ValueKey('entry-badge');
final _levels = heatLevelColors(FincyColors.dark);

class _Recorder implements Canvas {
  final cells = <Rect>[];
  final colors = <Color>[];

  @override
  void drawRRect(RRect rrect, Paint paint) {
    cells.add(rrect.outerRect);
    colors.add(paint.color);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  shellTest('pace pill: below last month, with the forecast from day 4', (
    tester,
  ) async {
    await _open(tester);
    await _see(tester, find.byKey(const ValueKey('pace-pill')));
    expect(find.text('₹2,000 less than 1–9 Nov'), findsOneWidget);
    // 8,000 / 9 days * 31 days.
    expect(find.text('On pace for ₹27,556'), findsOneWidget);
  });

  shellTest('pace pill: above last month', (tester) async {
    await _open(tester, compare: _compare(1500000, 1000000));
    await _see(tester, find.byKey(const ValueKey('pace-pill')));
    expect(find.text('₹5,000 more than 1–9 Nov'), findsOneWidget);
  });

  shellTest('pace pill: same, and nothing to compare', (tester) async {
    await _open(tester, compare: _compare(1000000, 1000000));
    await _see(tester, find.byKey(const ValueKey('pace-pill')));
    expect(find.text('Same as 1–9 Nov'), findsOneWidget);
  });

  shellTest('pace pill: last month has no spending, says so', (tester) async {
    await _open(tester, compare: _compare(1000000, 0));
    await _see(tester, find.byKey(const ValueKey('pace-pill')));
    expect(find.text('Nothing spent in 1–9 Nov to compare'), findsOneWidget);
    // The compare tile never invents a percentage either.
    expect(
      find.text('Nothing spent on the same days of Nov to compare'),
      findsOneWidget,
    );
  });

  shellTest('no forecast before day 4', (tester) async {
    await _open(tester, now: DateTime.utc(2026, 12, 3, 6));
    await _see(tester, find.byKey(const ValueKey('pace-pill')));
    expect(find.byKey(const ValueKey('pace-forecast')), findsNothing);
    expect(find.text('₹2,000 less than 1–3 Nov'), findsOneWidget);
  });

  shellTest('top spends: rows, count and merchant name', (tester) async {
    await _open(
      tester,
      top: [
        _top('swiggy@icici', 125000, 3, 9, merchant: 'Swiggy'),
        _top('Ramesh', 40000, 1, 4, category: 'groceries'),
      ],
    );
    await _see(tester, find.text('Top spends this month'));
    expect(find.text('Swiggy'), findsOneWidget);
    expect(find.text('Food · 3 payments'), findsOneWidget);
    expect(find.text('Ramesh'), findsOneWidget);
    expect(find.text('Groceries · 1 payment'), findsOneWidget);
    expect(find.text('−₹1,250'), findsOneWidget);
  });

  shellTest('top spend row uses TxnTile with the brand colour', (tester) async {
    await _open(
      tester,
      top: [
        // Meru has no full-colour logo, so the tile keeps the brand colour
        // (a full logo may override it, #114).
        _top(
          'meru@icici',
          125000,
          3,
          9,
          merchant: 'Meru',
          merchantId: 'meru',
          merchantColor: 0xFFFC8019,
        ),
      ],
    );
    final row = find.byKey(const ValueKey('top-spend-9'));
    await _see(tester, row);
    final tile = find.descendant(of: row, matching: find.byType(TxnTile));
    expect(tile, findsOneWidget);
    final fills = tester
        .widgetList<ColoredBox>(
          find.descendant(of: tile, matching: find.byType(ColoredBox)),
        )
        .map((b) => b.color);
    expect(fills, contains(const Color(0xFFFC8019)));
    final context = tester.element(row);
    final spend = context.fincyColors.txn.spend;
    final amount = tester.widget<AmountText>(
      find.descendant(of: row, matching: find.byType(AmountText)),
    );
    expect(amount.color, spend);
  });

  shellTest('top spend without a merchant uses a neutral tile', (tester) async {
    await _open(tester, top: [_top('Ramesh', 40000, 1, 4)]);
    final row = find.byKey(const ValueKey('top-spend-4'));
    await _see(tester, row);
    final tile = find.descendant(of: row, matching: find.byType(TxnTile));
    expect(tile, findsOneWidget);
    expect(find.descendant(of: tile, matching: find.text('R')), findsOneWidget);
    final neutral = tester.element(row).fincyColors.txn.neutralTiles;
    final fills = tester
        .widgetList<ColoredBox>(
          find.descendant(of: tile, matching: find.byType(ColoredBox)),
        )
        .map((b) => b.color);
    expect(fills.any(neutral.contains), isTrue);
  });

  shellTest('top spends: one payment opens it', (tester) async {
    await _open(tester, top: [_top('Ramesh', 40000, 1, 4)]);
    final row = find.byKey(const ValueKey('top-spend-4'));
    await _see(tester, row);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.byType(TransactionPage), findsOneWidget);
  });

  shellTest('top spends: several payments open the list', (tester) async {
    await _open(tester, top: [_top('Swiggy', 125000, 3, 9)]);
    final row = find.byKey(const ValueKey('top-spend-9'));
    await _see(tester, row);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.byType(TransactionsPage), findsOneWidget);
  });

  shellTest('top spend with 2 payments opens only those 2', (tester) async {
    final dec = DateTime.utc(2026, 12, 3, 10);
    await _open(
      tester,
      top: [
        _top('Blinkit', 30000, 2, 11, merchant: 'Blinkit', merchantId: 'b'),
      ],
      overrides: [
        ledgerOf([
          entry(
            id: 10,
            paise: 10000,
            at: dec,
            merchantId: 'b',
            merchantName: 'Blinkit',
          ),
          entry(
            id: 11,
            paise: 20000,
            at: dec,
            merchantId: 'b',
            merchantName: 'Blinkit',
          ),
          entry(id: 12, paise: 5000, at: dec, counterparty: 'Ramesh'),
          // Before the month Top spends covers.
          entry(
            id: 13,
            paise: 7000,
            at: DateTime.utc(2026, 11, 20),
            merchantId: 'b',
            merchantName: 'Blinkit',
          ),
        ]),
      ],
    );
    final row = find.byKey(const ValueKey('top-spend-11'));
    await _see(tester, row);
    await tester.tap(row);
    await tester.pumpAndSettle();
    Finder txn(int id) => find.byKey(ValueKey('txn-row-$id'));
    expect(txn(10), findsOneWidget);
    expect(txn(11), findsOneWidget);
    expect(txn(12), findsNothing);
    expect(txn(13), findsNothing);
    expect(find.text('Spent at Blinkit 1–9 Dec'), findsOneWidget);
    expect(find.textContaining('300'), findsWidgets);
    final chip = find.byKey(const ValueKey('transactions-linked-chip'));
    expect(find.text('Blinkit · Dec'), findsOneWidget);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(txn(12), findsOneWidget);
  });

  shellTest('top spend by payee opens only that payee', (tester) async {
    final dec = DateTime.utc(2026, 12, 3, 10);
    await _open(
      tester,
      top: [_top('Ramesh', 15000, 2, 21)],
      overrides: [
        ledgerOf([
          entry(id: 20, paise: 10000, at: dec, counterparty: 'Ramesh'),
          entry(id: 21, paise: 5000, at: dec, counterparty: 'ramesh '),
          entry(id: 22, paise: 5000, at: dec, counterparty: 'Suresh'),
        ]),
      ],
    );
    final row = find.byKey(const ValueKey('top-spend-21'));
    await _see(tester, row);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('txn-row-20')), findsOneWidget);
    expect(find.byKey(const ValueKey('txn-row-21')), findsOneWidget);
    expect(find.byKey(const ValueKey('txn-row-22')), findsNothing);
  });

  shellTest('top spends: empty month says why', (tester) async {
    await _open(tester, top: const [], compare: _compare(0, 1000000));
    await _see(tester, find.text('No spending yet'));
    expect(
      find.text('Payments you make this month will rank here.'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('pace-pill')), findsNothing);
  });

  shellTest('entry tiles: amounts, change and badge', (tester) async {
    await _open(
      tester,
      compare: _compare(870000, 1000000, days: [100000, 0, 770000]),
      report: _report(tips: 9, monthly: 420000, rate: 26, reach: 40),
      patterns: [_ask('a'), _ask('b'), _ask('c')],
    );
    await _see(tester, find.byKey(const ValueKey('entry-habits')));
    Finder within(String key, String text) => find.descendant(
      of: find.byKey(ValueKey(key)),
      matching: find.text(text),
    );
    expect(within('entry-save', '₹4,200'), findsOneWidget);
    expect(within('entry-save', 'a month to keep'), findsOneWidget);
    expect(within('entry-save', '9 changes'), findsOneWidget);
    expect(within('entry-compare', '₹1,300'), findsOneWidget);
    expect(within('entry-compare', 'less than Nov'), findsOneWidget);
    expect(within('entry-habits', 'Saturdays'), findsOneWidget);
    expect(within('entry-habits', 'cost the most'), findsOneWidget);
    expect(within('entry-habits', '3'), findsOneWidget);
    final semantics = tester.widget<Semantics>(
      find
          .ancestor(of: find.byKey(_dot), matching: find.byType(Semantics))
          .first,
    );
    expect(semantics.properties.label, 'When you spend · 3 to confirm');
  });

  shellTest('entry tiles: two to a row, equal heights', (tester) async {
    await _open(tester, patterns: [_ask('a')]);
    await _see(tester, find.byKey(const ValueKey('entry-trends')));
    Rect of(String key) => tester.getRect(find.byKey(ValueKey(key)));
    expect(of('entry-save').top, of('entry-compare').top);
    expect(of('entry-save').height, of('entry-compare').height);
    expect(of('entry-habits').top, of('entry-trends').top);
    expect(of('entry-habits').height, of('entry-trends').height);
    expect(of('entry-habits').top, greaterThan(of('entry-save').bottom));
  });

  shellTest('entry tiles: Free sees no trends figure and gets the paywall', (
    tester,
  ) async {
    await _open(tester);
    final tile = find.byKey(const ValueKey('entry-trends'));
    await _see(tester, tile);
    expect(
      find.descendant(
        of: tile,
        matching: find.text('A year of spending, on Premium'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: tile, matching: find.textContaining('₹')),
      findsNothing,
    );
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(find.byType(TrendsPage), findsNothing);
  });

  shellTest('entry tiles: no badge without questions', (tester) async {
    await _open(tester);
    await _see(tester, find.byKey(const ValueKey('entry-habits')));
    expect(find.byKey(_dot), findsNothing);
  });

  shellTest('entry tiles: no overflow at 2x text on a narrow screen', (
    tester,
  ) async {
    await _open(
      tester,
      patterns: [_ask('a')],
      report: _report(tips: 2, monthly: 100000, rate: 12),
      textScale: 2,
      size: const Size(320, 800),
    );
    await _see(tester, find.byKey(const ValueKey('entry-trends')));
    expect(tester.takeException(), isNull);
  });

  test('the heat picture fills the size it is given', () {
    const size = Size(120, 70);
    final recorder = _Recorder();
    HeatPainter(
      values: [
        for (var r = 0; r < 7; r++) [for (var c = 0; c < 12; c++) 1],
      ],
      peak: 1,
      levels: _levels,
    ).paint(recorder, size);
    expect(recorder.cells, hasLength(84));
    expect(recorder.cells.last.right, closeTo(size.width - 1, .001));
    expect(recorder.cells.last.bottom, closeTo(size.height - 1, .001));
    final empty = _Recorder();
    HeatPainter(values: [], peak: 0, levels: _levels).paint(empty, size);
    expect(empty.cells, isEmpty);
  });

  test('the card pictures repaint only on a change', () {
    const a = RunningPainter(
      now: [1],
      before: [1],
      ink: Colors.red,
      past: Colors.grey,
    );
    expect(a.shouldRepaint(a), isFalse);
    expect(
      a.shouldRepaint(
        const RunningPainter(
          now: [2],
          before: [1],
          ink: Colors.red,
          past: Colors.grey,
        ),
      ),
      isTrue,
    );
    final h = HeatPainter(values: [], peak: 0, levels: _levels);
    expect(h.shouldRepaint(h), isFalse);
    expect(
      h.shouldRepaint(HeatPainter(values: [], peak: 1, levels: _levels)),
      isTrue,
    );
    expect(
      h.shouldRepaint(
        const HeatPainter(values: [], peak: 0, levels: [Colors.red]),
      ),
      isTrue,
    );
  });

  test('a heat cell has the same colour on the tile and on the page', () {
    const peak = 4000;
    final values = [
      [0, 1, 1000, 1001, 2000, 3000, 3001, 4000],
    ];
    final recorder = _Recorder();
    HeatPainter(
      values: values,
      peak: peak,
      levels: _levels,
    ).paint(recorder, const Size(80, 10));
    expect(recorder.colors.map((c) => c.toARGB32()), [
      for (final v in values.first)
        _levels[heatLevel(Paise(v), const Paise(peak))].toARGB32(),
    ]);
    // Four levels, not the tile's old three.
    expect(recorder.colors.map((c) => c.toARGB32()).toSet().length, 5);
  });

  shellTest('entry tiles: waiting patterns on an empty heatmap', (
    tester,
  ) async {
    await _open(tester, heat: _heat(spent: false), patterns: [_ask('a')]);
    await _see(tester, find.byKey(const ValueKey('entry-habits')));
    expect(find.text('No payments to chart yet'), findsOneWidget);
    final semantics = tester.widget<Semantics>(
      find
          .ancestor(of: find.byKey(_dot), matching: find.byType(Semantics))
          .first,
    );
    expect(semantics.properties.label, 'When you spend · 1 to confirm');
  });

  shellTest('entry tiles: no tips, no heat, no questions', (tester) async {
    await _open(tester, heat: _heat(spent: false));
    await _see(tester, find.byKey(const ValueKey('entry-habits')));
    expect(find.text('No savings tips yet'), findsOneWidget);
    expect(find.text('No payments to chart yet'), findsOneWidget);
    expect(find.byKey(_dot), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('entry-habits')),
        matching: find.byType(Text),
      ),
      findsNWidgets(2),
    );
  });

  shellTest('top spends: payments with no payee are not "Unknown"', (
    tester,
  ) async {
    await _open(tester, top: [_top('Unknown', 40000, 2, 7)]);
    await _see(tester, find.text('Unnamed payments'));
    expect(find.text('Unknown'), findsNothing);
  });

  shellTest('Compare tile opens Compare', (tester) async {
    await _open(tester);
    final tile = find.byKey(const ValueKey('entry-compare'));
    await _see(tester, tile);
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(find.byType(ComparePage), findsOneWidget);
  });

  shellTest('Save more and Your habits go to their own routes', (tester) async {
    await _open(tester);
    final save = find.byKey(const ValueKey('entry-save'));
    await _see(tester, save);
    // The pages are built elsewhere: the tap leaves Insights.
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('entry-save')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  shellTest('nothing shows until the ledger is settled', (tester) async {
    await _open(
      tester,
      overrides: [settledProvider.overrideWith((ref) => Stream.value(false))],
    );
    expect(find.text('Reading your messages'), findsWidgets);
    expect(find.byKey(const ValueKey('pace-pill')), findsNothing);
    expect(find.byKey(const ValueKey('entry-save')), findsNothing);
    expect(find.byKey(const ValueKey('entry-compare')), findsNothing);
  });

  shellTest('top spends: a failed read offers a retry that reads again', (
    tester,
  ) async {
    var calls = 0;
    await _open(
      tester,
      topRead: () async {
        if (calls++ == 0) throw StateError('read failed');
        return [_top('Swiggy', 40000, 1, 7)];
      },
    );
    await _see(tester, find.text('Could not add up this month'));
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Could not add up this month'), findsNothing);
    expect(find.byKey(const ValueKey('pace-pill')), findsOneWidget);
  });

  shellTest('entry tiles: a failed read offers a retry that reads again', (
    tester,
  ) async {
    var calls = 0;
    await _open(
      tester,
      reportRead: () async {
        if (calls++ == 0) throw StateError('read failed');
        return _report();
      },
    );
    final error = find.text('Could not add up this month');
    await _see(tester, error);
    await tester.tap(find.text('Try again').last);
    await tester.pumpAndSettle();
    expect(error, findsNothing);
    await _see(tester, find.byKey(const ValueKey('entry-habits')));
    expect(find.text('No savings tips yet'), findsOneWidget);
  });

  for (final (reach, label) in [
    (null, "1 change. Spent 40% more than last month's income"),
    (
      -10,
      "1 change. Spent 40% more than last month's income, "
          'could cut that to 10%',
    ),
    (5, "1 change. Spent 40% more than last month's income, could keep 5%"),
    (null, '1 change'),
  ]) {
    shellTest('entry tiles: the saving picture says the rate ($label)', (
      tester,
    ) async {
      await _open(
        tester,
        report: _report(
          tips: 1,
          monthly: 100000,
          rate: label == '1 change' ? null : -40,
          reach: reach,
        ),
      );
      expect(
        find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.label == label,
        ),
        findsOneWidget,
      );
    });
  }

  shellTest('entry tiles: the pictures repaint when the data changes', (
    tester,
  ) async {
    var days = [100000, 0, 770000];
    var heat = _heat();
    await _open(
      tester,
      compareRead: () async => _compare(870000, 1000000, days: days),
      heatRead: () async => heat,
    );
    final tile = find.byKey(const ValueKey('entry-compare'));
    await _see(tester, tile);
    days = [5000, 900000, 0];
    heat = _heat(spent: false);
    containerOf(tester)
      ..invalidate(compareProvider)
      ..invalidate(spendHeatmapProvider);
    await tester.pumpAndSettle();
    expect(find.text('No payments to chart yet'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('Compare: not categorised line', () {
    const line = ValueKey('uncategorised-line');
    // 2026-12-09 11:30 IST, the harness default.
    final now = DateTime.utc(2026, 12, 9, 6);

    /// Opens Compare with [count] payments in whatever period it asks about;
    /// [asked] collects the periods.
    Future<void> openCompare(
      WidgetTester tester,
      List<QuestionPeriod> asked, {
      int count = 3,
      bool premium = false,
    }) => _open(
      tester,
      location: Routes.insightsCompare,
      overrides: [
        uncategorisedCountProvider.overrideWith((ref, period) {
          asked.add(period);
          return AsyncData(count);
        }),
        if (premium)
          entitlementProvider.overrideWithValue(
            const Entitlement(premium: true),
          ),
      ],
    );

    shellTest("shows under the header for last month's same days", (
      tester,
    ) async {
      final asked = <QuestionPeriod>[];
      await openCompare(tester, asked);
      expect(find.byKey(line), findsOneWidget);
      expect(asked.last, sameDaysLastMonth(now));
      // Under the header, outside the scroll view.
      expect(
        find.descendant(
          of: find.byType(SingleChildScrollView),
          matching: find.byKey(line),
        ),
        findsNothing,
      );
    });

    shellTest('is hidden at 0', (tester) async {
      await openCompare(tester, [], count: 0);
      expect(find.byKey(line), findsNothing);
    });

    shellTest('follows the period picked', (tester) async {
      final asked = <QuestionPeriod>[];
      await openCompare(tester, asked, premium: true);
      Future<void> period(String name) async {
        await tester.tap(find.byKey(const ValueKey('compare-period')));
        await tester.pumpAndSettle();
        final row = find.byKey(ValueKey('compare-period-$name'));
        await tester.ensureVisible(row);
        await tester.tap(row);
        await tester.pumpAndSettle();
      }

      await period('fullMonth');
      expect(asked.last, (
        fromUtc: istDayStartUtc(2026, 11, 1),
        toUtc: istDayStartUtc(2026, 12, 1),
      ));
      await period('average3');
      // The 3-month average: one span over the three same-day ranges.
      expect(asked.last, (
        fromUtc: istDayStartUtc(2026, 9, 1),
        toUtc: istDayStartUtc(2026, 11, 10),
      ));
      await period('lastYear');
      expect(asked.last, sameDaysMonthsBack(now, 12));
    });
  });
}
