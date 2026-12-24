import 'package:fincy/app/import_controller.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/add/add_expense_page.dart';
import 'package:fincy/features/insights/insights_page.dart';
import 'package:fincy/features/shell/chooser.dart';
import 'package:fincy/features/profile/list_pages.dart';
import 'package:fincy/features/splits/pending_people.dart';
import 'package:fincy/features/splits/splits_models.dart';
import 'package:fincy/features/splits/splits_overview.dart';
import 'package:fincy/features/splits/splits_repository.dart';
import 'package:fincy/features/statement/statement_import_page.dart';
import 'package:fincy/features/today/today_page.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/entries.dart';
import '../support/shell_harness.dart';

const _tall = Size(390, 2400);

class _Running extends ImportController {
  @override
  ImportStatus build() => const ImportRunning(
    ImportProgress(
      scanned: 40,
      admitted: 3,
      parsed: 3,
      duplicates: 0,
      rejected: 0,
      unknown: 0,
      nonFinancial: 0,
      done: false,
    ),
  );
}

void main() {
  shellTest('Review beside today opens the Today deck', (tester) async {
    final engine = await openEngine(
      tester,
      messages: [
        fixtureSms(
          'hdfc_upi_sent',
          receivedAt: DateTime.utc(2026, 12, 9, 5),
          rename: const {'SWIGGY': 'RAJU STORE'},
        ),
      ],
    );
    await pumpApp(tester, engine, size: _tall);
    await tester.tap(find.text('Review').last);
    await tester.pumpAndSettle();
    expect(find.byType(TodayPage), findsOneWidget);
  });

  shellTest('the empty Home offers the statement import', (tester) async {
    final engine = await openEngine(tester);
    await pumpApp(tester, engine);
    await tester.tap(find.byKey(const ValueKey('empty-import')));
    await tester.pumpAndSettle();
    expect(find.byType(StatementImportPage), findsOneWidget);
  });

  shellTest('Get help on a failed Home opens Help', (tester) async {
    final engine = await openEngine(tester);
    await pumpApp(
      tester,
      engine,
      overrides: [
        ledgerProvider.overrideWith(
          (ref) => Stream<List<LedgerEntry>>.error(StateError('boom')),
        ),
      ],
    );
    await tester.tap(find.text('Get help'));
    await tester.pumpAndSettle();
    expect(find.byType(HelpPage), findsOneWidget);
  });

  shellTest('the first read says how many messages it has read', (
    tester,
  ) async {
    final engine = await openEngine(tester, messages: sampleMessages);
    await pumpApp(
      tester,
      engine,
      settle: false,
      overrides: [
        firstReadProvider.overrideWithValue(true),
        importControllerProvider.overrideWith(_Running.new),
      ],
    );
    expect(find.text('40 messages read'), findsOneWidget);
  });

  shellTest('a screen reader opens the splits overview from Owed to you', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final engine = await openEngine(tester);
    await pumpApp(
      tester,
      engine,
      reducedMotion: true,
      overrides: [
        ledgerOf([entry()]),
        balanceSummaryProvider.overrideWith(
          (ref, month) async => const BalanceSummary(
            owedToYou: 5000,
            youOwe: 0,
            lentThisMonth: 0,
            borrowedThisMonth: 0,
          ),
        ),
        pendingPeopleProvider.overrideWith(_NoPending.new),
      ],
    );
    tester.semantics.performAction(
      find.semantics.byLabel(RegExp('^Owed to you')),
      SemanticsAction.tap,
    );
    await tester.pumpAndSettle();
    expect(find.byType(SplitsOverviewPage), findsOneWidget);
    semantics.dispose();
  });

  for (final (words, screen) in [
    ('Add money received', AddExpensePage),
    ('Import a statement', StatementImportPage),
  ]) {
    shellTest('the + button offers $words', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(tester, engine, reducedMotion: true);
      await tester.tap(find.byKey(const ValueKey('nav-plus')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(of: find.byType(Chooser), matching: find.text(words)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(screen), findsOneWidget);
    });
  }

  shellTest('a screen reader switches tabs', (tester) async {
    final semantics = tester.ensureSemantics();
    final engine = await openEngine(tester);
    await pumpApp(tester, engine, reducedMotion: true);
    tester.semantics.performAction(
      find.semantics.byLabel('Insights'),
      SemanticsAction.tap,
    );
    await tester.pumpAndSettle();
    expect(find.byType(InsightsPage), findsOneWidget);
    semantics.dispose();
  });
}

class _NoPending extends PendingNotifier {
  @override
  Future<PendingState> build() async => const PendingState();
}
