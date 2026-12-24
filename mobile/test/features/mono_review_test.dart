import 'package:fincy/app/mask_amounts.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/features/home/ask_stack.dart';
import 'package:fincy/features/sorting/sorting_providers.dart';
import 'package:fincy/features/today/today_page.dart';
import 'package:fincy/widgets/poster_text.dart';
import 'package:fincy/widgets/section_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart';
import '../support/questions.dart';
import '../support/shell_harness.dart';
import 'today/today_harness.dart';

class _Hidden extends MaskAmountsNotifier {
  @override
  bool build() => true;
}

void main() {
  shellTest('hidden amounts: the Today card gives away neither the total nor '
      'the ratio', (tester) async {
    final handle = tester.ensureSemantics();
    final engine = await openEngine(tester, messages: [guessed(), noGuess()]);
    await mountToday(
      tester,
      const TodayPage(),
      engine: engine,
      overrides: [maskAmountsProvider.overrideWith(_Hidden.new)],
      scroll: false,
    );
    final total = find.byKey(const ValueKey('today-total'));
    expect(total, findsOneWidget);
    expect(find.textContaining('370'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('370')), findsNothing);
    expect(find.textContaining('usual'), findsNothing);
    handle.dispose();
  });

  for (final width in [320.0, 390.0]) {
    shellTest('the asking card keeps every action on screen with a long payee '
        'at $width', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(
        tester,
        engine,
        size: Size(width, 844),
        reducedMotion: true,
        overrides: [
          categoryQuestionsProvider.overrideWith(
            (ref) => Stream.value([
              question(
                key: 'long',
                guess: 'entertainment',
                rulePattern: 'long',
                counterparty:
                    'Sri Venkateswara Super Speciality Provision Stores',
              ),
            ]),
          ),
        ],
      );
      await settleReal(tester);
      expect(tester.takeException(), isNull);
      final card = tester.getRect(find.byType(HomeAskStack));
      for (final prefix in ['yes-', 'change-', 'split-']) {
        final button = find.byWidgetPredicate(
          (w) => switch (w.key) {
            ValueKey<String>(:final value) => value.startsWith(prefix),
            _ => false,
          },
        );
        if (button.evaluate().isEmpty) continue;
        final rect = tester.getRect(button.first);
        expect(rect.right, lessThanOrEqualTo(card.right), reason: prefix);
        expect(rect.bottom, lessThanOrEqualTo(card.bottom), reason: prefix);
      }
    });
  }

  testWidgets('a poster title stops growing and never splits a word', (
    tester,
  ) async {
    await pumpFincy(
      tester,
      const Center(
        child: SizedBox(
          width: 120,
          child: PosterText('Unsubscriptions', style: TextStyle(fontSize: 40)),
        ),
      ),
      textScale: 2,
    );
    expect(tester.takeException(), isNull);
    expect(
      tester.getSize(find.byType(PosterText)).width,
      lessThanOrEqualTo(120),
    );
    // One line: shrunk to fit, not broken.
    expect(tester.getSize(find.byType(PosterText)).height, lessThan(80));
  });

  testWidgets('a section header stacks at large text', (tester) async {
    await pumpFincy(
      tester,
      const SectionHeader(title: 'Today', total: '₹1,234'),
      textScale: 2,
    );
    expect(tester.takeException(), isNull);
    expect(
      tester.getTopLeft(find.text('₹1,234')).dy,
      greaterThan(tester.getTopLeft(find.text('Today')).dy),
    );
  });

  Finder starting(String prefix) => find.byWidgetPredicate(
    (w) => switch (w.key) {
      ValueKey<String>(:final value) => value.startsWith(prefix),
      _ => false,
    },
  );

  shellTest('hidden amounts: the sheet opened from Today hides them too', (
    tester,
  ) async {
    final engine = await openEngine(tester, messages: [noGuess()]);
    await mountToday(
      tester,
      const TodayPage(),
      engine: engine,
      overrides: [maskAmountsProvider.overrideWith(_Hidden.new)],
      scroll: false,
    );
    await tester.tap(starting('pick-'));
    await settleReal(tester);
    expect(find.textContaining('MOHAN'), findsWidgets);
    expect(find.textContaining('120'), findsNothing);
  });

  shellTest('Just paid follows Hide amounts: rows, peek and sheet', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    await pumpApp(
      tester,
      engine,
      initialLocation: Routes.justPaid,
      reducedMotion: true,
      overrides: [
        maskAmountsProvider.overrideWith(_Hidden.new),
        categoryQuestionsProvider.overrideWith(
          (ref) => Stream.value([
            question(
              key: 'one',
              guess: null,
              rulePattern: 'one',
              counterparty: 'Payee One',
            ),
          ]),
        ),
      ],
    );
    await settleReal(tester);
    expect(find.text(maskedAmount), findsOneWidget);
    // A tap off the header and the buttons peeks, for a moment.
    await tester.tap(find.text('What was it?'));
    await tester.pump();
    expect(find.text(maskedAmount), findsNothing);
    await tester.pump(peekDuration);
    expect(find.text(maskedAmount), findsOneWidget);
    await tester.tap(starting('pick-'));
    await settleReal(tester);
    expect(find.textContaining(maskedAmount), findsNWidgets(2));
    expect(find.textContaining(RegExp(r'₹[0-9]')), findsNothing);
  });
}
