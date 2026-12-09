import 'dart:async';

import 'package:fincy/app/categories.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/app/theme/category_tokens.dart';
import 'package:fincy/features/linked/linked_providers.dart';
import 'package:fincy/features/transaction/entry_display.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/entries.dart';
import '../support/shell_harness.dart';

/// One concept, one source (REVIEW_CHECKLIST, "Consistency across screens"):
/// the transaction detail, Save more and the providers behind the linked and
/// pattern screens agree with the screens they sit next to.
void main() {
  group('transaction detail', () {
    Future<void> openTxn(WidgetTester tester, List<LedgerEntry> entries) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: Routes.txn(1),
        overrides: [ledgerOf(entries)],
      );
    }

    shellTest('the payee card counts the group Top spends and the list use', (
      tester,
    ) async {
      // Three spellings of one payee, one other payee, one other month.
      final ledger = [
        entry(id: 1, counterparty: 'Ravi Kumar', paise: 10000),
        entry(id: 2, counterparty: 'ravi kumar ', paise: 20000),
        entry(id: 3, counterparty: null, upiId: 'ravi kumar', paise: 30000),
        entry(id: 4, counterparty: 'Ravi K', paise: 40000),
        entry(
          id: 5,
          counterparty: 'Ravi Kumar',
          paise: 50000,
          at: DateTime.utc(2026, 11, 8),
        ),
      ];
      final group = ledger.where((e) => e.spendKey == ledger.first.spendKey);
      expect(group.length, 4, reason: 'the list would open these 4 rows');
      await openTxn(tester, ledger);
      // 3 of them are in December (the 5th is November's).
      expect(find.text('Ravi Kumar this month'), findsOneWidget);
      expect(find.text('₹600 · 3 payments'), findsOneWidget);
    });

    shellTest('a merchant groups its spellings, named by this payment', (
      tester,
    ) async {
      await openTxn(tester, [
        entry(
          id: 1,
          counterparty: 'SWIGGY LIMITED',
          merchantId: 'swiggy',
          merchantName: 'Swiggy',
          paise: 10000,
        ),
        entry(
          id: 2,
          counterparty: 'swiggy instamart',
          merchantId: 'swiggy',
          merchantName: 'Swiggy',
          paise: 20000,
        ),
        entry(id: 3, counterparty: 'SWIGGY LIMITED', paise: 40000),
      ]);
      expect(find.text('SWIGGY LIMITED this month'), findsOneWidget);
      expect(find.text('₹300 · 2 payments'), findsOneWidget);
    });

    shellTest('the category pill has the category icon', (tester) async {
      await openTxn(tester, [entry(id: 1, category: 'food')]);
      expect(find.text('Food'), findsWidgets);
      expect(find.byIcon(categoryIcon('food')), findsWidgets);
      expect(find.byIcon(Icons.tag_rounded), findsNothing);
    });

    shellTest('a custom category pill has its icon and colour', (tester) async {
      final engine = await openEngine(tester);
      final pets = (await tester.runAsync(
        () => engine.createCategory(name: 'Pets', icon: 'pets', colorIndex: 2),
      ))!;
      addTearDown(CustomCategories.clear);
      await pumpApp(
        tester,
        engine,
        initialLocation: Routes.txn(1),
        overrides: [
          ledgerOf([entry(id: 1, category: pets.id)]),
        ],
      );
      expect(find.text('Pets'), findsWidgets);
      final icon = tester.widget<Icon>(find.byIcon(Icons.pets_outlined).first);
      expect(icon.color, CategoryPalette.of(Brightness.dark, 2));
    });
  });

  group('Save more payments', () {
    shellTest('a linked group row says how many payments it holds', (
      tester,
    ) async {
      LedgerEntry grouped(int id, GroupRole role) => LedgerEntry(
        id: id,
        amount: const Paise(100000),
        direction: Direction.debit,
        ledgerClass: LedgerClass.spend,
        occurredAt: DateTime.utc(2026, 12, 8),
        bank: 'HDFC',
        method: PaymentMethod.upi,
        counterparty: 'Ravi Kumar',
        category: 'personal_transfer',
        groupId: 7,
        groupStatus: GroupStatus.clubbed,
        groupRole: role,
      );
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: Routes.savePaymentsOf([1]),
        overrides: [
          ledgerOf([
            grouped(1, GroupRole.anchor),
            grouped(2, GroupRole.member),
          ]),
        ],
      );
      expect(
        find.textContaining('Linked · 2 payments', findRichText: true),
        findsOneWidget,
      );
    });
  });

  group('the settled snapshot (#115)', () {
    late StreamController<bool> settled;
    late StreamController<List<LedgerEntry>> ledger;
    late FincyEngine engine;
    late ProviderContainer container;

    setUp(() async {
      settled = StreamController<bool>();
      ledger = StreamController<List<LedgerEntry>>();
      engine = await openMemoryEngine();
      container = ProviderContainer(
        overrides: [
          engineProvider.overrideWithValue(engine),
          settledProvider.overrideWith((ref) => settled.stream),
          ledgerProvider.overrideWith((ref) => ledger.stream),
        ],
      )..listen(settledProvider, (_, _) {});
    });
    tearDown(() async {
      container.dispose();
      await engine.close();
      unawaited(settled.close());
      unawaited(ledger.close());
    });

    Future<void> settle(bool value) async {
      settled.add(value);
      await pumpEventQueue();
    }

    test(
      'whileSettled drops what a read gives and keeps the last value',
      () async {
        final live = StreamController<int>();
        final provider = StreamProvider<int>(
          (ref) => whileSettled(ref, live.stream),
        );
        container.listen(provider, (_, _) {});
        await settle(true);
        live.add(1);
        await pumpEventQueue();
        expect(container.read(provider).value, 1);
        await settle(false);
        live.add(2);
        await pumpEventQueue();
        expect(container.read(provider).value, 1);
        await settle(true);
        live.add(3);
        await pumpEventQueue();
        expect(container.read(provider).value, 3);
        unawaited(live.close());
      },
    );

    test('patterns and suggestions wait for the settle', () async {
      container
        ..listen(patternsProvider, (_, _) {})
        ..listen(linkSuggestionsProvider, (_, _) {});
      await settle(false);
      expect(container.read(patternsProvider).hasValue, isFalse);
      expect(container.read(linkSuggestionsProvider).hasValue, isFalse);
      await settle(true);
      ledger.add(const []);
      await pumpEventQueue();
      expect(container.read(patternsProvider).value, isEmpty);
      expect(container.read(linkSuggestionsProvider).value, isEmpty);
    });

    test('a linked group and its candidates wait for the settle', () async {
      container
        ..listen(linkedGroupProvider(1), (_, _) {})
        ..listen(groupCandidatesProvider(1), (_, _) {});
      await settle(false);
      ledger.add(const []);
      await pumpEventQueue();
      expect(container.read(linkedGroupProvider(1)).isLoading, isTrue);
      expect(container.read(groupCandidatesProvider(1)).isLoading, isTrue);
      await settle(true);
      expect(container.read(linkedGroupProvider(1)).hasValue, isTrue);
      expect(container.read(groupCandidatesProvider(1)).hasValue, isTrue);
    });
  });
}
