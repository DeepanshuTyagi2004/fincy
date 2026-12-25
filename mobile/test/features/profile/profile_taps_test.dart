import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/features/banks/bank_request.dart';
import 'package:fincy/widgets/silk_columns.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/entries.dart';
import '../../support/fake_api.dart';
import '../../support/profile_harness.dart';
import '../../support/shell_harness.dart';

final _premium = entitlementProvider.overrideWithValue(
  const Entitlement(premium: true),
);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await settleReal(tester);
}

Future<void> _see(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

/// The page on top, with its query.
String _where(WidgetTester tester) => GoRouter.of(
  tester.element(find.byType(Scaffold).last),
).routerDelegate.currentConfiguration.last.matchedLocation;

Future<FincyEngine> _open(
  WidgetTester tester,
  String location, {
  List<LedgerEntry>? ledger,
  Future<void> Function(FincyEngine)? seed,
}) async {
  final engine = await openEngine(tester);
  if (seed != null) await tester.runAsync(() => seed(engine));
  await ProfileRig(FakeApi()).pump(
    tester,
    engine,
    location: location,
    overrides: [_premium, if (ledger != null) ledgerOf(ledger)],
  );
  return engine;
}

/// October heavy, November quiet, December under way; a budget of ₹310.
Future<void> _year(WidgetTester tester) => _open(
  tester,
  Routes.year,
  seed: (e) => e.setBudget(monthlyPaise: 31000),
  ledger: [
    entry(id: 3, paise: 2500, at: DateTime.utc(2026, 10, 1, 6)),
    entry(id: 1, paise: 500, at: DateTime.utc(2026, 11, 2, 6)),
    entry(id: 2, paise: 900, at: DateTime.utc(2026, 12, 3, 6)),
  ],
);

void main() {
  group('Your year', () {
    shellTest('a column picks its month, told against a usual one', (
      tester,
    ) async {
      await _year(tester);
      final columns = find.byType(SilkColumns);
      await _see(tester, columns);
      final box = tester.getRect(columns);
      // The middle column is November, the quieter month.
      await tester.tapAt(box.center);
      await tester.pumpAndSettle();
      await _see(tester, find.text('November 2026'));
      expect(find.textContaining('below'), findsOneWidget);
    });

    for (final label in ['Best month', 'Lowest spend']) {
      shellTest('$label opens that month in the calendar', (tester) async {
        await _year(tester);
        await _see(tester, find.text(label));
        await _tap(tester, find.text(label));
        expect(_where(tester), startsWith(Routes.calendar));
      });
    }

    shellTest('Open trends leads to Trends', (tester) async {
      await _year(tester);
      await _see(tester, find.text('Open trends'));
      await _tap(tester, find.text('Open trends'));
      expect(_where(tester), Routes.trends);
    });
  });

  shellTest('a first rule reached leads to the rules', (tester) async {
    await _open(
      tester,
      Routes.milestones,
      ledger: const [],
      seed: (e) => e.upsertRule('vet', 'transport'),
    );
    await _tap(tester, find.text('See your rules'));
    expect(_where(tester), Routes.rules);
  });

  group('a rule\'s sheet', () {
    Future<FincyEngine> open(WidgetTester tester) async {
      final engine = await _open(
        tester,
        Routes.rules,
        seed: (e) => e.upsertRule('vet', 'transport'),
      );
      await _tap(tester, find.byKey(const ValueKey('rule-vet')));
      return engine;
    }

    shellTest('adds a subcategory and picks it', (tester) async {
      final engine = await open(tester);
      await _tap(tester, find.byKey(const ValueKey('sub-add-transport')));
      await tester.enterText(
        find.byKey(const ValueKey('subcategory-name')),
        'Ferry',
      );
      await tester.pumpAndSettle();
      await _tap(tester, find.byKey(const ValueKey('subcategory-save')));
      await _tap(tester, find.text('Save rule').last);
      final made = (await tester.runAsync(engine.customSubcategories))!.single;
      final rule = (await tester.runAsync(engine.rules))!.single;
      expect((made.name, rule.pick), ('Ferry', 'transport/${made.id}'));
    });

    shellTest('removes the rule once asked again', (tester) async {
      final engine = await open(tester);
      await _tap(tester, find.text('Remove rule'));
      await _tap(tester, find.text('Forget'));
      expect(await tester.runAsync(engine.rules), isEmpty);
    });
  });

  shellTest('a built-in category\'s row opens its subcategories', (
    tester,
  ) async {
    await _open(tester, '/settings/categories');
    final row = find.byKey(const ValueKey('builtin-gifts'));
    await _see(tester, row);
    await _tap(tester, find.descendant(of: row, matching: find.text('Gifts')));
    expect(find.byKey(const ValueKey('subcategory-add')), findsOneWidget);
  });

  shellTest('Add a bank statement opens the statement import', (tester) async {
    await _open(tester, Routes.banks, ledger: [entry(id: 1)]);
    await _see(tester, find.text('Add a bank statement'));
    await _tap(tester, find.text('Add a bank statement'));
    expect(_where(tester), Routes.statementImport);
  });

  shellTest('with no accounts, Add a bank statement opens it too', (
    tester,
  ) async {
    await _open(tester, Routes.banks, ledger: const []);
    await _tap(tester, find.text('Add a bank statement'));
    expect(_where(tester), Routes.statementImport);
  });

  shellTest('a screen reader opens a help topic from its question', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _open(tester, Routes.help);
    final topic = find.bySemanticsLabel('Why does Fincy need SMS access?');
    tester.semantics.tap(
      find.semantics.byLabel('Why does Fincy need SMS access?'),
    );
    await settleReal(tester);
    expect(topic, findsNothing);
    expect(_where(tester), Routes.helpTopicOf(0));
    semantics.dispose();
  });

  shellTest('the deleted account page leads back to sign in', (tester) async {
    final engine = await openEngine(tester);
    await pumpApp(
      tester,
      engine,
      initialLocation: Routes.accountDeleted,
      reducedMotion: true,
      overrides: [
        initialAuthStateProvider.overrideWithValue(const SignedOut()),
      ],
    );
    await _see(tester, find.text('Back to the start'));
    await _tap(tester, find.text('Create a new account'));
    expect(_where(tester), Routes.signIn);
  });

  shellTest('Paste fills the sample from the clipboard', (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async => call.method == 'Clipboard.getData'
          ? {'text': 'debited by Rs.450.00 -Nainital Bank'}
          : null,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final engine = await openEngine(tester);
    await ProfileRig(FakeApi()).pump(
      tester,
      engine,
      location: Routes.supportedBanks,
      overrides: [bankSampleProvider.overrideWithValue(true)],
    );
    await tapText(tester, "My bank isn't listed");
    await _tap(tester, find.byKey(const ValueKey('bank-sample-paste')));
    final field = find.byKey(const ValueKey('bank-sample-field'));
    expect(tester.widget<TextField>(field).controller!.text, contains('450'));
    // The row itself ticks the message in, as its box does.
    expect(find.byKey(const ValueKey('bank-sample-preview')), findsOneWidget);
    final include = find.byKey(const ValueKey('bank-sample-include'));
    final row = find.ancestor(of: include, matching: find.byType(InkWell));
    await tester.ensureVisible(row.first);
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getTopLeft(row.first) + const Offset(4, 4));
    await tester.pumpAndSettle();
    expect((tester.widget(include) as dynamic).value, isTrue);
  });
}
