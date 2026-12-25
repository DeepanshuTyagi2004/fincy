import 'package:fincy/features/home/home_page.dart';
import 'package:fincy/widgets/fincy_date_picker.dart';
import 'package:fincy/features/transactions/insight_query.dart';
import 'package:fincy/features/transactions/transaction_filter.dart';
import 'package:fincy/features/premium/paywall_page.dart';
import 'package:fincy/app/format.dart';
import 'package:fincy/app/categories.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/sorting/sorting_providers.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy/features/transaction/transaction_page.dart';
import 'package:fincy/widgets/locked_card.dart';
import 'package:fincy/widgets/states.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show AsyncData;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/entries.dart';
import '../support/pump_fincy.dart' show smallPhone;
import '../support/shell_harness.dart';

const _tall = Size(390, 2000);
final _premium = entitlementProvider.overrideWithValue(
  const Entitlement(premium: true),
);
bool _isSpend(LedgerEntry e) => e.ledgerClass == LedgerClass.spend;

/// The month card's payment count.
Finder _count(int n) => find.byWidgetPredicate(
  (w) =>
      w is Text &&
      w.key == const ValueKey('transactions-count') &&
      w.data == '$n',
);

/// Picks [choice] in the filter sheet and closes it.
Future<void> _filter(WidgetTester tester, Finder choice) async {
  await tester.tap(find.byKey(const ValueKey('transactions-filter')));
  await tester.pumpAndSettle();
  final inSheet = find.descendant(
    of: find.byType(BottomSheet),
    matching: choice,
  );
  await tester.ensureVisible(inSheet);
  await tester.pumpAndSettle();
  await tester.tap(inSheet);
  await tester.pumpAndSettle();
  final done = find.byKey(const ValueKey('filter-done'));
  await tester.ensureVisible(done);
  await tester.pumpAndSettle();
  await tester.tap(done);
  await tester.pumpAndSettle();
}

final _search = find.byKey(const ValueKey('transactions-search'));

Finder _row(int id) => find.byKey(ValueKey('txn-row-$id'));

LedgerEntry _withCategory(LedgerEntry e, String category) => LedgerEntry(
  id: e.id,
  amount: e.amount,
  direction: e.direction,
  ledgerClass: e.ledgerClass,
  occurredAt: e.occurredAt,
  bank: e.bank,
  method: e.method,
  counterparty: e.counterparty,
  upiId: e.upiId,
  category: category,
);

// "Now" in pumpApp is 2026-12-09 11:30 IST: the Free window starts 1 Oct.
final _entries = [
  entry(id: 1, counterparty: 'Swiggy', paise: 48600),
  entry(
    id: 2,
    counterparty: 'Salary',
    direction: Direction.credit,
    paise: 5000000,
    at: DateTime.utc(2026, 12, 1, 5),
  ),
  _withCategory(
    entry(id: 3, counterparty: 'Zomato', upiId: 'zomato@icici', paise: 25000),
    'food',
  ),
  entry(id: 4, counterparty: 'Landlord', at: DateTime.utc(2026, 11, 10)),
  entry(id: 5, counterparty: 'Ancient', at: DateTime.utc(2026, 5, 3)),
];

void main() {
  group('what the card and the chips say', () {
    Future<void> open(
      WidgetTester tester,
      List<LedgerEntry> entries, {
      String location = '/transactions',
      List<Override> more = const [],
    }) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        reducedMotion: true,
        initialLocation: location,
        size: _tall,
        overrides: [ledgerOf(entries), ...more],
      );
    }

    Future<void> tapPill(WidgetTester tester, String label) async {
      final pill = find.text(label).first;
      await tester.ensureVisible(pill);
      await tester.tap(pill);
      await tester.pumpAndSettle();
    }

    shellTest('the month card names the direction', (tester) async {
      await open(tester, _entries);
      expect(find.text('Spent in December'), findsOneWidget);
      await tapPill(tester, 'Received');
      expect(find.text('Received in December'), findsOneWidget);
    });

    shellTest('a slice names what it sums and its period', (tester) async {
      await open(tester, _entries);
      for (final (pill, label) in [
        ('Last month', 'Spent last month'),
        ('This month', 'Spent this month'),
        ('Last 7 days', 'Spent in the last 7 days'),
      ]) {
        await _filter(tester, find.text(pill));
        expect(find.text(label), findsOneWidget);
      }
      await _filter(tester, find.text('Any date'));
      await _filter(tester, find.text('Food'));
      expect(find.text('Spent · last 3 months'), findsOneWidget);
    });

    shellTest('Premium sums all time', (tester) async {
      await open(
        tester,
        _entries,
        location: '/transactions?category=food',
        more: [_premium],
      );
      expect(find.text('Spent · all time'), findsOneWidget);
    });

    shellTest('one day reads as one date, another year says so', (
      tester,
    ) async {
      await open(
        tester,
        [entry(at: DateTime.utc(2025, 12, 5, 6))],
        location: '/transactions?from=2025-12-05&to=2025-12-05',
        more: [_premium],
      );
      expect(find.text('Spent 5 Dec 2025'), findsOneWidget);
      expect(find.text('5 Dec 2025'), findsOneWidget);
      expect(find.text('Friday, 5 December 2025'), findsOneWidget);
    });

    shellTest('a range across years names both years', (tester) async {
      await open(
        tester,
        [entry(at: DateTime.utc(2025, 12, 30, 6))],
        location: '/transactions?from=2025-12-28&to=2026-01-03',
        more: [_premium],
      );
      expect(find.text('Spent 28 Dec 2025–3 Jan 2026'), findsOneWidget);
      expect(find.text('28 Dec 2025 to 3 Jan 2026'), findsOneWidget);
    });

    shellTest('one payee in one month of another year', (tester) async {
      await open(
        tester,
        [entry(merchantId: 'swiggy', at: DateTime.utc(2025, 11, 5, 6))],
        location: '/transactions?merchant=swiggy&from=2025-11-01&to=2025-11-30',
        more: [_premium],
      );
      expect(find.textContaining('Nov 2025'), findsWidgets);
    });

    shellTest('the payer chip names one payer, else Selected payers', (
      tester,
    ) async {
      for (final (payers, label) in [
        ({''}, 'Selected payers'),
        ({'Asha', 'Ravi'}, 'Selected payers'),
      ]) {
        await open(
          tester,
          _entries,
          location: Uri(
            path: '/transactions',
            queryParameters: payersQuery(payers),
          ).toString(),
        );
        expect(find.text(label), findsOneWidget);
        // Only received money has a payer, so that is what the card sums.
        expect(find.textContaining('Received · '), findsWidgets);
        await tester.pumpWidget(const SizedBox());
      }
    });

    shellTest('Last 7 days starts at IST midnight six days back', (
      tester,
    ) async {
      // Now is 9 Dec, 11:30 IST: the window starts 3 Dec, 00:00 IST.
      await open(tester, [
        entry(id: 1, at: DateTime.utc(2026, 12, 2, 18, 31)),
        entry(id: 2, at: DateTime.utc(2026, 12, 2, 18, 29)),
      ]);
      await _filter(tester, find.text('Last 7 days'));
      expect(_row(1), findsOneWidget);
      expect(_row(2), findsNothing);
    });

    test('a spend category takes spend only', () {
      bool food(LedgerClass c, [Direction d = Direction.debit]) =>
          matchesCategory(
            entry(category: 'food', ledgerClass: c, direction: d),
            'food',
          );
      expect(food(LedgerClass.spend), isTrue);
      expect(food(LedgerClass.needsReview), isTrue);
      expect(food(LedgerClass.needsReview, Direction.credit), isFalse);
      expect(food(LedgerClass.transfer), isFalse);
      expect(food(LedgerClass.grouped), isFalse);
      expect(food(LedgerClass.income, Direction.credit), isFalse);
    });
  });

  shellTest('search finds payments by category name, custom ones too', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    const pets = CustomCategory(
      id: 'custom:1',
      name: 'Puppy things',
      icon: 'pets',
      colorIndex: 0,
    );
    CustomCategories.put(pets);
    addTearDown(CustomCategories.clear);
    await pumpApp(
      tester,
      engine,
      initialLocation: '/transactions',
      reducedMotion: true,
      overrides: [
        customCategoriesProvider.overrideWith((ref) => Stream.value([pets])),
        ledgerOf([
          entry(id: 1, counterparty: 'RAJU', category: 'groceries'),
          entry(id: 2, counterparty: 'MOHAN', category: 'custom:1'),
          entry(id: 3, counterparty: 'ASHA', direction: Direction.credit),
        ]),
      ],
    );
    for (final (query, payee) in [
      ('grocer', 'RAJU'),
      ('puppy', 'MOHAN'),
      ('other income', 'ASHA'),
    ]) {
      await tester.enterText(find.byType(TextField), query);
      await tester.pumpAndSettle();
      for (final name in ['RAJU', 'MOHAN', 'ASHA']) {
        expect(
          find.text(name),
          name == payee ? findsOneWidget : findsNothing,
          reason: query,
        );
      }
    }
  });

  shellTest('summary card shows received and a Today header', (tester) async {
    final engine = await openEngine(tester);
    await pumpApp(
      tester,
      engine,
      reducedMotion: true,
      initialLocation: '/transactions',
      size: _tall,
      overrides: [
        ledgerOf([entry(id: 1, at: DateTime.utc(2026, 12, 9, 5))]),
        monthSummaryProvider.overrideWith(
          (ref, _) async => const MonthSummary(
            spend: Paise(48600),
            income: Paise(8500000),
            needsReview: 0,
          ),
        ),
      ],
    );
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('₹85,000'), findsOneWidget);
    expect(_count(1), findsOneWidget);
  });

  shellTest('payments count follows the Spent view', (tester) async {
    final engine = await openEngine(tester);
    final at = DateTime.utc(2026, 12, 9, 5);
    await pumpApp(
      tester,
      engine,
      reducedMotion: true,
      initialLocation: '/transactions',
      size: _tall,
      overrides: [
        ledgerOf([
          entry(id: 1, at: at),
          entry(id: 2, at: at, ledgerClass: LedgerClass.transfer),
        ]),
      ],
    );
    // The transfer is in no total, so it is not one of the payments.
    expect(_count(1), findsOneWidget);
    await tester.tap(find.text('Spent'));
    await tester.pumpAndSettle();
    expect(_count(1), findsOneWidget);
  });

  shellTest('the month card counts the rows its amount sums', (tester) async {
    final engine = await openEngine(tester);
    final at = DateTime.utc(2026, 12, 9, 5);
    await pumpApp(
      tester,
      engine,
      reducedMotion: true,
      initialLocation: '/transactions',
      size: _tall,
      overrides: [
        ledgerOf([
          entry(id: 1, at: at),
          entry(id: 2, at: at),
          entry(id: 3, at: at, direction: Direction.credit),
          entry(id: 4, at: at, ledgerClass: LedgerClass.transfer),
          entry(id: 5, at: DateTime.utc(2026, 11, 9)),
        ]),
      ],
    );
    // All: the amount is spend, so two spend rows this month.
    expect(_count(2), findsOneWidget);
    await tester.tap(find.text('Received'));
    await tester.pumpAndSettle();
    expect(_count(1), findsOneWidget);
    // A narrowed list counts its rows of the shown class too.
    await tester.tap(find.text('All').first);
    await _filter(tester, find.text('This month'));
    await tester.pumpAndSettle();
    expect(_count(2), findsOneWidget);
  });

  shellTest('the card sums the month the date chip picks', (tester) async {
    final engine = await openEngine(tester);
    await pumpApp(
      tester,
      engine,
      reducedMotion: true,
      initialLocation: '/transactions',
      size: _tall,
      overrides: [ledgerOf(_entries)],
    );
    await _filter(tester, find.text('Last month'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('transactions-month-card')),
        matching: find.text('Spent last month'),
      ),
      findsOneWidget,
    );
    // The choice stays on the page as a chip that takes it back.
    await tester.tap(find.byKey(const ValueKey('active-date')));
    await tester.pumpAndSettle();
    expect(find.text('Spent in December'), findsOneWidget);
  });

  shellTest('a payee link names the payee it sums', (tester) async {
    final engine = await openEngine(tester);
    await pumpApp(
      tester,
      engine,
      reducedMotion: true,
      initialLocation: '/transactions?payee=swiggy&dir=spent',
      size: _tall,
      overrides: [ledgerOf(_entries)],
    );
    expect(find.text('Spent at Swiggy · last 3 months'), findsOneWidget);
  });

  shellTest('an income category chip sums what was received', (tester) async {
    final engine = await openEngine(tester);
    await pumpApp(
      tester,
      engine,
      reducedMotion: true,
      initialLocation: '/transactions',
      size: _tall,
      overrides: [
        ledgerOf([
          _withCategory(
            entry(
              id: 1,
              counterparty: 'Acme',
              direction: Direction.credit,
              paise: 5000000,
              at: DateTime.utc(2026, 12, 1, 5),
            ),
            'salary',
          ),
        ]),
      ],
    );
    await _filter(tester, find.byKey(const ValueKey('category-salary')));
    final card = find.byKey(const ValueKey('transactions-month-card'));
    expect(_count(1), findsOneWidget);
    expect(
      find.descendant(
        of: card,
        matching: find.textContaining('₹50,000', findRichText: true),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: card,
        matching: find.text('Received · last 3 months'),
      ),
      findsOneWidget,
    );
  });

  shellTest('the needs-review link lists exactly the pill\'s rows', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    final at = DateTime.utc(2026, 12, 9, 5);
    await pumpApp(
      tester,
      engine,
      reducedMotion: true,
      initialLocation: Routes.transactionsFiltered(
        from: DateTime.utc(2026, 12),
        to: DateTime.utc(2026, 12, 31),
        needsReviewOnly: true,
      ),
      size: _tall,
      overrides: [
        ledgerOf([
          entry(id: 1, at: at, direction: Direction.unknown),
          entry(id: 2, at: at),
          entry(id: 3, at: at, direction: Direction.unknown, excluded: true),
          entry(
            id: 4,
            at: DateTime.utc(2026, 11, 9),
            direction: Direction.unknown,
          ),
        ]),
      ],
    );
    expect(_row(1), findsOneWidget);
    expect(_row(2), findsNothing);
    expect(_row(3), findsNothing);
    expect(_row(4), findsNothing);
    expect(find.textContaining('To review'), findsOneWidget);
    // The chip clears the link.
    await tester.tap(find.byKey(const ValueKey('transactions-linked-chip')));
    await tester.pumpAndSettle();
    expect(_row(2), findsOneWidget);
  });

  group('the payments behind a card', () {
    Future<void> open(WidgetTester tester, {String? title}) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        reducedMotion: true,
        initialLocation: Routes.transactionsFiltered(
          ids: [1, 3, 4],
          title: title,
        ),
        size: _tall,
        overrides: [ledgerOf(_entries), _premium],
      );
    }

    shellTest(
      'lists only those payments under day headers, named by the card',
      (tester) async {
        await open(tester, title: 'Weekday morning rides');
        expect(_row(1), findsOneWidget);
        expect(_row(3), findsOneWidget);
        expect(_row(4), findsOneWidget);
        expect(_row(2), findsNothing);
        expect(_row(5), findsNothing);
        expect(find.text('Yesterday'), findsOneWidget);
        expect(find.text('Tuesday, 10 November'), findsOneWidget);
        expect(find.text('Weekday morning rides'), findsOneWidget);
        // They were picked, so no period is claimed for them.
        expect(find.text('Spent'), findsWidgets);
        expect(find.textContaining('all time'), findsNothing);
      },
    );

    shellTest('no card name falls back to a generic chip', (tester) async {
      await open(tester);
      expect(find.text('Selected payments'), findsOneWidget);
    });

    shellTest('the search works on them and the chip shows them all', (
      tester,
    ) async {
      await open(tester, title: 'Rides');
      await tester.enterText(_search, 'zomato');
      await tester.pumpAndSettle();
      expect(_row(3), findsOneWidget);
      expect(_row(1), findsNothing);
      // Salary is not behind the card, so a search for it finds nothing.
      await tester.enterText(_search, 'salary');
      await tester.pumpAndSettle();
      expect(_row(2), findsNothing);
      expect(find.text('No matches'), findsOneWidget);
      await tester.enterText(_search, '');
      await tester.tap(find.byKey(const ValueKey('transactions-linked-chip')));
      await tester.pumpAndSettle();
      expect(_row(2), findsOneWidget);
      expect(_row(5), findsOneWidget);
    });
  });

  group('the chip names what a link carries', () {
    Future<String?> chipLabel(
      WidgetTester tester,
      InsightFilters filters, {
      Set<String>? payers,
    }) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        reducedMotion: true,
        initialLocation: Routes.transactionsFiltered(
          from: DateTime.utc(2026, 12),
          to: DateTime.utc(2026, 12, 9),
          filters: {
            ...insightQuery(filters),
            if (payers != null) ...payersQuery(payers),
          },
        ),
        size: _tall,
        overrides: [
          ledgerOf([entry(id: 1, at: DateTime.utc(2026, 12, 5))]),
        ],
      );
      final chip = find.byKey(const ValueKey('transactions-linked-chip'));
      final label = tester.widget<Text>(
        find.descendant(of: chip, matching: find.byType(Text)),
      );
      return label.data;
    }

    shellTest('shops, card, weekends, night, a bank and payers', (
      tester,
    ) async {
      final label = await chipLabel(
        tester,
        const InsightFilters(
          categories: {'food'},
          payeeKind: PayeeKind.shop,
          method: PaymentMethod.card,
          dayKind: DayKind.weekend,
          dayPart: DayPart.night,
          bank: 'HDFC',
        ),
        payers: {'Asha'},
      );
      for (final part in ['Dec', 'Shops', 'Card', 'Weekends', 'Night']) {
        expect(label, contains(part));
      }
      expect(label, contains('HDFC'));
      expect(label, endsWith('Asha'));
      // Clearing the chip clears all of it.
      await tester.tap(find.byKey(const ValueKey('transactions-linked-chip')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('transactions-linked-chip')),
        findsNothing,
      );
    });

    shellTest('people, UPI, weekdays, morning, several categories', (
      tester,
    ) async {
      final label = await chipLabel(
        tester,
        const InsightFilters(
          categories: {'food', 'travel'},
          payeeKind: PayeeKind.person,
          method: PaymentMethod.upi,
          dayKind: DayKind.weekday,
          dayPart: DayPart.morning,
        ),
      );
      for (final part in ['2 categories', 'People', 'UPI', 'Weekdays']) {
        expect(label, contains(part));
      }
      expect(label, contains('Morning'));
    });

    for (final (method, part, word) in [
      (PaymentMethod.other, DayPart.afternoon, 'Afternoon'),
      (PaymentMethod.other, DayPart.evening, 'Evening'),
    ]) {
      shellTest('$method and $word', (tester) async {
        final label = await chipLabel(
          tester,
          InsightFilters(method: method, dayPart: part),
        );
        expect(label, contains(word));
      });
    }
  });

  shellTest('typing a merchant name finds a payee written another way', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    await pumpApp(
      tester,
      engine,
      reducedMotion: true,
      initialLocation: '/transactions',
      size: _tall,
      overrides: [
        ledgerOf([
          entry(
            id: 1,
            counterparty: 'BLINKIT COMMERCE PVT',
            merchantName: 'Blinkit',
            at: DateTime.utc(2026, 12, 9, 5),
          ),
          entry(
            id: 2,
            counterparty: 'Ramesh',
            at: DateTime.utc(2026, 12, 9, 5),
          ),
        ]),
      ],
    );
    await tester.enterText(
      find.byKey(const ValueKey('transactions-search')),
      'blinkit',
    );
    await tester.pumpAndSettle();
    expect(_row(1), findsOneWidget);
    expect(_row(2), findsNothing);
  });

  shellTest('lists every transaction newest first from the ledger', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    await pumpApp(
      tester,
      engine,
      reducedMotion: true,
      initialLocation: '/transactions',
      size: _tall,
      overrides: [
        ledgerOf(_entries),
        entitlementProvider.overrideWithValue(const Entitlement(premium: true)),
      ],
    );
    expect(find.text('All transactions'), findsOneWidget);
    for (final id in [1, 2, 3, 4, 5]) {
      expect(_row(id), findsOneWidget);
    }
    expect(find.byType(LockedCard), findsNothing);
    // Day headers, and the month card above the list.
    expect(find.text('Yesterday'), findsWidgets);
    expect(find.text('Tuesday, 1 December'), findsOneWidget);
    expect(find.text('Spent in December'), findsOneWidget);
    expect(find.byKey(const ValueKey('transactions-count')), findsOneWidget);
    expect(
      tester.getTopLeft(_row(1)).dy,
      lessThan(tester.getTopLeft(_row(5)).dy),
    );
  });

  group('income category pills', () {
    Future<void> open(WidgetTester tester, List<LedgerEntry> rows) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        reducedMotion: true,
        initialLocation: '/transactions',
        size: _tall,
        overrides: [
          ledgerOf(rows),
          entitlementProvider.overrideWithValue(
            const Entitlement(premium: true),
          ),
        ],
      );
    }

    Finder pill(String key) => find.byKey(ValueKey('category-$key'));

    Future<void> openSheet(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('transactions-filter')));
      await tester.pumpAndSettle();
    }

    shellTest('shown when the ledger has a credit, never other income', (
      tester,
    ) async {
      await open(tester, [
        entry(
          id: 1,
          direction: Direction.credit,
          category: 'salary',
          categorySource: CategorySource.userTxn,
          at: DateTime.utc(2026, 12, 8),
        ),
        entry(id: 2, at: DateTime.utc(2026, 12, 8)),
      ]);
      await openSheet(tester);
      for (final k in [
        'salary',
        'refund',
        'interest',
        'cashback',
        'investment_returns',
        'from_people',
      ]) {
        expect(pill(k), findsOneWidget, reason: k);
      }
      expect(pill('other_income'), findsNothing);
      await tester.ensureVisible(pill('salary'));
      await tester.tap(pill('salary'));
      await tester.pumpAndSettle();
      expect(_row(1), findsOneWidget);
      expect(_row(2), findsNothing);
    });

    shellTest('held or transfer credits do not show them; no Other income '
        'pill', (tester) async {
      await open(tester, [
        entry(
          id: 1,
          direction: Direction.credit,
          ledgerClass: LedgerClass.needsReview,
          at: DateTime.utc(2026, 12, 8),
        ),
        entry(
          id: 2,
          direction: Direction.credit,
          ledgerClass: LedgerClass.transfer,
          at: DateTime.utc(2026, 12, 8),
        ),
      ]);
      await openSheet(tester);
      expect(pill('salary'), findsNothing);
      expect(pill('other_income'), findsNothing);
    });

    shellTest('the Other income chip matches every credit not sorted into '
        'another income category (#173)', (tester) async {
      final at = DateTime.utc(2026, 12, 8);
      await open(tester, [
        entry(
          id: 1,
          direction: Direction.credit,
          category: 'other_income',
          counterparty: 'ACME TECH SOLUTIONS PVT LTD',
          at: at,
        ),
        entry(
          id: 2,
          direction: Direction.credit,
          category: 'other_income',
          counterparty: null,
          at: at,
        ),
        entry(
          id: 3,
          direction: Direction.credit,
          category: 'salary',
          categorySource: CategorySource.userTxn,
          at: at,
        ),
        entry(
          id: 4,
          direction: Direction.credit,
          category: 'other_income',
          categorySource: CategorySource.userTxn,
          at: at,
        ),
        entry(id: 5, at: at),
      ]);
      await openSheet(tester);
      expect(pill('other_income'), findsOneWidget);
      await tester.ensureVisible(pill('other_income'));
      await tester.tap(pill('other_income'));
      await tester.pumpAndSettle();
      expect(_row(1), findsOneWidget);
      expect(_row(2), findsOneWidget);
      expect(_row(3), findsNothing);
      expect(_row(4), findsOneWidget);
      expect(_row(5), findsNothing);
      await tester.ensureVisible(pill('salary'));
      await tester.tap(pill('salary'));
      await tester.pumpAndSettle();
      expect(_row(3), findsOneWidget);
      expect(_row(1), findsNothing);
      expect(_row(2), findsNothing);
    });

    shellTest('Other income has a pill once sorted that way', (tester) async {
      await open(tester, [
        entry(
          id: 1,
          direction: Direction.credit,
          category: 'other_income',
          categorySource: CategorySource.userTxn,
          at: DateTime.utc(2026, 12, 8),
        ),
      ]);
      await openSheet(tester);
      expect(pill('other_income'), findsOneWidget);
    });

    shellTest('hidden with no credits, shown on the Received chip', (
      tester,
    ) async {
      await open(tester, [entry(id: 2, at: DateTime.utc(2026, 12, 8))]);
      await openSheet(tester);
      expect(pill('salary'), findsNothing);
      expect(pill('food'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('filter-direction-2')));
      await tester.pumpAndSettle();
      expect(pill('salary'), findsOneWidget);
    });
  });

  group('the near miss and the sheet', () {
    Future<void> open(WidgetTester tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        reducedMotion: true,
        initialLocation: '/transactions',
        size: _tall,
        overrides: [ledgerOf(_entries.where(_isSpend).toList())],
      );
    }

    shellTest('nothing received says what was paid and shows it', (
      tester,
    ) async {
      await open(tester);
      await tester.tap(find.byKey(const ValueKey('transactions-direction-2')));
      await tester.pumpAndSettle();
      expect(
        find.textContaining(RegExp(r'^Nothing received, but \d+ paid$')),
        findsOneWidget,
      );
      expect(find.text('Almost matched'), findsOneWidget);
      expect(
        find.textContaining(RegExp(r'(You paid|took) ₹[\d,]+')),
        findsOneWidget,
      );
      await tester.tap(find.text('Show those'));
      await tester.pumpAndSettle();
      expect(find.text('Almost matched'), findsNothing);
      expect(find.text('Spent in December'), findsOneWidget);
    });

    shellTest('the sheet counts what its choices leave', (tester) async {
      await open(tester);
      await tester.tap(find.byKey(const ValueKey('transactions-filter')));
      await tester.pumpAndSettle();
      expect(
        find.textContaining(RegExp(r'^Show [1-9]\d* payments?$')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('filter-direction-2')));
      await tester.pumpAndSettle();
      expect(find.text('Show 0 payments'), findsOneWidget);
    });

    shellTest('the calendar button opens the range picker', (tester) async {
      await open(tester);
      await tester.tap(find.byKey(const ValueKey('transactions-dates')));
      await tester.pumpAndSettle();
      expect(find.byType(FincyDatePicker), findsOneWidget);
    });

    shellTest('the range picker totals the range and names it', (tester) async {
      await open(tester);
      await tester.tap(find.byKey(const ValueKey('transactions-dates')));
      await tester.pumpAndSettle();
      final card = find.byKey(const ValueKey('date-summary'));
      expect(card, findsOneWidget);
      expect(
        find.descendant(
          of: card,
          matching: find.textContaining(RegExp(r'^spent · \d+ payments?$')),
        ),
        findsOneWidget,
      );
      final button = find.descendant(
        of: find.byKey(const ValueKey('date-done')),
        matching: find.textContaining(RegExp('^Show ')),
      );
      expect(button, findsOneWidget);
    });

    test('picked dates replace the date preset and keep the rest', () {
      final picked = const TransactionFilter(
        date: DatePreset.week,
        category: 'food',
      ).withDates(DateTime(2026, 12, 1), DateTime(2026, 12, 3));
      expect(picked.date, DatePreset.any);
      expect(picked.category, 'food');
      expect(picked.from, DateTime.utc(2026, 12, 1));
      expect(picked.to, DateTime.utc(2026, 12, 3));
      expect(picked.hasLinkedPart, isTrue);
    });
  });

  group('Free history', () {
    shellTest('hides rows older than three IST months behind a locked card', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        reducedMotion: true,
        initialLocation: '/transactions',
        size: _tall,
        settle: false,
        overrides: [ledgerOf(_entries)],
      );
      expect(_row(4), findsOneWidget);
      expect(_row(5), findsNothing);
      expect(find.byType(LockedCard), findsOneWidget);
      expect(find.text('Older transactions'), findsOneWidget);
    });

    shellTest('the locked card opens the paywall', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        reducedMotion: true,
        initialLocation: '/transactions',
        size: _tall,
        settle: false,
        overrides: [ledgerOf(_entries)],
      );
      await tester.tap(find.text('Unlock with Premium'));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(PaywallPage), findsOneWidget);
    });

    shellTest('the window starts at the first of the third month', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        reducedMotion: true,
        initialLocation: '/transactions',
        size: _tall,
        settle: false,
        overrides: [
          ledgerOf([
            // 00:00 IST on 1 Oct is the first instant shown.
            entry(id: 1, at: DateTime.utc(2026, 9, 30, 18, 30)),
            entry(id: 2, at: DateTime.utc(2026, 9, 30, 18, 29)),
          ]),
        ],
      );
      expect(_row(1), findsOneWidget);
      expect(_row(2), findsNothing);
      expect(find.byType(LockedCard), findsOneWidget);
    });

    shellTest('only old rows: the locked card stands alone, no "no matches"', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        reducedMotion: true,
        initialLocation: '/transactions',
        size: _tall,
        settle: false,
        overrides: [
          ledgerOf([_entries.last]),
        ],
      );
      expect(find.byType(LockedCard), findsOneWidget);
      expect(find.text('No matches'), findsNothing);
    });
  });

  group('search and filters', () {
    Future<void> open(WidgetTester tester, {bool focus = false}) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        reducedMotion: true,
        initialLocation: '/transactions',
        size: _tall,
        overrides: [
          ledgerOf(_entries),
          entitlementProvider.overrideWithValue(
            const Entitlement(premium: true),
          ),
        ],
      );
    }

    shellTest('search by payee, UPI ID and amount', (tester) async {
      await open(tester);
      await tester.enterText(_search, 'swig');
      await tester.pumpAndSettle();
      expect(
        [
          for (final id in [1, 2, 3]) _row(id).evaluate().length,
        ],
        [1, 0, 0],
      );

      await tester.enterText(_search, 'zomato@');
      await tester.pumpAndSettle();
      expect(_row(3), findsOneWidget);
      expect(_row(1), findsNothing);

      await tester.enterText(_search, '₹250');
      await tester.pumpAndSettle();
      expect(_row(3), findsOneWidget);
      expect(_row(1), findsNothing);
    });

    shellTest('a typed search hides the month card so results lead', (
      tester,
    ) async {
      await open(tester);
      final card = find.byKey(const ValueKey('transactions-month-card'));
      expect(card, findsOneWidget);
      await tester.enterText(_search, 'swig');
      await tester.pumpAndSettle();
      expect(card, findsNothing);
      // The first result sits right under the filters, above a keyboard.
      expect(tester.getTopLeft(_row(1)).dy, lessThan(430));
      await tester.enterText(_search, '  ');
      await tester.pumpAndSettle();
      expect(card, findsOneWidget);
    });

    shellTest('the search is one rule and the header scrolls away', (
      tester,
    ) async {
      await open(tester);
      final field = tester.widget<TextField>(_search);
      expect(field.decoration!.enabledBorder, isA<UnderlineInputBorder>());
      expect(
        find.ancestor(
          of: find.byType(BackButton),
          matching: find.byType(CustomScrollView),
        ),
        findsOneWidget,
      );
    });

    shellTest('no match shows an empty state that clears the filters', (
      tester,
    ) async {
      await open(tester);
      await tester.enterText(_search, 'nothing like this');
      await tester.pumpAndSettle();
      expect(find.text('No matches'), findsOneWidget);
      await tester.tap(find.text('Clear filters'));
      await tester.pumpAndSettle();
      expect(_row(1), findsOneWidget);
      expect(tester.widget<TextField>(_search).controller!.text, isEmpty);
    });

    shellTest('direction chips', (tester) async {
      await open(tester);
      await tester.tap(find.text('Received'));
      await tester.pumpAndSettle();
      expect(_row(2), findsOneWidget);
      expect(_row(1), findsNothing);

      await tester.tap(find.text('Spent'));
      await tester.pumpAndSettle();
      expect(_row(2), findsNothing);
      expect(_row(1), findsOneWidget);

      await tester.tap(find.text('All'));
      await tester.pumpAndSettle();
      expect(_row(2), findsOneWidget);
    });

    shellTest('category chips', (tester) async {
      await open(tester);
      await _filter(tester, find.byKey(const ValueKey('category-food')));
      expect(find.text('Food'), findsOneWidget);
      expect(_row(3), findsOneWidget);
      expect(_row(1), findsNothing);

      // A second tap on the chosen chip takes it back.
      await _filter(tester, find.byKey(const ValueKey('category-food')));
      expect(_row(1), findsOneWidget);
    });

    shellTest('date chips', (tester) async {
      await open(tester);
      await _filter(tester, find.text('Last month'));
      await tester.pumpAndSettle();
      expect(_row(4), findsOneWidget);
      expect(_row(1), findsNothing);

      await _filter(tester, find.text('This month'));
      await tester.pumpAndSettle();
      expect(_row(1), findsOneWidget);
      expect(_row(4), findsNothing);

      await _filter(tester, find.text('Last 7 days'));
      await tester.pumpAndSettle();
      expect(_row(1), findsOneWidget);
      expect(_row(2), findsNothing);

      await _filter(tester, find.text('Any date'));
      await tester.pumpAndSettle();
      expect(_row(2), findsOneWidget);
    });

    shellTest('filters combine', (tester) async {
      await open(tester);
      await _filter(tester, find.text('This month'));
      await tester.tap(find.text('Spent'));
      await tester.enterText(_search, 'zo');
      await tester.pumpAndSettle();
      expect(_row(3), findsOneWidget);
      expect(_row(1), findsNothing);
      expect(_row(2), findsNothing);
    });

    shellTest('a row opens the transaction detail', (tester) async {
      await open(tester);
      await tester.tap(_row(1));
      await tester.pumpAndSettle();
      expect(find.byType(TransactionPage), findsOneWidget);
    });
  });

  group('search focus', () {
    shellTest('opens focused when asked', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        reducedMotion: true,
        overrides: [ledgerOf(_entries)],
      );
      await tester.tap(find.byKey(const ValueKey('home-search')));
      await tester.pump(const Duration(seconds: 1)); // the caret blinks
      await tester.pump(const Duration(seconds: 1));
      expect(tester.widget<TextField>(_search).autofocus, isTrue);
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText))
            .focusNode
            .hasFocus,
        isTrue,
      );
    });

    shellTest('See all opens it without focus', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        reducedMotion: true,
        overrides: [ledgerOf(_entries), _premium],
        size: _tall,
      );
      await tester.ensureVisible(find.byKey(const ValueKey('home-see-all')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('home-see-all')));
      await tester.pumpAndSettle();
      expect(find.text('All transactions'), findsOneWidget);
      expect(tester.widget<TextField>(_search).autofocus, isFalse);
    });
  });

  group('unsure and transfers', () {
    final list = [
      entry(id: 1, counterparty: 'Guessed', unsure: true),
      entry(id: 2, counterparty: 'Sure'),
      entry(
        id: 3,
        counterparty: 'Own account',
        ledgerClass: LedgerClass.transfer,
        transfer: TransferKind.pair,
      ),
    ];

    shellTest('?unsure=1 lists only unsure payments and clears', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        reducedMotion: true,
        initialLocation: '/transactions?unsure=1',
        overrides: [ledgerOf(list), _premium],
        size: _tall,
      );
      expect(_row(1), findsOneWidget);
      expect(_row(2), findsNothing);
      expect(_row(3), findsNothing);
      Future<void> toggle() async {
        await _filter(tester, find.byKey(const ValueKey('filter-unsure')));
        await tester.pumpAndSettle();
      }

      await toggle();
      expect(_row(2), findsOneWidget);
      await toggle();
      expect(_row(2), findsNothing);
    });

    shellTest('a transfer row is labelled Self-transfer', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        reducedMotion: true,
        initialLocation: '/transactions',
        overrides: [ledgerOf(list), _premium],
        size: _tall,
      );
      expect(
        find.descendant(
          of: _row(3),
          matching: find.textContaining('Self-transfer'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _row(3),
          matching: find.byIcon(Icons.swap_horiz_rounded),
        ),
        findsOneWidget,
      );
    });

    shellTest('no unsure payments shows the empty state', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        reducedMotion: true,
        initialLocation: '/transactions?unsure=1',
        overrides: [
          ledgerOf([entry(id: 2)]),
          _premium,
        ],
        size: _tall,
      );
      expect(find.text('No matches'), findsOneWidget);
      await tester.tap(find.text('Clear filters'));
      await tester.pumpAndSettle();
      expect(_row(2), findsOneWidget);
    });
  });

  group('states', () {
    shellTest('an empty ledger says so', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        reducedMotion: true,
        initialLocation: '/transactions',
        overrides: [ledgerOf(const [])],
      );
      expect(find.text('No transactions yet'), findsOneWidget);
      expect(_search, findsNothing);
      expect(find.text('Add a payment'), findsOneWidget);
    });

    shellTest('empty with SMS access off says so and offers Turn on', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/transactions',
        overrides: [ledgerOf(const [])],
        smsGranted: false,
      );
      expect(find.text('Let Fincy read bank messages'), findsOneWidget);
      expect(find.text('Turn on'), findsOneWidget);
      await tester.tap(find.text('Add a payment'));
      await tester.pumpAndSettle();
      expect(
        GoRouter.of(
          tester.element(find.byType(Scaffold).last),
        ).routerDelegate.currentConfiguration.last.matchedLocation,
        Routes.add,
      );
    });

    shellTest('Turn on asks for SMS access with the disclosure first', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/transactions',
        overrides: [ledgerOf(const [])],
        smsGranted: false,
      );
      await tester.tap(find.text('Turn on'));
      await tester.pumpAndSettle();
      expect(
        GoRouter.of(
          tester.element(find.byType(Scaffold).last),
        ).routerDelegate.currentConfiguration.last.matchedLocation,
        '/onboarding/sms',
      );
    });

    shellTest('loading', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        reducedMotion: true,
        initialLocation: '/transactions',
        settle: false,
        overrides: [ledgerProvider.overrideWith((ref) => const Stream.empty())],
      );
      expect(find.byType(LoadingState), findsOneWidget);
    });

    shellTest('an error retries', (tester) async {
      final engine = await openEngine(tester);
      var fail = true;
      await pumpApp(
        tester,
        engine,
        reducedMotion: true,
        initialLocation: '/transactions',
        overrides: [
          _premium,
          ledgerProvider.overrideWith(
            (ref) =>
                fail ? Stream.error(StateError('x')) : Stream.value(_entries),
          ),
        ],
      );
      expect(find.byType(ErrorState), findsOneWidget);
      fail = false;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.byType(ErrorState), findsNothing);
    });

    shellTest('back returns to the previous screen, or home on a deep link', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        reducedMotion: true,
        size: _tall,
        initialLocation: '/transactions',
        overrides: [ledgerOf(_entries), _premium],
      );
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);

      await tester.ensureVisible(find.byKey(const ValueKey('home-see-all')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('home-see-all')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
    });

    for (final dark in [true, false]) {
      for (final scale in [1.0, 2.0]) {
        shellTest('320 wide, scale $scale, dark $dark', (tester) async {
          final engine = await openEngine(tester);
          await pumpApp(
            tester,
            engine,
            reducedMotion: true,
            dark: dark,
            textScale: scale,
            size: smallPhone,
            initialLocation: '/transactions',
            settle: false,
            overrides: [
              ledgerOf([
                entry(id: 1, counterparty: 'Q' * 60),
                _withCategory(entry(id: 2), 'a-very-long-category-name'),
                entry(id: 3, at: DateTime.utc(2026, 5, 3)),
              ]),
            ],
          );
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  group('filtered by a chart link', () {
    final route = Routes.transactionsFiltered(
      from: DateTime.utc(2026, 12),
      to: DateTime.utc(2026, 12, 7),
      spentOnly: true,
    );
    List<LedgerEntry> seed() => [
      entry(
        id: 1,
        counterparty: 'Swiggy',
        paise: 10000,
        at: DateTime.utc(2026, 12, 2, 5),
      ),
      entry(
        id: 2,
        counterparty: 'Zomato',
        paise: 25000,
        at: DateTime.utc(2026, 12, 5, 5),
      ),
      entry(
        id: 3,
        counterparty: 'Salary',
        direction: Direction.credit,
        paise: 5000000,
        at: DateTime.utc(2026, 12, 3, 5),
      ),
      // Spend outside the range, same month.
      entry(
        id: 4,
        counterparty: 'Uber',
        paise: 99900,
        at: DateTime.utc(2026, 12, 8, 5),
      ),
    ];

    shellTest('lists only spend in range and totals just that', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        reducedMotion: true,
        initialLocation: route,
        size: _tall,
        overrides: [
          ledgerOf(seed()),
          monthSummaryProvider.overrideWith(
            (ref, _) async => const MonthSummary(
              spend: Paise(134900),
              income: Paise(5000000),
              needsReview: 0,
            ),
          ),
        ],
      );
      expect(_row(1), findsOneWidget);
      expect(_row(2), findsOneWidget);
      expect(_row(3), findsNothing);
      expect(_row(4), findsNothing);
      expect(find.text('Spent in December'), findsNothing);
      expect(find.text('Spent 1–7 Dec'), findsOneWidget);
      expect(find.text('₹350'), findsOneWidget);
      expect(find.textContaining(RegExp(r' in\b')), findsNothing);
      expect(_count(2), findsOneWidget);
    });

    shellTest('the Received pill totals what came in over the range', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        reducedMotion: true,
        initialLocation: route,
        size: _tall,
        overrides: [ledgerOf(seed())],
      );
      await tester.tap(find.text('Received'));
      await tester.pumpAndSettle();
      expect(find.text('Received 1–7 Dec'), findsOneWidget);
      // The card's figure and the day's total, and the row with its sign.
      expect(find.text('₹50,000'), findsNWidgets(2));
      expect(find.text('+₹50,000'), findsOneWidget);
      await tester.tap(find.text('All'));
      await tester.pumpAndSettle();
      expect(find.text('Spent 1–7 Dec'), findsOneWidget);
    });

    for (final (query, label) in [
      ('from=2026-11-28&to=2026-12-04', 'Spent 28 Nov–4 Dec'),
      ('from=2026-12-02', 'Spent 2 Dec–…'),
      ('to=2026-12-02', 'Spent …–2 Dec'),
      ('category=food&from=2026-12-01&to=2026-12-31', 'Spent 1–31 Dec'),
    ]) {
      shellTest('summary label for $query', (tester) async {
        final engine = await openEngine(tester);
        await pumpApp(
          tester,
          engine,
          reducedMotion: true,
          initialLocation: '/transactions?dir=spent&$query',
          size: _tall,
          overrides: [ledgerOf(seed())],
        );
        expect(find.text(label), findsOneWidget);
      });
    }

    shellTest('clearing the slice brings the month total back', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        reducedMotion: true,
        initialLocation: route,
        size: _tall,
        overrides: [ledgerOf(seed())],
      );
      await tester.tap(find.byKey(const ValueKey('transactions-linked-chip')));
      await tester.pumpAndSettle();
      expect(find.text('Spent in December'), findsOneWidget);
    });

    shellTest('fits 320 dp at 200% text', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        reducedMotion: true,
        textScale: 2,
        size: smallPhone,
        initialLocation: route,
        settle: false,
        overrides: [ledgerOf(seed())],
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('uncategorised line', () {
    final line = find.byKey(const ValueKey('uncategorised-line'));
    // The test clock is 9 Dec 2026: this month starts 1 Dec, the Free window
    // 1 Oct.
    final premium = entitlementProvider.overrideWithValue(
      const Entitlement(premium: true),
    );
    final free = entitlementProvider.overrideWithValue(Entitlement.free);

    // Opens at [location]; returns every period the line was built with.
    Future<List<QuestionPeriod>> open(
      WidgetTester tester, {
      String location = '/transactions',
      Override? plan,
      int count = 5,
      Size size = _tall,
      List<LedgerEntry>? ledger,
    }) async {
      final seen = <QuestionPeriod>[];
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        reducedMotion: true,
        initialLocation: location,
        size: size,
        overrides: [
          ledgerOf(ledger ?? _entries),
          plan ?? premium,
          uncategorisedCountProvider.overrideWith((ref, p) {
            seen.add(p);
            return AsyncData(count);
          }),
        ],
      );
      return seen;
    }

    String range({DateTime? from, DateTime? to}) =>
        Routes.transactionsFiltered(from: from, to: to);

    shellTest('Last month shows the line, this month and week do not', (
      tester,
    ) async {
      final seen = await open(tester);
      expect(line, findsNothing);
      await _filter(tester, find.text('Last month'));
      await tester.pumpAndSettle();
      expect(line, findsOneWidget);
      expect(seen.last, (
        fromUtc: istDayStartUtc(2026, 11, 1),
        toUtc: istDayStartUtc(2026, 12, 1),
      ));
      await _filter(tester, find.text('This month'));
      await tester.pumpAndSettle();
      expect(line, findsNothing);
      await _filter(tester, find.text('Last 7 days'));
      await tester.pumpAndSettle();
      expect(line, findsNothing);
    });

    shellTest('stays pinned at the top of the list while it scrolls', (
      tester,
    ) async {
      await open(
        tester,
        location: range(from: DateTime.utc(2026, 11, 1)),
        size: const Size(390, 600),
        ledger: [
          for (var i = 1; i <= 40; i++)
            entry(
              id: i,
              counterparty: 'Shop $i',
              at: DateTime.utc(2026, 11, 1 + i % 25, 6),
            ),
        ],
      );
      final viewportTop = tester.getTopLeft(find.byType(CustomScrollView)).dy;
      // Under the header at first, not yet at the top.
      expect(tester.getTopLeft(line).dy, greaterThan(viewportTop));
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -1500));
      await tester.pump();
      expect(line, findsOneWidget);
      expect(tester.getTopLeft(line).dy, viewportTop);
    });

    shellTest('hides at 0', (tester) async {
      await open(
        tester,
        location: range(from: DateTime.utc(2026, 11, 1)),
        count: 0,
      );
      expect(line, findsNothing);
    });

    shellTest('a range from before this month shows, end day included', (
      tester,
    ) async {
      final seen = await open(
        tester,
        location: range(
          from: DateTime.utc(2026, 11, 28),
          to: DateTime.utc(2026, 12, 4),
        ),
      );
      expect(line, findsOneWidget);
      expect(seen.last, (
        fromUtc: istDayStartUtc(2026, 11, 28),
        toUtc: istDayStartUtc(2026, 12, 5),
      ));
    });

    shellTest('an open end runs to the end of today', (tester) async {
      final seen = await open(
        tester,
        location: range(from: DateTime.utc(2026, 11, 20)),
      );
      expect(seen.last, (
        fromUtc: istDayStartUtc(2026, 11, 20),
        toUtc: istDayStartUtc(2026, 12, 10),
      ));
    });

    shellTest('a range inside this month, or with no start, has no line', (
      tester,
    ) async {
      await open(tester, location: range(from: DateTime.utc(2026, 12, 2)));
      expect(line, findsNothing);
      await open(tester, location: range(to: DateTime.utc(2026, 11, 20)));
      expect(line, findsNothing);
    });

    shellTest('a range that ends before it starts has no line', (tester) async {
      await open(
        tester,
        location: range(
          from: DateTime.utc(2026, 11, 20),
          to: DateTime.utc(2026, 11, 10),
        ),
      );
      expect(line, findsNothing);
    });

    shellTest('Premium keeps the whole range', (tester) async {
      final seen = await open(
        tester,
        location: range(
          from: DateTime.utc(2026, 8, 15),
          to: DateTime.utc(2026, 11, 10),
        ),
      );
      expect(seen.last.fromUtc, istDayStartUtc(2026, 8, 15));
    });

    shellTest('Free clips the start to the Free window', (tester) async {
      final seen = await open(
        tester,
        plan: free,
        location: range(
          from: DateTime.utc(2026, 8, 15),
          to: DateTime.utc(2026, 11, 10),
        ),
      );
      expect(line, findsOneWidget);
      expect(seen.last, (
        fromUtc: istDayStartUtc(2026, 10, 1),
        toUtc: istDayStartUtc(2026, 11, 11),
      ));
    });

    shellTest('Free with a range wholly before the window has no line', (
      tester,
    ) async {
      await open(
        tester,
        plan: free,
        location: range(
          from: DateTime.utc(2026, 8, 1),
          to: DateTime.utc(2026, 9, 30),
        ),
      );
      expect(line, findsNothing);
    });
  });
}
