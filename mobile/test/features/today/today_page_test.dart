import 'dart:async';

import 'package:fincy/features/splits/split_form.dart';
import 'package:fincy/features/today/today_page.dart';
import 'package:fincy/features/today/today_providers.dart';
import 'package:fincy/features/transaction/transaction_row.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:fincy/widgets/states.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/pick_just.dart';
import '../../support/shell_harness.dart';
import 'today_harness.dart';

Finder _starting(String prefix) => find.byWidgetPredicate(
  (w) => switch (w.key) {
    ValueKey<String>(:final value) => value.startsWith(prefix),
    _ => false,
  },
);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
  await tester.tap(finder.first);
  await settleReal(tester);
}

Future<FincyEngine> _open(
  WidgetTester tester,
  List<IncomingSms> messages, {
  Size size = const Size(390, 1600),
  double textScale = 1,
  bool dark = true,
  int? startId,
}) async {
  final engine = await openEngine(tester, messages: messages);
  await mountToday(
    tester,
    TodayPage(startId: startId),
    engine: engine,
    scroll: false,
    size: size,
    textScale: textScale,
    dark: dark,
  );
  return engine;
}

/// Holds back, or fails, writes of a handled mark: the second and the third,
/// each until its gate opens.
class _MarkWrites extends QueryInterceptor {
  final gates = {2: Completer<void>(), 3: Completer<void>()};
  bool armed = false;
  bool fail = false;
  int _writes = 0;

  @override
  Future<int> runInsert(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    if (armed && statement.contains('payment_prompts')) {
      if (++_writes == 2 && fail) throw StateError('broken');
      await gates[_writes]?.future;
    }
    return executor.runInsert(statement, args);
  }
}

Future<(FincyEngine, _MarkWrites)> _openTwoSorted(WidgetTester tester) async {
  final writes = _MarkWrites();
  final engine = (await tester.runAsync(
    () => openMemoryEngine(
      executor: NativeDatabase.memory().interceptWith(writes),
    ),
  ))!;
  addTearDown(() => tester.runAsync(engine.close));
  final other = fixtureSms(
    'icici_upi_debit',
    receivedAt: DateTime.utc(2026, 12, 10, 3),
    rename: const {'1,499.00': '250.00', '634533344455': '634533399999'},
  );
  await tester.runAsync(() => engine.ingest([known(), other]));
  await mountToday(tester, const TodayPage(), engine: engine, scroll: false);
  writes.armed = true;
  return (engine, writes);
}

void main() {
  final looksRight = find.byKey(const ValueKey('today-looks-right'));

  shellTest('a second tap on Looks right leaves Undo whole', (tester) async {
    final (engine, writes) = await _openTwoSorted(tester);
    expect(await todayOf(tester, engine), hasLength(2));
    await _tap(tester, looksRight);
    // The first tap is still writing.
    await _tap(tester, looksRight);
    // A second tap that got through would finish after the first.
    for (final gate in writes.gates.values) {
      gate.complete();
      await settleReal(tester);
    }
    expect(await todayOf(tester, engine), isEmpty);
    await _tap(tester, find.text('Undo'));
    expect(await todayOf(tester, engine), hasLength(2));
  });

  shellTest('Looks right that cannot be saved says so', (tester) async {
    final (_, writes) = await _openTwoSorted(tester);
    writes.fail = true;
    await _tap(tester, looksRight);
    expect(find.text('Could not save that. Try again.'), findsOneWidget);
    // The button works again.
    writes.armed = false;
    await _tap(tester, looksRight);
    expect(find.text('All caught up for today'), findsOneWidget);
  });

  shellTest('unsorted payments are asked, with the day and its payments', (
    tester,
  ) async {
    await _open(tester, [guessed(), noGuess(hour: 6)]);
    expect(find.text('Thu 10 December'), findsNothing);
    expect(find.byKey(const ValueKey('today-total')), findsOneWidget);
    expect(find.text('2 payments'), findsOneWidget);
    // Each payment once: an open one is its question, not a row as well.
    expect(find.byType(TransactionRow), findsNothing);
    expect(find.textContaining('RAJU STORE'), findsOneWidget);
    expect(find.textContaining('MOHAN'), findsOneWidget);
    expect(_starting('yes-'), findsOneWidget);
    expect(_starting('pick-'), findsOneWidget);
    expect(find.byKey(const ValueKey('today-looks-right')), findsNothing);
  });

  shellTest('the tapped payment is asked first', (tester) async {
    final engine = await openEngine(
      tester,
      messages: [guessed(), noGuess(hour: 6)],
    );
    final open = await todayOf(tester, engine);
    await mountToday(
      tester,
      TodayPage(startId: open.last.entry.id),
      engine: engine,
      scroll: false,
    );
    expect(
      tester
          .getTopLeft(find.byKey(ValueKey('today-ask-${open.last.entry.id}')))
          .dy,
      lessThan(
        tester
            .getTopLeft(
              find.byKey(ValueKey('today-ask-${open.first.entry.id}')),
            )
            .dy,
      ),
    );
  });

  shellTest('loading during the first read', (tester) async {
    await mountToday(
      tester,
      const TodayPage(),
      firstRead: true,
      scroll: false,
      settle: false,
    );
    await tester.pump();
    expect(find.byType(LoadingState), findsOneWidget);
  });

  shellTest('Yes on a guess sorts it; Undo asks again', (tester) async {
    final engine = await _open(tester, [guessed()]);
    await _tap(tester, _starting('yes-'));
    expect(await todayOf(tester, engine), isEmpty);
    expect(find.text('All caught up for today'), findsOneWidget);
    expect(
      find.text('1 payment dealt with today. New payments show up here.'),
      findsOneWidget,
    );
    await _tap(tester, find.text('Undo'));
    expect(_starting('yes-'), findsOneWidget);
  });

  shellTest('Looks right marks the sorted payments, with Undo', (tester) async {
    final engine = await _open(tester, [known()]);
    await _tap(tester, find.byKey(const ValueKey('today-looks-right')));
    expect(await todayOf(tester, engine), isEmpty);
    expect(find.text('All caught up for today'), findsOneWidget);
    await _tap(tester, find.text('Undo'));
    expect(await todayOf(tester, engine), hasLength(1));
    expect(find.byKey(const ValueKey('today-looks-right')), findsOneWidget);
  });

  shellTest('Later snoozes the payment and moves it to the end', (
    tester,
  ) async {
    final engine = await _open(tester, [guessed(), noGuess(hour: 4)]);
    final first = (await todayOf(tester, engine)).first.entry.id;
    await _tap(tester, find.byKey(ValueKey('later-$first')));
    final after = await todayOf(tester, engine);
    expect(after, hasLength(2));
    expect(after.last.entry.id, first);
    expect(after.last.question.snoozed, isTrue);
    final other = after.first.entry.id;
    expect(
      tester.getTopLeft(find.byKey(ValueKey('today-ask-$other'))).dy,
      lessThan(tester.getTopLeft(find.byKey(ValueKey('today-ask-$first'))).dy),
    );
  });

  shellTest('a payment handled elsewhere is not asked any more', (
    tester,
  ) async {
    final engine = await _open(tester, [guessed(), noGuess(hour: 4)]);
    final id = (await todayOf(tester, engine)).first.entry.id;
    await tester.runAsync(() => engine.markHandled(id, HandledHow.split));
    await settleReal(tester);
    expect(find.byKey(ValueKey('today-ask-$id')), findsNothing);
    expect(_starting('today-ask-'), findsOneWidget);
  });

  shellTest('Change, then a category, sorts just this payment', (tester) async {
    final engine = await _open(tester, [noGuess()]);
    final id = (await todayOf(tester, engine)).single.entry.id;
    await _tap(tester, _starting('pick-'));
    await _tap(tester, find.byKey(const ValueKey('cat-scope')));
    await pickJust(tester, 'food');
    await settleReal(tester);
    final entries = (await tester.runAsync(() => engine.watchLedger().first))!;
    expect(entries.firstWhere((e) => e.id == id).pick, 'food');
  });

  shellTest('Split opens the split drawer with the payment', (tester) async {
    final engine = await _open(tester, [guessed()]);
    final id = (await todayOf(tester, engine)).single.entry.id;
    await _tap(tester, _starting('split-'));
    expect(tester.widget<SplitForm>(find.byType(SplitForm)).args.txnId, id);
  });

  shellTest('nothing today shows the done state', (tester) async {
    await _open(tester, const []);
    expect(find.text('All caught up for today'), findsOneWidget);
    expect(find.byKey(const ValueKey('today-calendar')), findsOneWidget);
  });

  shellTest('a failed read shows Retry, which reads again', (tester) async {
    var reads = 0;
    await mountToday(
      tester,
      const TodayPage(),
      engine: await openEngine(tester),
      scroll: false,
      overrides: [
        todayPaymentsProvider.overrideWith((ref) {
          reads++;
          return Stream<List<TodayPayment>>.error(StateError('x'));
        }),
      ],
    );
    expect(find.byType(ErrorState), findsOneWidget);
    await _tap(tester, find.byType(FincyButton));
    expect(reads, 2);
  });

  for (final dark in [true, false]) {
    shellTest('fits 320 dp at 200% text (dark $dark)', (tester) async {
      await _open(
        tester,
        [guessed(), known(hour: 6)],
        size: const Size(320, 640),
        textScale: 2,
        dark: dark,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
