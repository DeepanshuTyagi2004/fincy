import 'dart:async';

import 'package:fincy/app/providers.dart';
import 'package:fincy/app/theme/fincy_colors.dart';
import 'package:fincy/features/splits/split_detail_sheet.dart';
import 'package:fincy/features/splits/split_form.dart';
import 'package:fincy/features/splits/splits_models.dart';
import 'package:fincy/features/splits/splits_repository.dart';
import 'package:fincy/features/transaction/swipe_to_split.dart';
import 'package:fincy/features/transaction/transaction_page.dart';
import 'package:fincy/features/transaction/transaction_row.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/entries.dart';
import '../../support/pump_fincy.dart';

final _now = DateTime.utc(2026, 12, 9, 6);
const _swipe = Key('swipe');

/// A scrolling list of one swipeable row; the result counts split requests.
Future<List<int>> _pump(WidgetTester tester, {bool enabled = true}) async {
  final opened = <int>[];
  await pumpFincy(
    tester,
    Scaffold(
      body: ListView(
        children: [
          SwipeToSplit(
            key: _swipe,
            enabled: enabled,
            onSplit: () => opened.add(1),
            child: const SizedBox(
              height: 72,
              child: Center(child: Text('Swiggy')),
            ),
          ),
          const SizedBox(height: 1600),
        ],
      ),
    ),
  );
  return opened;
}

Future<TestGesture> _hold(WidgetTester tester, Finder at) =>
    tester.startGesture(tester.getCenter(at));

/// Answers only the one split the Your share line reads.
class _Repo extends Fake implements SplitsRepository {
  @override
  Future<Expense> expense(String id) async => Expense.fromJson({
    'id': id,
    'groupId': 'g1',
    'paise': 500000,
    'payerUserId': 'me',
    'createdBy': 'me',
    'shares': <Object?>[],
    'createdAt': '2026-12-09T06:00:00.000Z',
  });
}

void main() {
  group('SwipeToSplit', () {
    testWidgets('left swipe past 30% opens drawer', (tester) async {
      final opened = await _pump(tester);
      // 390 wide: 30% is 117.
      await tester.drag(find.text('Swiggy'), const Offset(-140, 0));
      await tester.pumpAndSettle();
      expect(opened, hasLength(1));
      // Sprang back to rest.
      expect(tester.getCenter(find.text('Swiggy')).dx, closeTo(195, 1));
    });

    testWidgets('after onSplit the panel is gone even under a covering route', (
      tester,
    ) async {
      await pumpFincy(
        tester,
        Builder(
          builder: (context) => Scaffold(
            body: SwipeToSplit(
              key: _swipe,
              enabled: true,
              // A route over the page pauses its tickers, as the drawer does.
              onSplit: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const Scaffold(body: Text('drawer')),
                ),
              ),
              child: const SizedBox(
                height: 72,
                child: Center(child: Text('Swiggy')),
              ),
            ),
          ),
        ),
      );
      await tester.drag(find.text('Swiggy'), const Offset(-200, 0));
      await tester.pumpAndSettle();
      expect(find.text('drawer'), findsOneWidget);
      Navigator.of(tester.element(find.text('drawer'))).pop();
      await tester.pumpAndSettle();
      // At rest, no teal sliver left behind.
      expect(tester.getCenter(find.text('Swiggy')).dx, closeTo(195, 1));
      expect(find.text('Split'), findsNothing);
      expect(find.byIcon(Icons.call_split_rounded), findsNothing);
    });

    testWidgets('the panel is a flat block, inset from the row', (
      tester,
    ) async {
      await pumpFincy(
        tester,
        Scaffold(
          body: SwipeToSplit(
            key: _swipe,
            enabled: true,
            onSplit: () {},
            verticalInset: 4,
            child: const SizedBox(
              height: 72,
              child: Center(child: Text('Swiggy')),
            ),
          ),
        ),
      );
      final g = await _hold(tester, find.text('Swiggy'));
      await g.moveBy(const Offset(-30, 0));
      await g.moveBy(const Offset(-60, 0));
      await tester.pump();
      final panel = find
          .ancestor(of: find.text('Split'), matching: find.byType(ColoredBox))
          .first;
      expect(tester.widget<ColoredBox>(panel).color, FincyColors.dark.press);
      // Inset by the row's own vertical margin, and flush with its right edge.
      expect(tester.getSize(panel).height, 72 - 2 * 4);
      expect(tester.getRect(panel).right, 390);
      await g.up();
      await tester.pumpAndSettle();
    });

    testWidgets('short left swipe springs back without opening', (
      tester,
    ) async {
      final opened = await _pump(tester);
      await tester.drag(find.text('Swiggy'), const Offset(-60, 0));
      await tester.pumpAndSettle();
      expect(opened, isEmpty);
      expect(tester.getCenter(find.text('Swiggy')).dx, closeTo(195, 1));
    });

    testWidgets('fling opens', (tester) async {
      final opened = await _pump(tester);
      await tester.fling(find.text('Swiggy'), const Offset(-60, 0), 1500);
      await tester.pumpAndSettle();
      expect(opened, hasLength(1));
    });

    testWidgets('vertical drag scrolls, does not open drawer', (tester) async {
      final opened = await _pump(tester);
      await tester.drag(find.text('Swiggy'), const Offset(-30, -200));
      await tester.pumpAndSettle();
      expect(opened, isEmpty);
      expect(
        tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels,
        greaterThan(0),
      );
    });

    testWidgets('right drag does nothing', (tester) async {
      final opened = await _pump(tester);
      final before = tester.getTopLeft(find.text('Swiggy'));
      final gesture = await _hold(tester, find.text('Swiggy'));
      await gesture.moveBy(const Offset(200, 0));
      await tester.pump();
      expect(tester.getTopLeft(find.text('Swiggy')), before);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(opened, isEmpty);
    });

    testWidgets('the panel shows Split while dragging', (tester) async {
      await _pump(tester);
      final gesture = await _hold(tester, find.text('Swiggy'));
      await gesture.moveBy(const Offset(-30, 0));
      await gesture.moveBy(const Offset(-100, 0));
      await tester.pump();
      expect(find.text('Split'), findsOneWidget);
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('disabled does not swipe', (tester) async {
      final opened = await _pump(tester, enabled: false);
      await tester.drag(find.text('Swiggy'), const Offset(-200, 0));
      await tester.pumpAndSettle();
      expect(opened, isEmpty);
    });
  });

  group('eligibility', () {
    test('only a plain unsplit debit', () {
      expect(canSwipeToSplit(entry()), isTrue);
      expect(canSwipeToSplit(entry(direction: Direction.credit)), isFalse);
      expect(canSwipeToSplit(entry(excluded: true)), isFalse);
      expect(
        canSwipeToSplit(entry(ledgerClass: LedgerClass.transfer)),
        isFalse,
      );
      expect(
        canSwipeToSplit(entry(groupStatus: GroupStatus.clubbed, groupId: 1)),
        isFalse,
      );
      expect(canSwipeToSplit(entry(splitId: 's1', myShare: 100)), isFalse);
    });

    testWidgets('credit row has no swipe', (tester) async {
      await pumpFincy(
        tester,
        Scaffold(
          body: TransactionRow(
            entry: entry(direction: Direction.credit, paise: 60000),
            now: _now,
            fullLogos: const {},
          ),
        ),
      );
      final gesture = await _hold(tester, find.byType(TransactionRow));
      await gesture.moveBy(const Offset(-30, 0));
      await gesture.moveBy(const Offset(-100, 0));
      await tester.pump();
      expect(find.text('Split'), findsNothing);
      await gesture.up();
    });

    testWidgets('a debit row reveals the panel', (tester) async {
      await pumpFincy(
        tester,
        Scaffold(
          body: TransactionRow(entry: entry(), now: _now, fullLogos: const {}),
        ),
      );
      final gesture = await _hold(tester, find.byType(TransactionRow));
      await gesture.moveBy(const Offset(-30, 0));
      await gesture.moveBy(const Offset(-100, 0));
      await tester.pump();
      expect(find.text('Split'), findsOneWidget);
      await gesture.up();
      await tester.pumpAndSettle();
    });
  });

  testWidgets('semantics action Split is on the row\'s own labelled node', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpFincy(
      tester,
      Scaffold(
        body: TransactionRow(entry: entry(), now: _now, fullLogos: const {}),
      ),
    );
    // Exactly one node carries the action, and it is the labelled row.
    final nodes = find.semantics
        .byAction(SemanticsAction.customAction)
        .evaluate();
    expect(nodes, hasLength(1));
    expect(nodes.single.label, contains('Swiggy'));
    handle.dispose();
  });

  testWidgets('swiping a debit row opens the split drawer for it', (
    tester,
  ) async {
    final e = entry(id: 5, paise: 25000);
    await pumpFincy(
      tester,
      Scaffold(
        body: TransactionRow(entry: e, now: _now, fullLogos: const {}),
      ),
      settle: false,
      rank: const [],
    );
    await tester.drag(find.byType(TransactionRow), const Offset(-250, 0));
    await tester.pump(const Duration(seconds: 1));
    final args = tester.widget<SplitForm>(find.byType(SplitForm)).args;
    expect(args.txnId, 5);
    expect(args.paise, 25000);
  });

  testWidgets('the screen reader Split action opens the drawer', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final e = entry(id: 6, paise: 31000);
    await pumpFincy(
      tester,
      Scaffold(
        body: TransactionRow(entry: e, now: _now, fullLogos: const {}),
      ),
      settle: false,
      rank: const [],
    );
    final node = find.semantics.byAction(SemanticsAction.customAction);
    final id = node
        .evaluate()
        .single
        .getSemanticsData()
        .customSemanticsActionIds!
        .single;
    tester.semantics.performAction(
      node,
      SemanticsAction.customAction,
      args: id,
    );
    await tester.pump(const Duration(seconds: 1));
    expect(tester.widget<SplitForm>(find.byType(SplitForm)).args.txnId, 6);
    handle.dispose();
  });

  testWidgets('a row in a pager opts out of the swipe', (tester) async {
    await pumpFincy(
      tester,
      Scaffold(
        body: TransactionRow(
          entry: entry(),
          now: _now,
          fullLogos: const {},
          swipeToSplit: false,
        ),
      ),
    );
    final gesture = await _hold(tester, find.byType(TransactionRow));
    await gesture.moveBy(const Offset(-30, 0));
    await gesture.moveBy(const Offset(-100, 0));
    await tester.pump();
    expect(find.text('Split'), findsNothing);
    await gesture.up();
  });

  testWidgets('split row shows share and "of ₹5,000"', (tester) async {
    await pumpFincy(
      tester,
      Scaffold(
        body: TransactionRow(
          entry: entry(
            paise: 120000,
            myShare: 120000,
            paidPaise: 500000,
            splitId: 's1',
          ),
          now: _now,
          fullLogos: const {},
        ),
      ),
    );
    expect(find.text('of ₹5,000'), findsOneWidget);
    expect(find.textContaining('1,200', findRichText: true), findsOneWidget);
  });

  testWidgets('transaction page shows Your share line', (tester) async {
    final split = entry(
      id: 7,
      paise: 120000,
      myShare: 120000,
      paidPaise: 500000,
      splitId: 's1',
    );
    await pumpFincy(
      tester,
      ProviderScope(
        overrides: [
          ambientMotionProvider.overrideWithValue(false),
          ledgerOf([split]),
          groupsProvider.overrideWith(
            (ref) async => const [
              Group(id: 'g1', name: 'Goa trip', memberCount: 3),
            ],
          ),
        ],
        child: const TransactionPage(id: 7),
      ),
    );
    expect(find.byKey(const ValueKey('txn-your-share')), findsOneWidget);
    expect(find.textContaining('Your share ₹1,200 of ₹5,000'), findsOneWidget);
  });

  testWidgets('Your share line names the group of the split', (tester) async {
    final split = entry(
      id: 7,
      paise: 120000,
      myShare: 120000,
      paidPaise: 500000,
      splitId: 's1',
    );
    await pumpFincy(
      tester,
      ProviderScope(
        overrides: [
          ambientMotionProvider.overrideWithValue(false),
          ledgerOf([split]),
          splitsRepositoryProvider.overrideWithValue(_Repo()),
          groupsProvider.overrideWith(
            (ref) async => const [
              Group(id: 'g1', name: 'Goa trip', memberCount: 3),
            ],
          ),
        ],
        child: const TransactionPage(id: 7),
      ),
    );
    expect(
      find.textContaining('Your share ₹1,200 of ₹5,000 · Goa trip'),
      findsOneWidget,
    );
  });

  testWidgets('a part split says what counts and names the share', (
    tester,
  ) async {
    // ₹5,000 paid, ₹3,000 of it split, share ₹1,500: ₹3,500 counts.
    final split = entry(
      id: 7,
      paise: 350000,
      myShare: 150000,
      paidPaise: 500000,
      splitId: 's1',
    );
    await pumpFincy(
      tester,
      ProviderScope(
        overrides: [
          ambientMotionProvider.overrideWithValue(false),
          ledgerOf([split]),
          groupsProvider.overrideWith((ref) async => const <Group>[]),
        ],
        child: const TransactionPage(id: 7),
      ),
    );
    expect(
      find.text('Counts as ₹3,500 of ₹5,000, your share ₹1,500'),
      findsOneWidget,
    );
  });

  testWidgets('tapping the Your share card opens the split detail', (
    tester,
  ) async {
    final split = entry(
      id: 7,
      paise: 120000,
      myShare: 120000,
      paidPaise: 500000,
      splitId: 's1',
    );
    await pumpFincy(
      tester,
      ProviderScope(
        overrides: [
          ambientMotionProvider.overrideWithValue(false),
          ledgerOf([split]),
          splitDetailProvider.overrideWith(
            (ref, id) => Completer<Expense>().future,
          ),
        ],
        child: const TransactionPage(id: 7),
      ),
      settle: false,
    );
    await tester.pump(const Duration(seconds: 1));
    final share = find.byKey(const ValueKey('txn-your-share'));
    await tester.ensureVisible(share);
    await tester.pump();
    await tester.tap(share);
    await tester.pump(const Duration(seconds: 1));
    final sheet = tester.widget<SplitDetailSheet>(
      find.byType(SplitDetailSheet),
    );
    expect(sheet.splitId, 's1');
  });

  testWidgets('Open split on an already split payment opens its split', (
    tester,
  ) async {
    final split = entry(
      id: 7,
      paise: 120000,
      myShare: 120000,
      paidPaise: 500000,
      splitId: 's1',
    );
    await pumpFincy(
      tester,
      ProviderScope(
        overrides: [
          ambientMotionProvider.overrideWithValue(false),
          ledgerOf([split]),
          splitDetailProvider.overrideWith(
            (ref, id) => Completer<Expense>().future,
          ),
        ],
        child: const TransactionPage(id: 7),
      ),
      settle: false,
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byKey(const ValueKey('txn-split')));
    await tester.pump(const Duration(seconds: 1));
    expect(
      tester.widget<SplitDetailSheet>(find.byType(SplitDetailSheet)).splitId,
      's1',
    );
    expect(find.byType(SplitForm), findsNothing);
  });

  testWidgets('a split row says "of ₹5,000" when it is read aloud', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpFincy(
      tester,
      Scaffold(
        body: TransactionRow(
          entry: entry(
            paise: 120000,
            myShare: 120000,
            paidPaise: 500000,
            splitId: 's1',
          ),
          now: _now,
          fullLogos: const {},
        ),
      ),
    );
    expect(
      tester.getSemantics(find.byType(TransactionRow)).label,
      contains('of ₹5,000'),
    );
    handle.dispose();
  });
}
