import 'dart:async';
import 'dart:convert';

import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy/app/import_controller.dart';
import 'package:fincy/features/add/add_expense_page.dart';
import 'package:fincy/features/banks/supported_banks_page.dart';
import 'package:fincy/features/budgets/budget_providers.dart';
import 'package:fincy/features/onboarding/import_page.dart';
import 'package:fincy/features/profile/email_section.dart';
import 'package:fincy/platform/contract.g.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy/l10n/gen/app_localizations_en.dart';
import 'package:fincy/widgets/amount_calculator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_host_api.dart';
import '../support/flow_harness.dart';
import '../support/memory_key_store.dart';
import '../support/pump_fincy.dart' show smallPhone;
import '../support/shell_harness.dart';

/// ₹44,200 spent in November 2026, so ₹45,000 is suggested on 9 December.
Future<FincyEngine> _engineWithHistory(WidgetTester tester) async {
  final engine = await openEngine(tester);
  await tester.runAsync(
    () => engine.addManualExpense(
      amount: const Paise(4420000),
      occurredAt: DateTime.utc(2026, 11, 2, 6),
      label: 'Rent',
    ),
  );
  return engine;
}

/// An inbox whose read stops after its newest page, as when SMS access is taken
/// away midway.
class _CutOff implements SmsArchive {
  @override
  Future<SmsPage> pageBefore(int? beforeId, int limit) async => beforeId == null
      ? const SmsPage(admitted: [], scanned: 1, lowestId: 9, highestId: 9)
      : throw StateError('access revoked');

  @override
  Future<SmsPage> pageAfter(int afterId, int limit) =>
      throw StateError('unused');
}

/// An import whose status the test sets.
class _Held extends ImportController {
  @override
  ImportStatus build() => ImportDone(_read(done: false));

  void report(ImportStatus status) => state = status;
}

ImportProgress _read({required bool done}) => ImportProgress(
  scanned: 0,
  admitted: 0,
  parsed: 0,
  duplicates: 0,
  rejected: 0,
  unknown: 0,
  nonFinancial: 0,
  done: done,
);

Future<List<Budget>> _budgets(WidgetTester tester, FincyEngine engine) async =>
    (await tester.runAsync(engine.budgets))!;

/// The amount on the pad, in paise; null while it is empty.
int? _amount(WidgetTester tester) =>
    tester.widget<AmountReadout>(find.byType(AmountReadout)).calc.paise;

Future<void> _type(WidgetTester tester, String digits) async {
  for (final key in digits.split('')) {
    final button = find.byKey(ValueKey('amount-key-$key'));
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
  }
}

class _Running extends ImportController {
  @override
  ImportStatus build() => const ImportRunning(
    ImportProgress(
      scanned: 5,
      admitted: 0,
      parsed: 0,
      duplicates: 0,
      rejected: 0,
      unknown: 0,
      nonFinancial: 0,
      done: false,
    ),
  );
}

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.pumpAndSettle();
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

Future<void> _pumpImport(
  WidgetTester tester, {
  List<InboxSmsMsg> inbox = const [],
  int unread = 0,
  MemoryKeyStore? keys,
  double textScale = 1,
  Size size = const Size(390, 844),
}) async {
  final engine = await openEngine(tester);
  await pumpApp(
    tester,
    engine,
    initialLocation: '/onboarding/import',
    importOnOpen: true,
    smsGranted: null,
    host: FakeHostApi(inbox: [...inbox]),
    keys: keys,
    textScale: textScale,
    size: size,
    reducedMotion: true,
    overrides: [unreadSenderCountProvider.overrideWith((ref) async => unread)],
  );
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 200)),
  );
  await tester.pumpAndSettle();
}

/// The import step of the real sign-up flow, with an empty inbox.
Future<FlowApp> _pumpImportStep(WidgetTester tester) async {
  final flow = await pumpFlow(
    tester,
    initial: const Onboarding(OnboardingStep.import),
    host: FakeHostApi(),
  );
  unawaited(flow.container.read(importControllerProvider.notifier).start());
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 200)),
  );
  await tester.pumpAndSettle();
  return flow;
}

void main() {
  group('suggested budget', () {
    shellTest('the empty Budgets tab sets it in one tap', (tester) async {
      final engine = await _engineWithHistory(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budgets',
        reducedMotion: true,
      );
      expect(find.text('Suggested for everything'), findsOneWidget);
      expect(find.text('₹45,000'), findsOneWidget);
      expect(
        find.text('a month. Based on 1 month of your spending.'),
        findsOneWidget,
      );
      // Nothing is set until the tap.
      expect(await _budgets(tester, engine), isEmpty);
      await tester.tap(find.text('Set this budget'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      final set = (await _budgets(tester, engine)).single;
      expect(set.category, isNull);
      expect(set.monthlyLimit, const Paise(4500000));
      expect(find.text('Suggested for everything'), findsNothing);
      expect(find.text('No budgets yet'), findsNothing);
    });

    shellTest('a failed save says so and keeps the offer', (tester) async {
      final engine = await _engineWithHistory(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budgets',
        reducedMotion: true,
        overrides: [
          saveBudgetProvider.overrideWithValue(
            ({category, required monthlyPaise}) async => throw StateError('x'),
          ),
        ],
      );
      await _tap(tester, 'Set this budget');
      expect(
        find.text('Could not save the budget. Try again.'),
        findsOneWidget,
      );
      expect(find.text('Set this budget'), findsOneWidget);
    });

    shellTest('another amount opens New budget with it filled in', (
      tester,
    ) async {
      final engine = await _engineWithHistory(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budgets',
        reducedMotion: true,
        overrides: [
          entitlementProvider.overrideWithValue(
            const Entitlement(premium: true),
          ),
        ],
      );
      await _tap(tester, 'Choose another amount');
      expect(_amount(tester), 4500000);
      expect(find.text('Based on 1 month of your spending'), findsOneWidget);
      // The number is for the overall budget only.
      await _tap(tester, 'Food');
      expect(_amount(tester), isNull);
      await _tap(tester, 'Overall');
      expect(_amount(tester), 4500000);
      await _type(tester, '30000');
      expect(find.text('Based on 1 month of your spending'), findsNothing);
      await _tap(tester, 'Save budget');
      expect(
        (await _budgets(tester, engine)).single.monthlyLimit,
        const Paise(3000000),
      );
    });

    shellTest('no prefill once an overall budget exists', (tester) async {
      final engine = await _engineWithHistory(tester);
      await tester.runAsync(() => engine.setBudget(monthlyPaise: 100000));
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budget/new',
        reducedMotion: true,
      );
      expect(_amount(tester), isNull);
    });

    shellTest('no suggestion while history is still being read', (
      tester,
    ) async {
      final engine = await _engineWithHistory(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budgets',
        reducedMotion: true,
        overrides: [importControllerProvider.overrideWith(_Running.new)],
      );
      expect(find.text('No budgets yet'), findsOneWidget);
      expect(find.text('Set this budget'), findsNothing);
    });

    shellTest('none from a history read that stopped part way', (tester) async {
      final engine = await _engineWithHistory(tester);
      await tester.runAsync(
        () => expectLater(
          engine.backfill(_CutOff()).drain<void>(),
          throwsStateError,
        ),
      );
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budgets',
        reducedMotion: true,
        smsGranted: false,
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      expect(find.text('No budgets yet'), findsOneWidget);
      expect(find.text('Set this budget'), findsNothing);
    });

    shellTest('offered to someone who never gave SMS access', (tester) async {
      final engine = await _engineWithHistory(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budgets',
        reducedMotion: true,
        smsGranted: false,
      );
      expect(find.text('Set this budget'), findsOneWidget);
    });

    shellTest('a late offer clears the amount error', (tester) async {
      final engine = await openEngine(tester);
      final offer = Completer<BudgetSuggestion?>();
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budget/new',
        reducedMotion: true,
        overrides: [
          budgetSuggestionProvider.overrideWith((ref) => offer.future),
        ],
      );
      await _tap(tester, 'Save budget');
      final error = find.text(AppLocalizationsEn().budgetNewAmountInvalid);
      expect(error, findsOneWidget);
      offer.complete(const BudgetSuggestion(amount: Paise(4500000), months: 1));
      await tester.pumpAndSettle();
      expect(_amount(tester), 4500000);
      expect(error, findsNothing);
    });

    shellTest('the offer fits 320 dp at scale 2.0', (tester) async {
      final engine = await _engineWithHistory(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/budgets',
        reducedMotion: true,
        size: smallPhone,
        textScale: 2,
      );
      await tester.ensureVisible(find.text('Set this budget'));
      expect(tester.takeException(), isNull);
    });
  });

  group('end of the import', () {
    shellTest('nothing found says so and offers next steps', (tester) async {
      await _pumpImport(tester);
      expect(find.text('No bank payments found'), findsOneWidget);
      expect(find.text("You're all set"), findsNothing);
      expect(find.text('Link Gmail'), findsOneWidget);
      expect(find.text('Add payments yourself'), findsOneWidget);
      expect(find.text('Ask for your bank'), findsNothing);
      expect(find.text('Continue to Home'), findsOneWidget);
      await _tap(tester, 'Link Gmail');
      expect(find.byType(EmailSection), findsOneWidget);
    });

    shellTest('nothing found waits for the read to finish', (tester) async {
      final engine = await openEngine(tester);
      var unread = 0;
      await pumpApp(
        tester,
        engine,
        initialLocation: '/onboarding/import',
        reducedMotion: true,
        overrides: [
          importControllerProvider.overrideWith(_Held.new),
          unreadSenderCountProvider.overrideWith((ref) async => unread),
        ],
      );
      expect(find.text('No bank payments found'), findsNothing);
      final held =
          ProviderScope.containerOf(
                tester.element(find.byType(ImportPage)),
              ).read(importControllerProvider.notifier)
              as _Held;
      held.report(ImportDone(_read(done: true)));
      await tester.pumpAndSettle();
      expect(find.text('No bank payments found'), findsOneWidget);
      expect(find.text('Ask for your bank'), findsNothing);
      // A later read counts a sender while the page stays open.
      unread = 2;
      held.report(ImportDone(_read(done: true)));
      await tester.pumpAndSettle();
      expect(find.text('Ask for your bank'), findsOneWidget);
    });

    shellTest('a linked Gmail is not offered; unread senders are', (
      tester,
    ) async {
      final keys = MemoryKeyStore();
      await keys.write('gmail_email', utf8.encode('asha@example.com'));
      await _pumpImport(tester, unread: 2, keys: keys);
      expect(find.text('Link Gmail'), findsNothing);
      await _tap(tester, 'Ask for your bank');
      expect(find.text('Send request'), findsOneWidget);
    });

    shellTest('payments found with unread senders adds one quiet line', (
      tester,
    ) async {
      await _pumpImport(tester, inbox: sampleInbox(), unread: 1);
      expect(find.text("You're all set"), findsOneWidget);
      await _tap(tester, '1 sender could not be read. Ask for your bank');
      expect(find.text('Send request'), findsOneWidget);
    });

    shellTest('payments found and all read shows no extra line', (
      tester,
    ) async {
      await _pumpImport(tester, inbox: sampleInbox());
      expect(find.text("You're all set"), findsOneWidget);
      expect(find.textContaining('could not be read'), findsNothing);
    });

    shellTest('the empty end fits 320 dp at scale 2.0', (tester) async {
      await _pumpImport(tester, unread: 3, textScale: 2, size: smallPhone);
      expect(tester.takeException(), isNull);
      expect(find.byType(ImportPage), findsOneWidget);
    });

    shellTest('the unread line fits 320 dp at scale 2.0', (tester) async {
      await _pumpImport(
        tester,
        inbox: sampleInbox(),
        unread: 12,
        textScale: 2,
        size: smallPhone,
      );
      expect(tester.takeException(), isNull);
      expect(find.textContaining('could not be read'), findsOneWidget);
    });

    shellTest('in sign-up, adding by hand ends the flow and opens Add', (
      tester,
    ) async {
      final flow = await _pumpImportStep(tester);
      expect(find.text('No bank payments found'), findsOneWidget);
      await _tap(tester, 'Add payments yourself');
      expect(flow.auth, isA<Ready>());
      expect(find.byType(AddExpensePage), findsOneWidget);
    });

    shellTest('in sign-up, Link Gmail ends the flow and opens Email', (
      tester,
    ) async {
      final flow = await _pumpImportStep(tester);
      await _tap(tester, 'Link Gmail');
      expect(flow.auth, isA<Ready>());
      expect(find.byType(EmailSection), findsOneWidget);
    });
  });
}
