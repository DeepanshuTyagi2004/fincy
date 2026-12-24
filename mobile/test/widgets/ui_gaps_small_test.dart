import 'dart:math';

import 'package:fincy/app/category_order.dart';
import 'package:fincy/app/dealt.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/app/theme/fincy_colors.dart';
import 'package:fincy/app/theme/fincy_theme.dart';
import 'package:fincy/features/sorting/question_when.dart';
import 'package:fincy/features/today/today_page.dart' show usualDay;
import 'package:fincy/features/transaction/entry_display.dart';
import 'package:fincy/features/transaction/txn_tile.dart';
import 'package:fincy/l10n/gen/app_localizations.dart';
import 'package:fincy/widgets/chart_tap.dart';
import 'package:fincy/widgets/fincy_segmented.dart';
import 'package:fincy/widgets/fincy_tabs.dart';
import 'package:fincy/widgets/paper_grain.dart';
import 'package:fincy/widgets/poster_text.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/entries.dart';
import '../support/memory_key_store.dart';
import '../support/pump_fincy.dart';

void main() {
  test('two equal dealt silks are one in a set', () {
    final a = Dealt.derived('payment:1');
    final b = Dealt.derived('payment:1');
    expect({a, b}, hasLength(1));
  });

  test('a deck full of groups still drops the oldest', () async {
    final deck = await DealDeck.load(MemoryKeyStore(), random: Random(1));
    for (var i = 0; i <= DealDeck.limit; i++) {
      deck.of('group:$i', keep: true);
    }
    expect(deck.peek('group:0'), isNull);
    expect(deck.peek('group:${DealDeck.limit}'), isNotNull);
  });

  test('a failed category ranking is not read again by itself', () async {
    var reads = 0;
    final container = ProviderContainer(
      overrides: [
        firstReadProvider.overrideWith((ref) {
          reads++;
          throw StateError('read');
        }),
      ],
    );
    addTearDown(container.dispose);
    container.listen(categoryRankProvider, (_, _) {});
    await Future<void>.delayed(const Duration(milliseconds: 600));
    expect(container.read(categoryRankProvider).hasError, isTrue);
    expect(reads, 1);
  });

  test('the paper grain never needs painting again', () {
    expect(
      const PaperGrainPainter().shouldRepaint(const PaperGrainPainter()),
      isFalse,
    );
  });

  test('a chip label colour is the same from one theme build to the next', () {
    final a = FincyTheme.light().chipTheme.labelStyle!.color!;
    final b = FincyTheme.light().chipTheme.labelStyle!.color!;
    expect(a, b);
    expect(a.hashCode, b.hashCode);
  });

  test('several payments from one bank say how many', () {
    final l10n = lookupAppLocalizations(const Locale('en'));
    expect(
      paymentSubLine(l10n, entry(), 'Today, 3:00 pm', count: 3),
      'HDFC · UPI · Today, 3:00 pm · 3 payments',
    );
  });

  test('each kind of payment has its own text colour', () {
    final colors = FincyTheme.dark().extension<FincyColors>()!.txn;
    final of = {
      for (final kind in TxnKind.values) kind: txnKindColor(colors, kind),
    };
    expect(of[TxnKind.spend], colors.spend);
    expect(of[TxnKind.received], colors.received);
    expect(of[TxnKind.selfTransfer], colors.transfer);
    expect(of[TxnKind.cardBill], colors.cardBill);
    expect(of[TxnKind.check], colors.check);
    expect(of[TxnKind.linked], colors.linked);
  });

  test('the usual day of an even number of days is between the middle two', () {
    final spend = {
      1: const Paise(100),
      2: const Paise(200),
      3: const Paise(400),
      4: const Paise(900),
    };
    expect(usualDay(spend, 5), const Paise(300));
    expect(usualDay(spend, 1), isNull);
  });

  testWidgets('a long word shrinks, also where heights are asked first', (
    tester,
  ) async {
    const word = 'Unsubscribedsubscriptions';
    await pumpFincy(
      tester,
      const Scaffold(
        body: SizedBox(
          width: 200,
          child: Column(
            children: [
              IntrinsicHeight(
                child: PosterText(word, style: TextStyle(fontSize: 48)),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Expanded(
                    child: PosterText(word, style: TextStyle(fontSize: 48)),
                  ),
                  Text('x'),
                ],
              ),
              IntrinsicWidth(
                child: PosterText(word, style: TextStyle(fontSize: 48)),
              ),
            ],
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    for (final found in find.byType(PosterText).evaluate()) {
      expect(found.size!.width, lessThanOrEqualTo(200));
    }
    final box = tester.renderObject<RenderBox>(find.byType(PosterText).first);
    expect(box.getMinIntrinsicWidth(double.infinity), 0);
    expect(box.getMinIntrinsicHeight(200), box.getMaxIntrinsicHeight(200));
    expect(box.getDryLayout(const BoxConstraints(maxWidth: 200)), box.size);
  });

  testWidgets('a screen reader can open a chart and pick a tab or segment', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    Offset? opened;
    var tab = 0;
    var segment = 0;
    await pumpFincy(
      tester,
      Scaffold(
        body: Column(
          children: [
            ChartTap(
              label: 'Month',
              hint: 'Opens the calendar',
              onTap: (at, _) => opened = at,
              child: const SizedBox(width: 200, height: 40),
            ),
            FincyTabs(
              labels: const ['Spent', 'Received'],
              selected: 0,
              onChanged: (i) => tab = i,
            ),
            FincySegmented(
              labels: const ['Week', 'Year'],
              selected: 0,
              onChanged: (i) => segment = i,
            ),
          ],
        ),
      ),
    );
    for (final label in ['Month', 'Received', 'Year']) {
      tester.semantics.performAction(
        find.semantics.byLabel(label),
        SemanticsAction.tap,
      );
    }
    await tester.pump();
    expect(opened!.dx, greaterThan(150));
    expect(tab, 1);
    expect(segment, 1);
    semantics.dispose();
  });
}
