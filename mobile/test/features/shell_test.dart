import 'package:fincy/app/theme/tokens.dart';
import 'package:fincy/features/add/add_expense_page.dart';
import 'package:fincy/features/budgets/budgets_page.dart';
import 'package:fincy/features/home/home_page.dart';
import 'package:fincy/features/insights/insights_page.dart';
import 'package:fincy/features/shell/chooser.dart';
import 'package:fincy/features/shell/fincy_nav_bar.dart';
import 'package:fincy/features/shell/not_found_page.dart';
import 'package:fincy/features/splits/new_split_page.dart';
import 'package:fincy/features/splits/splits_page.dart';
import 'package:fincy/features/transaction/transaction_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_fincy.dart' show smallPhone;
import '../support/shell_harness.dart';

Finder _tab(int i) => find.byKey(ValueKey('nav-tab-$i'));
final _plus = find.byKey(const ValueKey('nav-plus'));
final _scrim = find.byKey(const ValueKey('chooser-scrim'));
Finder _inChooser(String text) =>
    find.descendant(of: find.byType(Chooser), matching: find.text(text));

void main() {
  shellTest('starts on the Home tab', (tester) async {
    final engine = await openEngine(tester);
    await pumpApp(tester, engine);
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.byType(InsightsPage), findsNothing);
  });

  shellTest('each tab shows its screen', (tester) async {
    final engine = await openEngine(tester);
    await pumpApp(tester, engine);
    final pages = [
      (_tab(1), find.byType(InsightsPage)),
      (_tab(2), find.byType(BudgetsPage)),
      (_tab(3), find.byType(SplitsPage)),
      (_tab(0), find.byType(HomePage)),
    ];
    for (final (tab, page) in pages) {
      await tester.tap(tab);
      await tester.pumpAndSettle();
      expect(page, findsOneWidget);
    }
  });

  shellTest('tapping the current tab again keeps it', (tester) async {
    final engine = await openEngine(tester);
    await pumpApp(tester, engine);
    await tester.tap(_tab(0));
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);
  });

  shellTest('the indicator slides to the tapped tab', (tester) async {
    final engine = await openEngine(tester);
    await pumpApp(tester, engine);
    final indicator = find.byKey(const ValueKey('nav-indicator'));
    final before = tester.getCenter(indicator).dx;
    await tester.tap(_tab(3));
    await tester.pumpAndSettle();
    expect(tester.getCenter(indicator).dx, greaterThan(before));
    expect(tester.getCenter(indicator).dx, tester.getCenter(_tab(3)).dx);
  });

  shellTest('a tab switch fades through the old screen first', (tester) async {
    final engine = await openEngine(tester);
    await pumpApp(tester, engine);
    await tester.tap(_tab(1));
    await tester.pump(const Duration(milliseconds: 45));
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.byType(InsightsPage), findsNothing);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(InsightsPage), findsOneWidget);
    // Switching again mid-way starts from the screen on show.
    await tester.tap(_tab(2));
    await tester.pump(const Duration(milliseconds: 20));
    await tester.tap(_tab(3));
    await tester.pumpAndSettle();
    expect(find.byType(SplitsPage), findsOneWidget);
  });

  shellTest('reduced motion leaves nothing animating after a tab tap', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    await pumpApp(tester, engine, reducedMotion: true);
    await tester.tap(_tab(2));
    await tester.pump();
    expect(find.byType(BudgetsPage), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });

  group('chooser', () {
    shellTest('+ opens it with the three newest debits', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine);
      expect(find.byType(Chooser), findsNothing);
      await tester.tap(_plus);
      await tester.pumpAndSettle();
      expect(find.text('Split a recent payment'), findsOneWidget);
      expect(find.text('AMAZON PAY · ₹1,499'), findsOneWidget);
      expect(find.text('CHAI POINT · ₹120'), findsOneWidget);
      expect(find.text('SWIGGY · ₹250'), findsOneWidget);
      expect(find.textContaining('BIGBASKET'), findsNothing);
      expect(_inChooser('Split'), findsOneWidget);
      expect(_inChooser('Add expense'), findsOneWidget);
      // The whole card, its bottom row too, sits above the nav bar.
      expect(
        tester.getBottomLeft(find.byType(Chooser)).dy,
        lessThanOrEqualTo(
          tester.getTopLeft(find.byType(FincyNavBar)).dy + Space.s8,
        ),
      );
    });

    shellTest('+ turns into a close button and back', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(tester, engine);
      double turns() => tester
          .widget<RotationTransition>(
            find.descendant(
              of: _plus,
              matching: find.byType(RotationTransition),
            ),
          )
          .turns
          .value;
      expect(turns(), 0);
      await tester.tap(_plus);
      await tester.pumpAndSettle();
      expect(turns(), closeTo(.125, 1e-9));
      expect(find.bySemanticsLabel('Close'), findsOneWidget);
      await tester.tap(_plus);
      await tester.pumpAndSettle();
      expect(turns(), 0);
      expect(find.byType(Chooser), findsNothing);
      expect(find.bySemanticsLabel('New'), findsOneWidget);
    });

    shellTest('a chip opens the transaction route', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      final ledger = await tester.runAsync(() => engine.watchLedger().first);
      final newest = ledger!.firstWhere((e) => e.counterparty == 'AMAZON PAY');
      await pumpApp(tester, engine);
      await tester.tap(_plus);
      await tester.pumpAndSettle();
      await tester.tap(find.text('AMAZON PAY · ₹1,499'));
      await tester.pumpAndSettle();
      expect(find.byType(Chooser), findsNothing);
      expect(
        tester.widget<TransactionPage>(find.byType(TransactionPage)).id,
        newest.id,
      );
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byType(TransactionPage), findsNothing);
      expect(find.byType(HomePage), findsOneWidget);
    });

    shellTest('a deep link to a transaction goes home on back', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(tester, engine, initialLocation: '/txn/7');
      expect(find.byType(TransactionPage), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
    });

    shellTest('an unknown route shows a way home', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(tester, engine, initialLocation: '/nope');
      expect(find.byType(NotFoundPage), findsOneWidget);
      // The way home sits at the bottom, above the home indicator (34).
      expect(
        tester.getBottomLeft(find.text('Go home')).dy,
        greaterThan(844 - 34 - Space.s16 - Sizes.button),
      );
      await tester.tap(find.text('Go home'));
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
    });

    shellTest('the tabs behind the scrim are hidden from screen readers', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine);
      expect(
        find.semantics.byLabel(RegExp(r'Opens the calendar$')),
        findsOneWidget,
      );
      await tester.tap(_plus);
      await tester.pumpAndSettle();
      expect(
        find.semantics.byLabel(RegExp(r'Opens the calendar$')),
        findsNothing,
      );
      await tester.tap(_plus);
      await tester.pumpAndSettle();
      expect(
        find.semantics.byLabel(RegExp(r'Opens the calendar$')),
        findsOneWidget,
      );
      handle.dispose();
    });

    shellTest('a bad transaction id goes home', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(tester, engine, initialLocation: '/txn/abc');
      expect(find.byType(HomePage), findsOneWidget);
    });

    shellTest('Split opens the new-split screen', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine);
      await tester.tap(_plus);
      await tester.pumpAndSettle();
      await tester.tap(_inChooser('Split'));
      await tester.pumpAndSettle();
      expect(find.byType(Chooser), findsNothing);
      expect(find.byType(NewSplitPage), findsOneWidget);
    });

    shellTest('Add expense opens the Add expense screen', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(tester, engine);
      await tester.tap(_plus);
      await tester.pumpAndSettle();
      expect(find.text('Split a recent payment'), findsNothing);
      await tester.tap(find.text('Add expense'));
      await tester.pumpAndSettle();
      expect(find.byType(AddExpensePage), findsOneWidget);
    });

    shellTest('the scrim closes it', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine);
      await tester.tap(_plus);
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(195, 120));
      await tester.pumpAndSettle();
      expect(find.byType(Chooser), findsNothing);
      expect(_scrim, findsNothing);
    });

    shellTest('a tab tap closes it and switches', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine);
      await tester.tap(_plus);
      await tester.pumpAndSettle();
      await tester.tap(_tab(1));
      await tester.pumpAndSettle();
      expect(find.byType(Chooser), findsNothing);
      expect(find.byType(InsightsPage), findsOneWidget);
    });

    shellTest('the system back gesture closes it', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine);
      await tester.tap(_plus);
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(Chooser), findsNothing);
      expect(find.byType(HomePage), findsOneWidget);
    });

    shellTest('reduced motion opens and closes at once', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, reducedMotion: true);
      await tester.tap(_plus);
      await tester.pump();
      expect(find.byType(Chooser), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
      // The top of the scrim, clear of the card.
      await tester.tapAt(tester.getTopLeft(_scrim) + const Offset(20, 20));
      await tester.pump();
      expect(find.byType(Chooser), findsNothing);
    });
  });

  group('layout', () {
    for (final dark in [true, false]) {
      shellTest('320 x 568 at text scale 2.0, dark $dark', (tester) async {
        final engine = await openEngine(tester, messages: sampleMessages);
        await pumpApp(
          tester,
          engine,
          dark: dark,
          textScale: 2,
          size: smallPhone,
        );
        expect(tester.takeException(), isNull);
        await tester.tap(_plus);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Add expense'), findsOneWidget);
        await tester.tap(_tab(3));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(SplitsPage), findsOneWidget);
      });
    }

    shellTest('tap targets are at least 48 dp', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, size: smallPhone);
      for (final target in [_tab(0), _tab(1), _tab(2), _tab(3), _plus]) {
        final size = tester.getSize(target);
        expect(size.width, greaterThanOrEqualTo(48));
        expect(size.height, greaterThanOrEqualTo(48));
      }
    });
  });
}
