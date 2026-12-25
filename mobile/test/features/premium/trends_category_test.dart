import '../../support/entries.dart';
import 'dart:async';

import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/features/premium/paywall_page.dart';
import 'package:fincy/features/premium/trends_data.dart';
import 'package:fincy/features/transaction/transaction_page.dart';
import 'package:fincy/features/transaction/transaction_row.dart';
import 'package:fincy/widgets/drag_line_chart.dart';
import 'package:fincy/widgets/states.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../../support/premium_support.dart';
import '../../support/pump_fincy.dart' show smallPhone;
import '../../support/shell_harness.dart';

final _december = Routes.trendsCategoryOf('food', year: 2026, month: 12);

/// Twelve months: food at ₹1,000, then ₹1,500 in December; none in November.
final _figures = <Override>[
  // Fincy has payments from before these months: each is covered in full.
  ledgerOf([entry(id: 99, at: DateTime.utc(2025, 1, 1))]),
  trendsProvider.overrideWith(
    (ref) async => [
      for (var i = 0; i < 12; i++)
        (
          year: 2026,
          month: i + 1,
          spend: const Paise(900000),
          income: const Paise(0),
        ),
    ],
  ),
  trendsCategoriesProvider.overrideWith(
    (ref) async => [
      for (var i = 0; i < 12; i++)
        {
          if (i != 10) 'food': Paise(i == 11 ? 150000 : 110000),
          'rent': const Paise(500000),
        },
    ],
  ),
];

Future<void> _open(
  WidgetTester tester,
  String path, {
  bool premium = true,
  List<Override> extra = const [],
  bool dark = true,
  double textScale = 1,
  Size size = const Size(390, 844),
}) async {
  final rig = await PremiumRig.create();
  final engine = await openEngine(tester, messages: sampleMessages);
  await pumpApp(
    tester,
    engine,
    initialLocation: path,
    reducedMotion: true,
    keys: rig.keys,
    dark: dark,
    textScale: textScale,
    size: size,
    overrides: [
      ...rig.screenOverrides(),
      if (premium)
        entitlementProvider.overrideWithValue(const Entitlement(premium: true)),
      ...extra,
    ],
  );
}

void main() {
  shellTest('a category in Trends opens its own page', (tester) async {
    await _open(
      tester,
      Routes.trends,
      size: const Size(390, 1800),
      extra: _figures,
    );
    await tester.tap(find.byKey(const ValueKey('trends-category-food')));
    await tester.pumpAndSettle();
    expect(find.text('Food'), findsOneWidget);
    expect(find.text('Spent in December so far'), findsOneWidget);
    expect(find.text('₹500 above a usual month.'), findsOneWidget);
    expect(find.text('12 months: ₹12,500'), findsOneWidget);
  });

  shellTest('its line picks a month; one without any says so', (tester) async {
    await _open(tester, _december, extra: _figures);
    final line = find.byType(DragLineChart);
    expect(tester.widget<DragLineChart>(line).points, hasLength(12));
    final box = tester.getRect(line);
    await tester.tapAt(box.centerLeft + const Offset(1, 0));
    await tester.pumpAndSettle();
    expect(find.text('Spent in January'), findsOneWidget);
    expect(find.text('₹100 above a usual month.'), findsOneWidget);

    await tester.tapAt(box.centerLeft + Offset(box.width * 10 / 11, 0));
    await tester.pumpAndSettle();
    expect(find.text('Nothing spent here in November.'), findsOneWidget);
    expect(find.text('₹1,000 below a usual month.'), findsOneWidget);
    expect(find.byType(TransactionRow), findsNothing);
  });

  shellTest('the same every month is a usual month', (tester) async {
    await _open(
      tester,
      _december,
      extra: [
        ..._figures.take(2),
        trendsCategoriesProvider.overrideWith(
          (ref) async => [
            for (var i = 0; i < 12; i++) {'food': const Paise(100000)},
          ],
        ),
      ],
    );
    expect(find.text('The same as a usual month.'), findsOneWidget);
  });

  shellTest('it lists the month\'s payments, which open', (tester) async {
    await _open(tester, _december, size: const Size(390, 1800));
    // One month of messages: no line and no usual.
    expect(find.byType(DragLineChart), findsNothing);
    final row = find.byType(TransactionRow).first;
    await tester.ensureVisible(row);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.byType(TransactionPage), findsOneWidget);
  });

  shellTest('it starts on the month it was opened from', (tester) async {
    await _open(
      tester,
      Routes.trendsCategoryOf('food', year: 2026, month: 3),
      extra: _figures,
    );
    expect(find.text('Spent in March'), findsOneWidget);
  });

  shellTest('a category never spent on is empty', (tester) async {
    await _open(
      tester,
      Routes.trendsCategoryOf('travel', year: 2026, month: 12),
    );
    expect(find.byType(EmptyState), findsOneWidget);
  });

  shellTest('Free sees the lock, which opens the paywall', (tester) async {
    await _open(tester, _december, premium: false);
    expect(find.text('Trends are on Premium'), findsOneWidget);
    expect(find.byType(TransactionRow), findsNothing);
    final unlock = find.text('Unlock with Premium');
    await tester.ensureVisible(unlock);
    await tester.tap(unlock);
    await tester.pumpAndSettle();
    expect(find.byType(PaywallPage), findsOneWidget);
  });

  shellTest('no figure during the first read, nor while it loads', (
    tester,
  ) async {
    await _open(
      tester,
      _december,
      extra: [firstReadProvider.overrideWithValue(true)],
    );
    expect(find.byType(ReadingState), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await _open(
      tester,
      _december,
      extra: [
        trendsProvider.overrideWith(
          (ref) => Completer<List<MonthTotals>>().future,
        ),
      ],
    );
    expect(find.byType(LoadingState), findsOneWidget);
  });

  shellTest('a failed read offers a retry that reads again', (tester) async {
    var reads = 0;
    await _open(
      tester,
      _december,
      extra: [
        trendsProvider.overrideWith((ref) {
          reads++;
          throw StateError('read');
        }),
      ],
    );
    expect(find.text('Could not load trends'), findsOneWidget);
    final before = reads;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(reads, greaterThan(before));
  });

  for (final dark in [true, false]) {
    shellTest('fits 320 x 568 at 200% text, dark: $dark', (tester) async {
      await _open(
        tester,
        _december,
        extra: _figures,
        dark: dark,
        textScale: 2,
        size: smallPhone,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
