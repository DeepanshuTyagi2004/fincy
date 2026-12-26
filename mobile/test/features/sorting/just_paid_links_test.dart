import 'package:fincy/features/add/add_expense_page.dart';
import 'package:fincy/features/balance/balance_checks_page.dart';
import 'package:fincy/features/balance/balance_gaps.dart';
import 'package:fincy/features/linked/linked_group_page.dart';
import 'package:fincy/features/linked/linked_providers.dart';
import 'package:fincy/features/sorting/sorting_providers.dart';
import 'package:fincy/features/splits/split_form.dart';
import 'package:fincy/features/transaction/transaction_page.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../../support/pick_just.dart';
import '../../support/questions.dart';
import '../../support/shell_harness.dart';

const _tall = Size(390, 2400);

final _linkMessages = [
  fixtureSms('slice_upi_sent', receivedAt: DateTime.utc(2026, 12, 5, 6)),
  fixtureSms('icici_upi_credit', receivedAt: DateTime.utc(2026, 12, 5, 9)),
];

final _gap = BalanceGap(
  bank: 'Canara',
  accountLast4: '1234',
  amount: const Paise(48000),
  direction: Direction.debit,
  from: DateTime.utc(2026, 12, 3, 6),
  to: DateTime.utc(2026, 12, 4, 6),
  fromEventId: 1,
  toEventId: 2,
);

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
  await tester.tap(finder.first);
  await _settle(tester);
}

Finder _starting(String prefix) => find.byWidgetPredicate(
  (w) => switch (w.key) {
    ValueKey<String>(:final value) => value.startsWith(prefix),
    _ => false,
  },
);

Future<FincyEngine> _open(
  WidgetTester tester, {
  List<IncomingSms>? messages,
  List<Override> overrides = const [],
}) async {
  final engine = await openEngine(
    tester,
    messages: messages ?? unbrandedMessages,
  );
  await pumpApp(
    tester,
    engine,
    size: _tall,
    reducedMotion: true,
    initialLocation: '/just-paid',
    overrides: overrides,
  );
  await _settle(tester);
  return engine;
}

/// Only the linked payments are asked.
List<Override> _noQuestions() => [
  categoryQuestionsProvider.overrideWith((ref) => Stream.value(const [])),
  balanceGapsProvider.overrideWith((ref) => const []),
];

/// Only the balance card is asked.
List<Override> _onlyGap() => [
  categoryQuestionsProvider.overrideWith((ref) => Stream.value(const [])),
  linkSuggestionsProvider.overrideWith((ref) => Stream.value(const [])),
  balanceGapsProvider.overrideWith((ref) => [_gap]),
];

void main() {
  shellTest('a pick for just this payment sorts only it, and its row opens '
      'it', (tester) async {
    final engine = await _open(tester);
    final before = await tester.runAsync(() => engine.watchLedger().first);
    final change = _starting('change-');
    await _tap(tester, change.evaluate().isEmpty ? _starting('pick-') : change);
    await pickJust(tester, 'transport');
    await _settle(tester);
    final after = await tester.runAsync(() => engine.watchLedger().first);
    expect(
      after!.where((e) => e.category == 'transport'),
      hasLength(before!.where((e) => e.category == 'transport').length + 1),
    );
  });

  shellTest('an asked payment opens from its row', (tester) async {
    await _open(tester);
    await _tap(tester, find.textContaining(RegExp('STALL|STORE|SHOP')));
    expect(find.byType(TransactionPage), findsOneWidget);
  });

  shellTest('an answer for a payment that is gone leaves it asked', (
    tester,
  ) async {
    final gone = question(id: 999, rulePattern: null);
    await _open(
      tester,
      overrides: [
        categoryQuestionsProvider.overrideWith(
          (ref) => Stream.value([
            CategoryQuestion(
              key: gone.key,
              rulePattern: null,
              txnIds: const [1],
              shown: gone.shown,
              count: 1,
              totalPaise: gone.totalPaise,
              guess: gone.guess,
              guessReason: gone.guessReason,
              guessWord: gone.guessWord,
              likely: gone.likely,
              snoozed: false,
            ),
          ]),
        ),
      ],
    );
    await _tap(tester, _starting('yes-'));
    expect(_starting('yes-'), findsOneWidget);
  });

  shellTest('the answered list opens a payment', (tester) async {
    await _open(
      tester,
      messages: [
        fixtureSms(
          'hdfc_upi_sent',
          receivedAt: DateTime.utc(2026, 12, 6),
          rename: const {'SWIGGY': 'RAMESH STALL'},
        ),
      ],
    );
    final yes = _starting('yes-');
    if (yes.evaluate().isNotEmpty) {
      await _tap(tester, yes);
    } else {
      await _tap(tester, _starting('pick-'));
      await pickJust(tester, 'transport');
      await _settle(tester);
    }
    await _tap(tester, find.text('RAMESH STALL'));
    expect(find.byType(TransactionPage), findsOneWidget);
  });

  for (final (key, words) in [
    ('club-', 'Counted as one'),
    ('keep-', 'Kept separate'),
  ]) {
    shellTest('$key answers linked payments', (tester) async {
      final engine = await _open(
        tester,
        messages: _linkMessages,
        overrides: _noQuestions(),
      );
      await tester.tap(_starting(key).first);
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 200));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
      }
      expect(find.text(words), findsOneWidget);
      await _settle(tester);
      expect(
        await tester.runAsync(() => engine.watchLinkSuggestions().first),
        isEmpty,
      );
    });
  }

  shellTest('See them opens the linked group', (tester) async {
    await _open(tester, messages: _linkMessages, overrides: _noQuestions());
    await _tap(tester, _starting('see-'));
    expect(find.byType(LinkedGroupPage), findsOneWidget);
  });

  shellTest('a balance card says what was spent and opens the checks', (
    tester,
  ) async {
    await _open(tester, overrides: _onlyGap());
    expect(find.textContaining('₹480 went out'), findsOneWidget);
    await _tap(tester, find.text('Canara ••1234'));
    expect(find.byType(BalanceChecksPage), findsOneWidget);
  });

  shellTest('a balance card adds the payment', (tester) async {
    await _open(tester, overrides: _onlyGap());
    await _tap(tester, _starting('add-gap'));
    expect(find.byType(AddExpensePage), findsOneWidget);
  });

  shellTest('a balance card can be put away', (tester) async {
    final engine = await _open(tester, overrides: _onlyGap());
    await _tap(tester, _starting('not-now-'));
    expect(
      await tester.runAsync(
        () => engine.balanceGaps(now: DateTime.utc(2026, 12, 9, 6)),
      ),
      isEmpty,
    );
  });

  shellTest('Split on a row opens the split form', (tester) async {
    await _open(tester);
    await _tap(tester, _starting('split-'));
    expect(find.byType(SplitForm), findsOneWidget);
  });
}
