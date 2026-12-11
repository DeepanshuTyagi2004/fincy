import 'dart:async';

import 'package:fincy/app/clock.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/sorting/answer_question.dart';
import 'package:fincy/features/transaction/entry_display.dart';
import 'package:fincy/features/sorting/sorting_providers.dart';
import 'package:fincy/l10n/gen/app_localizations.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/pump_fincy.dart';
import '../../support/shell_harness.dart';

late WidgetRef _ref;
late ScaffoldMessengerState _messenger;
late AppLocalizations _l10n;

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pumpAndSettle();
}

/// Mounts a probe that exposes the ref, the messenger and the questions.
Future<List<CategoryQuestion> Function()> _mount(
  WidgetTester tester,
  FincyEngine engine, {
  bool firstRead = false,
  Stream<bool>? settled,
}) async {
  List<CategoryQuestion> questions = const [];
  await pumpFincy(
    tester,
    ProviderScope(
      overrides: [
        engineProvider.overrideWithValue(engine),
        // The fixtures are dated early Dec 2026: pin the Just paid window.
        clockSourceProvider.overrideWithValue(
          () => DateTime.utc(2026, 12, 10, 6),
        ),
        if (settled == null)
          settledProvider.overrideWithValue(const AsyncData(true))
        else
          settledProvider.overrideWith((ref) => settled),
        firstReadProvider.overrideWithValue(firstRead),
      ],
      child: Scaffold(
        body: Consumer(
          builder: (context, ref, _) {
            _ref = ref;
            _messenger = ScaffoldMessenger.of(context);
            _l10n = AppLocalizations.of(context);
            questions = ref.watch(categoryQuestionsProvider).value ?? const [];
            return Text('${questions.length} questions');
          },
        ),
      ),
    ),
  );
  await _settle(tester);
  return () => questions;
}

/// Starts [f] in the test zone (so the snack it shows lives there), lets the
/// engine finish in real time, then settles the frames.
Future<void> _run(WidgetTester tester, Future<void> Function() f) async {
  final done = f();
  await _settle(tester);
  await done;
}

Finder _text(String t) => find.text(t, findRichText: true);

void main() {
  shellTest('always writes a rule and the snack says every payment', (
    tester,
  ) async {
    final engine = await openEngine(tester, messages: unbrandedMessages);
    final questions = await _mount(tester, engine);
    final q = questions().first;
    expect(q.rulePattern, isNotNull);
    final payee = q.shown.payeeLabelText(_l10n);
    final others = questions().length - 1;
    await _run(
      tester,
      () => answerQuestion(_ref, _messenger, q, 'groceries', always: true),
    );
    expect(
      _text('$payee is Groceries. Every $payee payment from now on.'),
      findsOneWidget,
    );
    expect(_text('Undo'), findsOneWidget);
    expect(questions(), hasLength(others));
  });

  shellTest('just this writes setCategory', (tester) async {
    final engine = await openEngine(tester, messages: unbrandedMessages);
    final questions = await _mount(tester, engine);
    final q = questions().first;
    final payee = q.shown.payeeLabelText(_l10n);
    final others = questions().length - 1;
    await _run(
      tester,
      () => answerQuestion(_ref, _messenger, q, 'food', always: false),
    );
    expect(_text('This $payee payment is Food.'), findsOneWidget);
    expect(questions(), hasLength(others));
  });

  shellTest('no rulePattern forces just this', (tester) async {
    final engine = await openEngine(tester, messages: unbrandedMessages);
    final questions = await _mount(tester, engine);
    final before = questions().length;
    final q = questions().first;
    final noPattern = CategoryQuestion(
      key: q.key,
      rulePattern: null,
      txnIds: q.txnIds,
      shown: q.shown,
      count: q.count,
      totalPaise: q.totalPaise,
      guess: q.guess,
      guessReason: q.guessReason,
      guessWord: q.guessWord,
      likely: q.likely,
      snoozed: q.snoozed,
    );
    final payee = q.shown.payeeLabelText(_l10n);
    await _run(
      tester,
      () => answerQuestion(_ref, _messenger, noPattern, 'food', always: true),
    );
    expect(_text('This $payee payment is Food.'), findsOneWidget);
    expect(await tester.runAsync(engine.rules), isEmpty);
    expect(questions(), hasLength(before - 1));
  });

  shellTest('Undo of always restores the question in its ordered place', (
    tester,
  ) async {
    final engine = await openEngine(tester, messages: unbrandedMessages);
    final questions = await _mount(tester, engine);
    final before = [for (final q in questions()) q.key];
    expect(before.length, greaterThan(1));
    final q = questions()[1];
    await _run(
      tester,
      () => answerQuestion(_ref, _messenger, q, 'groceries', always: true),
    );
    expect([for (final q in questions()) q.key], isNot(contains(q.key)));
    await tester.tap(_text('Undo'));
    await _settle(tester);
    expect([for (final q in questions()) q.key], before);
  });

  shellTest('Undo of just this restores that payment', (tester) async {
    final engine = await openEngine(tester, messages: unbrandedMessages);
    final questions = await _mount(tester, engine);
    final before = [for (final q in questions()) q.key];
    final q = questions().first;
    await _run(
      tester,
      () => answerQuestion(_ref, _messenger, q, 'food', always: false),
    );
    expect(questions(), hasLength(before.length - 1));
    await tester.tap(_text('Undo'));
    await _settle(tester);
    expect([for (final q in questions()) q.key], before);
    expect(questions().first.shown.id, q.shown.id);
  });

  shellTest('provider empty during first read', (tester) async {
    final engine = await openEngine(tester, messages: unbrandedMessages);
    final questions = await _mount(tester, engine, firstRead: true);
    expect(questions(), isEmpty);
  });

  shellTest('a change during a read shows at the settle', (tester) async {
    final engine = await openEngine(tester, messages: unbrandedMessages);
    final settled = StreamController<bool>()..add(true);
    addTearDown(() => unawaited(settled.close()));
    final questions = await _mount(tester, engine, settled: settled.stream);
    final keys = [for (final q in questions()) q.key];
    expect(keys.length, greaterThan(1));
    settled.add(false);
    await _settle(tester);
    await _run(tester, () => snoozeQuestion(_ref, questions().first));
    expect([for (final q in questions()) q.key], keys);
    settled.add(true);
    await _settle(tester);
    expect(questions().last.key, keys.first);
    // Still live after the rebuild: the next snooze shows too.
    await _run(tester, () => snoozeQuestion(_ref, questions().first));
    expect(questions().last.key, keys[1]);
  });

  shellTest('snooze moves to the back', (tester) async {
    final engine = await openEngine(tester, messages: unbrandedMessages);
    final questions = await _mount(tester, engine);
    final keys = [for (final q in questions()) q.key];
    expect(keys.length, greaterThan(1));
    await _run(tester, () => snoozeQuestion(_ref, questions().first));
    expect(questions().last.key, keys.first);
    expect(questions().first.key, keys[1]);
  });

  shellTest('guessWhy names the word, the person, or nothing', (tester) async {
    final engine = await openEngine(tester, messages: unbrandedMessages);
    final questions = await _mount(tester, engine);
    final q = questions().first;
    CategoryQuestion with_(GuessReason r, String? word) => CategoryQuestion(
      key: q.key,
      rulePattern: q.rulePattern,
      txnIds: q.txnIds,
      shown: q.shown,
      count: q.count,
      totalPaise: q.totalPaise,
      guess: q.guess,
      guessReason: r,
      guessWord: word,
      likely: q.likely,
      snoozed: q.snoozed,
    );
    expect(
      guessWhy(_l10n, with_(GuessReason.shopWord, 'stall')),
      'Name has “stall”',
    );
    expect(guessWhy(_l10n, with_(GuessReason.shopWord, null)), 'Name has “”');
    expect(
      guessWhy(_l10n, with_(GuessReason.person, null)),
      'Looks like a person',
    );
    expect(guessWhy(_l10n, with_(GuessReason.none, null)), '');
    expect(
      guessWhy(_l10n, with_(GuessReason.company, null)),
      'Looks like a company',
    );
  });
}
