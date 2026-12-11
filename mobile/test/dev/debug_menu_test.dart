import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/widgets.dart' show Scrollable;
import 'package:fincy/dev/sample_sms.dart';
import 'package:fincy/features/home/recent_list.dart';
import 'package:fincy/widgets/list_row.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shell_harness.dart';

/// Blank space at the top of Home, in every state.
const _corner = Offset(10, 100);

final _now = DateTime.utc(2026, 12, 9, 6);

void main() {
  test('sampleSms is synthetic, dated in the last six weeks, never future', () {
    final messages = sampleSms(_now);
    expect(messages.length, greaterThanOrEqualTo(40));
    final oldest = _now.subtract(const Duration(days: 43));
    for (final m in messages) {
      expect(m.receivedAt.isUtc, isTrue);
      expect(m.receivedAt.isAfter(_now), isFalse);
      expect(m.receivedAt.isAfter(oldest), isTrue);
    }
    expect(
      messages.where((m) => m.receivedAt.isAfter(DateTime.utc(2026, 12, 1))),
      isNotEmpty,
    );
  });

  test('early morning samples never land after now', () {
    final early = DateTime.utc(2026, 12, 9, 0, 30);
    final messages = sampleSms(early);
    expect(messages.where((m) => m.receivedAt.isAfter(early)), isEmpty);
    expect(messages.first.receivedAt.isAfter(early), isFalse);
  });

  test('the engine admits every financial sample', () async {
    final engine = await FincyEngine.open(
      executor: NativeDatabase.memory(),
      parserBundleJson: File('assets/parser/bundle.json').readAsStringSync(),
      merchantsJson: File('assets/parser/merchants.json').readAsStringSync(),
      shopWordsJson: File('assets/parser/shop_words.json').readAsStringSync(),
      fingerprintKey: List<int>.filled(32, 7),
      fullClassifyDelay: Duration.zero,
    );
    addTearDown(engine.close);
    final report = await engine.ingest(sampleSms(_now));
    expect(report.rejected, 0);
    expect(report.unknown, 0);
    expect(report.duplicates, 0);
    expect(report.nonFinancial, 4);
    expect(report.parsed, 36);
  });

  shellTest('long-press on the greeting loads samples into Home', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    await pumpApp(tester, engine, now: _now);
    expect(find.byType(RecentList), findsNothing);

    await tester.longPressAt(_corner);
    await tester.pumpAndSettle();
    expect(find.text('Debug menu'), findsOneWidget);
    expect(find.text('Ingest report'), findsNothing);

    await tester.tap(find.text('Load sample SMS'));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 1)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Ingest report'), findsOneWidget);
    expect(find.widgetWithText(ListRow, 'Parsed'), findsOneWidget);
    expect(find.text('36'), findsOneWidget);
    final month = (await tester.runAsync(() => engine.monthSummary(2026, 12)))!;
    expect(month.spend.value, greaterThan(0));
    final ledger = (await tester.runAsync(() => engine.watchLedger().first))!;
    expect(ledger, isNotEmpty);

    // Close the sheet; Home behind it is now filled.
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    // The Just paid section above pushes Recent below the fold.
    await tester.scrollUntilVisible(
      find.byType(RecentList),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byType(RecentList), findsOneWidget);
  });

  shellTest('a failing engine shows the error and allows another try', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    await pumpApp(tester, engine, now: _now);
    await tester.longPressAt(_corner);
    await tester.pumpAndSettle();
    await tester.runAsync(engine.close);
    await tester.tap(find.text('Load sample SMS'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 1)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Could not load the sample messages'), findsOneWidget);
    expect(find.text('Load sample SMS'), findsOneWidget);
  });
}
