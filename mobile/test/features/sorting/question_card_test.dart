import 'package:fincy/app/categories.dart';
import 'package:fincy/app/category_order.dart';
import 'package:fincy/app/theme/fincy_theme.dart';
import 'package:fincy/l10n/gen/app_localizations.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/sorting/question_card.dart';
import 'package:fincy/features/sorting/question_parts.dart';
import 'package:fincy/features/transaction/txn_tile.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/entries.dart';
import '../../support/profile_harness.dart';
import '../../support/pump_fincy.dart' show smallPhone;
import '../../support/questions.dart';
import '../../support/shell_harness.dart';
import '../../support/pick_just.dart';

class _Log {
  final answers = <(String, bool)>[];
  final flips = <bool>[];
  final scopes = <bool>[];
}

/// Mounts a card that keeps its own flip and scope, like the Home section.
/// The scope sits above the app so sheets it opens can read providers.
Future<_Log> _mount(
  WidgetTester tester,
  CategoryQuestion q, {
  bool flipped = false,
  bool always = true,
  double textScale = 1,
  bool reducedMotion = false,
  Size size = const Size(390, 844),
  bool dark = true,
  DateTime? now,
  List<Override> overrides = const [],
}) async {
  final log = _Log();
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        nowProvider.overrideWithValue(now ?? DateTime.utc(2026, 12, 8, 17)),
        // Default order: the ranking's engine stream is not what these test.
        categoryRankProvider.overrideWith((ref) => Stream.value(const [])),
        ...overrides,
      ],
      child: MaterialApp(
        theme: FincyTheme.light(),
        darkTheme: FincyTheme.dark(),
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, app) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            disableAnimations: reducedMotion,
          ),
          child: app!,
        ),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return SizedBox(
                height: 420,
                child: QuestionCard(
                  question: q,
                  flipped: flipped,
                  onFlip: (v) => setState(() {
                    flipped = v;
                    log.flips.add(v);
                  }),
                  always: always,
                  onScope: (v) => setState(() {
                    always = v;
                    log.scopes.add(v);
                  }),
                  onAnswer: (c, a) => log.answers.add((c, a)),
                ),
              );
            },
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return log;
}

Finder _t(String s) => find.text(s);

void main() {
  setUp(CustomCategories.clear);
  tearDown(CustomCategories.clear);

  group('front one row', () {
    for (final w in [384.0, 360.0]) {
      for (final payee in [true, false]) {
        testWidgets('guess and both pills share a row at $w dp, payee $payee', (
          t,
        ) async {
          await _mount(
            t,
            payee
                ? question()
                : question(rulePattern: null, counterparty: null),
            size: Size(w, 800),
          );
          expect(t.takeException(), isNull);
          final guess = t.getRect(find.byType(GuessBlock));
          final change = t.getRect(find.byKey(const ValueKey('pill-change')));
          final yes = t.getRect(find.byKey(const ValueKey('pill-yes')));
          expect(change.center.dy, closeTo(guess.center.dy, 1));
          expect(yes.center.dy, closeTo(guess.center.dy, 1));
          expect(change.left, greaterThanOrEqualTo(guess.right));
          expect(yes.left, greaterThanOrEqualTo(change.right));
        });
      }
    }

    testWidgets('a long guess wraps in its column, no overflow', (t) async {
      await _mount(
        t,
        question(guess: 'personal_transfer'),
        size: const Size(360, 800),
      );
      expect(t.takeException(), isNull);
      expect(
        t.getRect(find.byKey(const ValueKey('pill-yes'))).center.dy,
        closeTo(t.getRect(find.byType(GuessBlock)).center.dy, 1),
      );
    });

    for (final c in <(double, double)>[(320, 1.4), (320, 1.0), (384, 1.3)]) {
      testWidgets('${c.$1} dp at ${c.$2}x text stacks: the guess keeps room', (
        t,
      ) async {
        await _mount(t, question(), size: Size(c.$1, 800), textScale: c.$2);
        expect(t.takeException(), isNull);
        final guess = t.getRect(find.byType(GuessBlock));
        final yes = t.getRect(find.byKey(const ValueKey('pill-yes')));
        expect(yes.top, greaterThanOrEqualTo(guess.bottom));
        expect(yes.right, greaterThan(guess.right - 40));
      });
    }

    testWidgets('384 dp at normal text keeps the one row', (t) async {
      await _mount(t, question(), size: const Size(384, 800));
      final guess = t.getRect(find.byType(GuessBlock));
      final yes = t.getRect(find.byKey(const ValueKey('pill-yes')));
      expect(yes.center.dy, closeTo(guess.center.dy, 1));
      expect(guess.width, greaterThanOrEqualTo(96));
    });

    testWidgets('big text stacks: guess above, pills below on the right', (
      t,
    ) async {
      await _mount(t, question(), size: const Size(320, 800), textScale: 2);
      expect(t.takeException(), isNull);
      final guess = t.getRect(find.byType(GuessBlock));
      final yes = t.getRect(find.byKey(const ValueKey('pill-yes')));
      expect(yes.top, greaterThanOrEqualTo(guess.bottom));
      expect(yes.right, greaterThan(guess.right - 40));
    });

    testWidgets('320 dp at 200% text: both faces fit', (t) async {
      await _mount(t, question(), size: const Size(320, 800), textScale: 2);
      expect(t.takeException(), isNull);
      await t.tap(_t('Change'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  });

  group('front', () {
    testWidgets('shows the payment, the guess and the pills', (t) async {
      await _mount(t, question());
      expect(find.byType(TxnTile), findsOneWidget);
      expect(t.getSize(find.byType(TxnTile)).height, 54);
      expect(_t('Swiggy'), findsOneWidget);
      expect(_t('HDFC · UPI · Today, 9:42 pm'), findsOneWidget);
      expect(_t('−₹486'), findsOneWidget);
      expect(_t("FINCY'S GUESS · NAME HAS “CAFE”"), findsOneWidget);
      expect(_t('Food?'), findsOneWidget);
      expect(_t('Change'), findsOneWidget);
      expect(_t('Yes'), findsOneWidget);
    });

    testWidgets('an older payment shows its date and the payment count', (
      t,
    ) async {
      await _mount(t, question(count: 3), now: DateTime.utc(2026, 12, 20));
      expect(
        _t('HDFC · UPI · 8 Dec 2026, 9:42 pm · 3 payments'),
        findsOneWidget,
      );
    });

    testWidgets('Yes answers with the guess and the scope', (t) async {
      final log = await _mount(t, question(), always: false);
      await t.tap(_t('Yes'));
      expect(log.answers, [('food', false)]);
    });

    testWidgets('no payee: Yes answers just this payment', (t) async {
      final log = await _mount(
        t,
        question(rulePattern: null, counterparty: null),
        always: true,
      );
      await t.tap(_t('Yes'));
      expect(log.answers, [('food', false)]);
    });

    testWidgets('no guess: Pick a category flips the card', (t) async {
      final log = await _mount(t, question(guess: null));
      expect(_t('No guess yet'.toUpperCase()), findsOneWidget);
      expect(_t('What was it?'), findsOneWidget);
      expect(_t('Yes'), findsNothing);
      await t.tap(_t('Pick a category'));
      await t.pumpAndSettle();
      expect(log.flips, [true]);
      expect(_t('What was Swiggy?'), findsOneWidget);
    });

    testWidgets('Change flips and the screen-reader action flips too', (
      t,
    ) async {
      final handle = t.ensureSemantics();
      final log = await _mount(t, question());
      await t.tap(_t('Change'));
      await t.pumpAndSettle();
      expect(log.flips, [true]);
      expect(_t('What was Swiggy?'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('the custom action flips', (t) async {
      final handle = t.ensureSemantics();
      final log = await _mount(t, question());
      final node = t.getSemantics(find.byType(QuestionCard));
      // The tap hint rides on a label-less override action: skip it.
      final action = node
          .getSemanticsData()
          .customSemanticsActionIds!
          .singleWhere(
            (i) => CustomSemanticsAction.getAction(i)!.label != null,
          );
      // ignore: invalid_use_of_protected_member
      SemanticsBinding.instance.performSemanticsAction(
        SemanticsActionEvent(
          type: SemanticsAction.customAction,
          nodeId: node.id,
          viewId: t.view.viewId,
          arguments: action,
        ),
      );
      await t.pumpAndSettle();
      expect(log.flips, [true]);
      handle.dispose();
    });
  });

  group('compact back', () {
    testWidgets('shows the question, search, chips and switch', (t) async {
      await _mount(t, question(), flipped: true);
      expect(_t('What was Swiggy?'), findsOneWidget);
      expect(find.textContaining('−₹486 · Today, 9:42 pm'), findsOneWidget);
      expect(_t('Search or create a category'), findsOneWidget);
      for (final c in ['food', 'groceries', 'shopping', 'transport']) {
        expect(find.byKey(ValueKey('back-chip-$c')), findsOneWidget);
      }
      expect(_t('New category'), findsOneWidget);
      expect(_t('More'), findsOneWidget);
      expect(_t('Use for every Swiggy payment'), findsOneWidget);
      expect(t.widget<Switch>(find.byType(Switch)).value, isTrue);
    });

    for (final scale in [1.0, 2.0]) {
      testWidgets('a subcategory match stays readable at 320 dp, text $scale', (
        t,
      ) async {
        await _mount(
          t,
          question(),
          flipped: true,
          textScale: scale,
          size: smallPhone,
        );
        await t.enterText(find.byKey(const ValueKey('back-search')), 'bike t');
        await t.pumpAndSettle();
        final label = find.text('Transport · Bike taxi');
        expect(
          t.renderObject<RenderParagraph>(label).didExceedMaxLines,
          isFalse,
        );
        expect(t.takeException(), isNull);
      });
    }

    testWidgets('the chip of the guess is the selected one', (t) async {
      final handle = t.ensureSemantics();
      await _mount(t, question(), flipped: true);
      expect(
        t.getSemantics(find.byKey(const ValueKey('back-chip-food'))),
        isSemantics(label: 'Food', isSelected: true, isButton: true),
      );
      expect(
        t.getSemantics(find.byKey(const ValueKey('back-chip-groceries'))),
        isNot(isSemantics(isSelected: true)),
      );
      handle.dispose();
    });

    testWidgets('a chip answers with the switch value', (t) async {
      final log = await _mount(t, question(), flipped: true, always: false);
      await t.tap(find.byKey(const ValueKey('back-chip-transport')));
      expect(log.answers, [('transport', false)]);
    });

    testWidgets('no payee: no switch, a chip answers just this', (t) async {
      final log = await _mount(
        t,
        question(rulePattern: null, counterparty: null),
        flipped: true,
      );
      expect(find.byType(Switch), findsNothing);
      await t.tap(find.byKey(const ValueKey('back-chip-groceries')));
      expect(log.answers, [('groceries', false)]);
    });

    testWidgets('no payee: More offers only Just this payment', (t) async {
      final log = await _mount(
        t,
        question(rulePattern: null, counterparty: null),
        flipped: true,
      );
      await t.tap(find.byKey(const ValueKey('back-more')));
      await t.pumpAndSettle();
      expect(_t('Just this payment'), findsNothing);
      expect(find.byKey(const ValueKey('cat-scope-0')), findsNothing);
      await pickJust(t, 'shopping');
      await t.pumpAndSettle();
      expect(log.answers, [('shopping', false)]);
    });

    testWidgets('the switch row toggles the scope', (t) async {
      final log = await _mount(t, question(), flipped: true);
      await t.tap(find.byKey(const ValueKey('back-scope')));
      await t.pumpAndSettle();
      expect(log.scopes, [false]);
      expect(t.widget<Switch>(find.byType(Switch)).value, isFalse);
    });

    testWidgets('the back button flips back and answers nothing', (t) async {
      final log = await _mount(t, question(), flipped: true);
      await t.tap(find.byKey(const ValueKey('back-button')));
      await t.pumpAndSettle();
      expect(log.flips, [false]);
      expect(log.answers, isEmpty);
      expect(_t('Food?'), findsOneWidget);
    });

    testWidgets('typing shows up to 3 matches and Create', (t) async {
      await _mount(t, question(), flipped: true);
      await t.enterText(find.byKey(const ValueKey('back-search')), 'o');
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('back-chip-food')), findsOneWidget);
      final chips = find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('back-chip-'),
      );
      expect(chips, findsNWidgets(3));
      expect(find.byKey(const ValueKey('back-create')), findsOneWidget);
      expect(_t('Create “o”'), findsOneWidget);
      expect(_t('More'), findsNothing);
    });

    testWidgets('an exact name offers no Create', (t) async {
      await _mount(t, question(), flipped: true);
      await t.enterText(find.byKey(const ValueKey('back-search')), 'food');
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('back-create')), findsNothing);
    });

    testWidgets('More opens the sheet; its pick answers and sets the scope', (
      t,
    ) async {
      final log = await _mount(t, question(), flipped: true);
      await t.tap(find.byKey(const ValueKey('back-more')));
      await t.pumpAndSettle();
      expect(_t('Choose a category'), findsOneWidget);
      await pickJust(t, 'shopping');
      await t.pumpAndSettle();
      expect(log.answers, [('shopping', true)]);
      expect(log.scopes, [true]);
    });

    testWidgets('the More pick answers only after the sheet has closed', (
      t,
    ) async {
      final log = await _mount(t, question(), flipped: true);
      await t.tap(find.byKey(const ValueKey('back-more')));
      await t.pumpAndSettle();
      await pickJust(t, 'shopping');
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(log.answers, isEmpty);
      await t.pumpAndSettle();
      expect(log.answers, [('shopping', true)]);
    });

    testWidgets('reduced motion: the More pick answers at once', (t) async {
      final log = await _mount(
        t,
        question(),
        flipped: true,
        reducedMotion: true,
      );
      await t.tap(find.byKey(const ValueKey('back-more')));
      await t.pumpAndSettle();
      await pickJust(t, 'shopping');
      await t.pump();
      await t.pump(const Duration(milliseconds: 1));
      expect(log.answers, [('shopping', true)]);
    });

    shellTest('a made category answers only after its sheet has closed', (
      t,
    ) async {
      final engine = await openEngine(t, messages: sampleMessages);
      final log = await _mount(
        t,
        question(),
        flipped: true,
        overrides: [engineProvider.overrideWithValue(engine)],
      );
      await t.tap(find.byKey(const ValueKey('back-new')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const ValueKey('category-name')), 'Gym');
      final save = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text('Save'),
      );
      await t.ensureVisible(save);
      await t.pump();
      await t.tap(save);
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      expect(log.answers, isEmpty);
      await settleReal(t);
      expect(log.answers.single.$1, startsWith('custom:'));
    });

    testWidgets('More dismissed answers nothing', (t) async {
      final log = await _mount(t, question(), flipped: true);
      await t.tap(find.byKey(const ValueKey('back-more')));
      await t.pumpAndSettle();
      await t.tapAt(const Offset(10, 10));
      await t.pumpAndSettle();
      expect(log.answers, isEmpty);
    });

    shellTest('New category and Create answer with the made category', (
      t,
    ) async {
      final engine = await openEngine(t, messages: sampleMessages);
      final log = await _mount(
        t,
        question(),
        flipped: true,
        overrides: [engineProvider.overrideWithValue(engine)],
      );
      await t.tap(find.byKey(const ValueKey('back-new')));
      await t.pumpAndSettle();
      await t.enterText(
        find.byKey(const ValueKey('category-name')),
        'Gym time',
      );
      var save = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text('Save'),
      );
      await t.ensureVisible(save);
      await t.pump();
      await t.tap(save);
      await settleReal(t);
      expect(log.answers.single.$1, startsWith('custom:'));

      await t.enterText(find.byKey(const ValueKey('back-search')), 'zzz');
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('back-create')));
      await t.pumpAndSettle();
      expect(
        t
            .widget<TextField>(find.byKey(const ValueKey('category-name')))
            .controller!
            .text,
        'zzz',
      );
      // Dismiss the editor: nothing more is answered.
      await t.tapAt(const Offset(10, 10));
      await t.pumpAndSettle();
      expect(log.answers, hasLength(1));
    });
  });

  group('edge cases', () {
    for (final dark in [true, false]) {
      testWidgets('320 dp, 200% text, long payee, big numbers (dark: $dark)', (
        t,
      ) async {
        final q = CategoryQuestion(
          key: 'x',
          rulePattern: 'x',
          txnIds: const [1],
          shown: entry(
            counterparty: 'A very long payee name of forty characters',
            paise: 99999999900,
          ),
          count: 999,
          totalPaise: 99999999900,
          guess: 'food',
          guessReason: GuessReason.shopWord,
          guessWord: 'cafe',
          likely: const ['food', 'groceries', 'shopping', 'transport'],
          snoozed: false,
        );
        for (final flipped in [false, true]) {
          await _mount(
            t,
            q,
            flipped: flipped,
            textScale: 2,
            size: smallPhone,
            dark: dark,
          );
          expect(t.takeException(), isNull);
        }
      });
    }
  });
}
