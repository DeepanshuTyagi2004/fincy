import 'dart:async';

import 'package:fincy/app/format.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/features/home/home_page.dart';
import 'package:fincy/features/balance/balance_gaps.dart';
import 'package:fincy/features/linked/linked_providers.dart';
import 'package:fincy/features/sorting/sorting_providers.dart';
import 'package:fincy/features/splits/split_form.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:fincy/widgets/states.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../../support/entries.dart';
import '../../support/profile_harness.dart';
import '../../support/questions.dart';
import '../../support/shell_harness.dart';
import '../../support/pick_just.dart';

Finder _text(String t) => find.text(t, findRichText: true);

CategoryQuestion _q(
  int n, {
  String? guess = 'food',
  String? rulePattern,
  int count = 1,
}) => question(
  count: count,
  key: 'payee$n',
  rulePattern: rulePattern ?? 'payee$n',
  guess: guess,
  counterparty: 'Payee$n',
  id: n,
);

/// Opens `/just-paid` on a real engine, with the questions fed by [stream].
Future<FincyEngine> _open(
  WidgetTester tester,
  StreamController<List<CategoryQuestion>> stream, {
  double textScale = 1,
  bool dark = true,
  Size size = const Size(390, 844),
  String location = '/just-paid',
  bool settle = true,
  bool reducedMotion = false,
  List<Override> overrides = const [],
}) async {
  final engine = await openEngine(tester);
  await pumpApp(
    tester,
    engine,
    reducedMotion: reducedMotion,
    initialLocation: location,
    settle: settle,
    textScale: textScale,
    dark: dark,
    size: size,
    overrides: [
      categoryQuestionsProvider.overrideWith((ref) => stream.stream),
      ...overrides,
    ],
  );
  if (settle) await settleReal(tester);
  return engine;
}

StreamController<List<CategoryQuestion>> _feed(List<CategoryQuestion> qs) {
  final c = StreamController<List<CategoryQuestion>>();
  c.add(qs);
  addTearDown(c.close);
  return c;
}

Finder _key(String k) => find.byKey(ValueKey(k));

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await settleReal(tester);
}

Finder _row(int n) => _key('ask-row-payee$n');

final _field = find.byKey(const ValueKey('list-search'));
final _none = find.byKey(const ValueKey('list-search-none'));

void main() {
  shellTest('the title, the count left and one row per question', (
    tester,
  ) async {
    await _open(tester, _feed([_q(1), _q(2), _q(3)]));
    expect(_text('Just paid'), findsOneWidget);
    expect(_text('3 left'), findsOneWidget);
    for (var n = 1; n <= 3; n++) {
      expect(_row(n), findsOneWidget);
    }
    expect(_text('Food?'), findsNWidgets(3));
  });

  shellTest('loading, then an error with Retry', (tester) async {
    final feed = StreamController<List<CategoryQuestion>>();
    addTearDown(feed.close);
    await _open(tester, feed, settle: false);
    expect(find.byType(LoadingState), findsOneWidget);
    feed.addError(StateError('boom'));
    await settleReal(tester);
    expect(find.byType(ErrorState), findsOneWidget);
    await tester.tap(find.byType(FincyButton));
    await settleReal(tester);
  });

  shellTest('the list keeps its order and takes no new payment question', (
    tester,
  ) async {
    final feed = _feed([_q(1), _q(2)]);
    await _open(tester, feed);
    feed.add([_q(9), _q(2), _q(1)]);
    await settleReal(tester);
    expect(_text('2 left'), findsOneWidget);
    expect(_row(9), findsNothing);
    expect(
      tester.getTopLeft(_row(1)).dy,
      lessThan(tester.getTopLeft(_row(2)).dy),
    );
  });

  shellTest('Later moves a question to the end', (tester) async {
    await _open(tester, _feed([_q(1), _q(2)]));
    await _tap(tester, _key('later-payee1'));
    expect(
      tester.getTopLeft(_row(2)).dy,
      lessThan(tester.getTopLeft(_row(1)).dy),
    );
    expect(_text('2 left'), findsOneWidget);
  });

  shellTest('Yes answers with the guess, says so, and Undo asks again', (
    tester,
  ) async {
    final engine = await _open(tester, _feed([_q(1), _q(2)]));
    await _tap(tester, _key('yes-payee1'));
    expect(
      _text('Payee1 is Food. Every Payee1 payment from now on.'),
      findsOneWidget,
    );
    expect(_row(1), findsNothing);
    expect(_text('1 left'), findsOneWidget);
    expect((await tester.runAsync(engine.rules))!.map((r) => r.pick), ['food']);
    await _tap(tester, _text('Undo'));
    expect(_row(1), findsOneWidget);
    expect(_text('2 left'), findsOneWidget);
    expect((await tester.runAsync(engine.rules))!, isEmpty);
  });

  shellTest('Change opens the categories and writes the pick', (tester) async {
    final engine = await _open(tester, _feed([_q(1), _q(2)]));
    await _tap(tester, _key('change-payee1'));
    await pickJust(tester, 'groceries');
    await settleReal(tester);
    expect((await tester.runAsync(engine.rules))!.map((r) => r.pick), [
      'groceries',
    ]);
    expect(_row(1), findsNothing);
  });

  shellTest('the sheet from here searches first and offers the guess', (
    tester,
  ) async {
    await _open(tester, _feed([_q(1)]));
    await _tap(tester, _key('change-payee1'));
    expect(_text('What was it?'), findsWidgets);
    expect(_text('Yes, food'), findsOneWidget);
    expect(_text('Or something else'), findsOneWidget);
    // Food has subcategories: its chip is there to open them under.
    expect(_key('cat-food'), findsOneWidget);
    expect(_key('sub-box-food'), findsOneWidget);
    await _tap(tester, _key('cat-split'));
    expect(find.byType(SplitForm), findsWidgets);
  });

  shellTest('closing the categories answers nothing', (tester) async {
    final engine = await _open(tester, _feed([_q(1)]));
    await _tap(tester, _key('change-payee1'));
    await tester.tapAt(const Offset(20, 20));
    await settleReal(tester);
    expect(_row(1), findsOneWidget);
    expect((await tester.runAsync(engine.rules))!, isEmpty);
  });

  shellTest('no guess offers a category to pick, never a yes', (tester) async {
    await _open(tester, _feed([_q(1, guess: null)]));
    expect(_text('What was it?'), findsOneWidget);
    expect(_key('pick-payee1'), findsOneWidget);
    expect(_key('yes-payee1'), findsNothing);
  });

  shellTest('Split opens the split page', (tester) async {
    await _open(tester, _feed([_q(1)]));
    await _tap(tester, _key('split-payee1'));
    expect(find.byType(SplitForm), findsWidgets);
  });

  shellTest('a key opens with that question first', (tester) async {
    await _open(
      tester,
      _feed([_q(1), _q(2), _q(3)]),
      location: '/just-paid?q=payee3',
    );
    expect(
      tester.getTopLeft(_row(3)).dy,
      lessThan(tester.getTopLeft(_row(1)).dy),
    );
    expect(_text('3 left'), findsOneWidget);
  });

  shellTest('all answered: what changed, and Back to Home', (tester) async {
    await _open(tester, _feed([_q(1, count: 3), _q(2, count: 2)]));
    await _tap(tester, _key('yes-payee1'));
    await _tap(tester, _key('yes-payee2'));
    expect(_text('All caught up'), findsOneWidget);
    // Payments, not rows.
    expect(
      _text(
        '5 payments sorted. Fincy will sort new payments to these payees '
        'the same way.',
      ),
      findsOneWidget,
    );
    expect(_text('Payee1'), findsOneWidget);
    await _tap(tester, _text('Back to Home'));
    expect(find.byType(HomePage), findsOneWidget);
  });

  shellTest('no questions at open shows All caught up', (tester) async {
    await _open(tester, _feed(const []));
    expect(_text('All caught up'), findsOneWidget);
    expect(_text('Nothing left to sort.'), findsOneWidget);
  });

  shellTest('a question sorted elsewhere leaves the list', (tester) async {
    final feed = _feed([_q(1), _q(2)]);
    await _open(tester, feed);
    feed.add([_q(2)]);
    await settleReal(tester);
    expect(_row(1), findsNothing);
    expect(_text('1 left'), findsOneWidget);
  });

  shellTest('linked payments and balance gaps are listed too', (tester) async {
    final engine = await openEngine(tester);
    await pumpApp(
      tester,
      engine,
      initialLocation: '/just-paid',
      size: const Size(390, 1600),
      overrides: [
        categoryQuestionsProvider.overrideWith((ref) => Stream.value([_q(1)])),
        linkSuggestionsProvider.overrideWith(
          (ref) => Stream.value([
            LinkSuggestion(
              id: 9,
              counterparty: 'Ravi',
              members: [
                entry(id: 11, paise: 50000),
                entry(id: 12, paise: 20000),
              ],
              net: const Paise(70000),
              netDirection: Direction.debit,
            ),
          ]),
        ),
        balanceGapsProvider.overrideWith(
          (ref) => [
            BalanceGap(
              bank: 'Canara',
              accountLast4: '1234',
              amount: const Paise(48000),
              direction: Direction.credit,
              from: DateTime.utc(2026, 12, 3, 6),
              to: DateTime.utc(2026, 12, 4, 6),
              fromEventId: 1,
              toEventId: 2,
            ),
          ],
        ),
      ],
    );
    await settleReal(tester);
    expect(_text('3 left'), findsOneWidget);
    expect(_text('2 payments with Ravi'), findsOneWidget);
    expect(_text('₹480 came in without a message'), findsOneWidget);
    await _tap(tester, _key('later-link#9#2'));
    expect(
      tester.getTopLeft(_key('ask-row-gap#1#2')).dy,
      lessThan(tester.getTopLeft(_key('ask-row-link#9#2')).dy),
    );
  });

  for (final dark in [true, false]) {
    shellTest('fits 320 dp at 200% text (dark $dark)', (tester) async {
      await _open(
        tester,
        _feed([_q(1), _q(2, guess: null)]),
        size: const Size(320, 640),
        textScale: 2,
        dark: dark,
      );
      expect(tester.takeException(), isNull);
    });
  }

  group('a period (the month warning)', () {
    QuestionPeriod nov2026() => (
      fromUtc: istDayStartUtc(2026, 11, 1),
      toUtc: istDayStartUtc(2026, 12, 1),
    );

    /// `/just-paid` with the Home window showing [home] and Nov 2026 showing
    /// [inPeriod].
    Future<void> openPeriod(
      WidgetTester tester, {
      required List<CategoryQuestion> home,
      required List<CategoryQuestion> inPeriod,
      required String location,
    }) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: location,
        overrides: [
          categoryQuestionsProvider.overrideWith((ref) => Stream.value(home)),
          periodQuestionsProvider(
            nov2026(),
          ).overrideWith((ref) => Stream.value(inPeriod)),
        ],
      );
      await settleReal(tester);
    }

    shellTest("only that period's cards show, with its title", (tester) async {
      await openPeriod(
        tester,
        home: [_q(1)],
        inPeriod: [_q(7, count: 3), _q(8, count: 2)],
        location: Routes.justPaidIn(nov2026()),
      );
      expect(_text('Categorise Nov 2026'), findsOneWidget);
      // 2 rows; the uncategorised line counts their 3 + 2 payments.
      expect(_text('2 left'), findsOneWidget);
      expect(
        ProviderScope.containerOf(
          tester.element(find.byType(Scaffold).first),
        ).read(uncategorisedCountProvider(nov2026())).value,
        5,
      );
      expect(_row(7), findsOneWidget);
      expect(_row(1), findsNothing);
    });

    shellTest('a bad date opens the Home window, with no period title', (
      tester,
    ) async {
      await openPeriod(
        tester,
        home: [_q(1)],
        inPeriod: [_q(7)],
        location: '/just-paid?from=nope&to=2026-12-01',
      );
      expect(
        find.byKey(const ValueKey('just-paid-period-title')),
        findsNothing,
      );
      expect(_row(1), findsOneWidget);
    });

    shellTest('an answer reads the live question from the period', (
      tester,
    ) async {
      await openPeriod(
        tester,
        home: const [],
        inPeriod: [_q(7)],
        location: Routes.justPaidIn(nov2026()),
      );
      await _tap(tester, _key('yes-payee7'));
      expect(
        _text('Payee7 is Food. Every Payee7 payment from now on.'),
        findsOneWidget,
      );
    });

    shellTest('a failed read retries the period list', (tester) async {
      final engine = await openEngine(tester);
      var reads = 0;
      await pumpApp(
        tester,
        engine,
        initialLocation: Routes.justPaidIn(nov2026()),
        overrides: [
          periodQuestionsProvider(nov2026()).overrideWith((ref) {
            reads++;
            return reads == 1
                ? Stream<List<CategoryQuestion>>.error(StateError('x'))
                : Stream.value([_q(7)]);
          }),
        ],
      );
      await settleReal(tester);
      await tester.tap(find.byType(FincyButton));
      await settleReal(tester);
      expect(_row(7), findsOneWidget);
    });

    shellTest('a failed read of two months retries both', (tester) async {
      final sep2026 = (
        fromUtc: istDayStartUtc(2026, 9, 1),
        toUtc: istDayStartUtc(2026, 10, 1),
      );
      final engine = await openEngine(tester);
      var reads = 0;
      await pumpApp(
        tester,
        engine,
        initialLocation: Routes.justPaidIn(sep2026, nov2026()),
        overrides: [
          pairQuestionsProvider((
            period: sep2026,
            also: nov2026(),
          )).overrideWith((ref) {
            reads++;
            return reads == 1
                ? Stream<List<CategoryQuestion>>.error(StateError('x'))
                : Stream.value([_q(7)]);
          }),
        ],
      );
      await settleReal(tester);
      expect(reads, 1);
      await tester.tap(find.byType(FincyButton));
      await settleReal(tester);
      expect(_row(7), findsOneWidget);
    });
  });

  shellTest('under 8 questions, no search field', (tester) async {
    await _open(tester, _feed([for (var n = 1; n <= 7; n++) _q(n)]));
    expect(_field, findsNothing);
  });

  shellTest('from 8 questions a search narrows the rows, not the count', (
    tester,
  ) async {
    final gap = BalanceGap(
      bank: 'Canara',
      accountLast4: '9876',
      amount: const Paise(777700),
      direction: Direction.debit,
      from: DateTime.utc(2026, 12, 3, 6),
      to: DateTime.utc(2026, 12, 4, 6),
      fromEventId: 1,
      toEventId: 2,
    );
    final set = LinkSuggestion(
      id: 7,
      counterparty: 'Zubin',
      members: [_q(50).shown, _q(51).shown],
      net: const Paise(888800),
      netDirection: Direction.debit,
    );
    await _open(
      tester,
      _feed([for (var n = 1; n <= 8; n++) _q(n, count: n == 2 ? 3 : 1)]),
      size: const Size(390, 4000),
      overrides: [
        linkSuggestionsProvider.overrideWith((ref) => Stream.value([set])),
        balanceGapsProvider.overrideWith((ref) => [gap]),
      ],
    );
    await tester.enterText(_field, 'payee2 food');
    await settleReal(tester);
    expect(_row(2), findsOneWidget);
    expect(_row(3), findsNothing);
    expect(_text('10 left'), findsOneWidget);
    await tester.enterText(_field, '7,777');
    await settleReal(tester);
    expect(_row(2), findsNothing);
    expect(find.textContaining('9876'), findsWidgets);
    await tester.enterText(_field, 'zubin 8888');
    await settleReal(tester);
    expect(find.textContaining('Zubin'), findsWidgets);
    await tester.enterText(_field, 'zzzz');
    await settleReal(tester);
    expect(_none, findsOneWidget);
    expect(_text('10 left'), findsOneWidget);
  });
}
