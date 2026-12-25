import 'package:fincy/app/routes.dart';
import 'package:fincy/features/transactions/transaction_filter.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/entries.dart';

// 11:30 IST on 9 Dec 2026.
final _now = DateTime.utc(2026, 12, 9, 6);

LedgerEntry _e(
  int id, {
  String? payee,
  String? upi,
  int paise = 10000,
  Direction direction = Direction.debit,
  DateTime? at,
  String category = 'other',
}) {
  final base = entry(
    id: id,
    counterparty: payee,
    upiId: upi,
    paise: paise,
    direction: direction,
    at: at,
  );
  return LedgerEntry(
    id: base.id,
    amount: base.amount,
    direction: base.direction,
    ledgerClass: base.ledgerClass,
    occurredAt: base.occurredAt,
    bank: base.bank,
    method: base.method,
    counterparty: base.counterparty,
    upiId: base.upiId,
    category: category,
  );
}

List<int> _ids(List<LedgerEntry> l) => [for (final e in l) e.id];

void main() {
  final entries = [
    _e(1, payee: 'Swiggy', upi: 'swiggy@icici', paise: 48600),
    _e(2, payee: 'Salary', direction: Direction.credit, paise: 12345600),
    _e(3, upi: 'rohan@okhdfc', category: 'food'),
    _e(4, payee: 'Old', at: DateTime.utc(2026, 11, 15)),
  ];

  List<int> run(TransactionFilter f) => _ids(filterEntries(entries, f, _now));

  test('no filter keeps everything and is inactive', () {
    expect(run(const TransactionFilter()), [1, 2, 3, 4]);
    expect(const TransactionFilter().isActive, isFalse);
  });

  test('a category name finds spends, held ones too, never a transfer', () {
    final rows = [
      entry(id: 1, counterparty: 'A'),
      entry(id: 2, counterparty: 'B', ledgerClass: LedgerClass.needsReview),
      entry(id: 3, counterparty: 'C', ledgerClass: LedgerClass.transfer),
    ];
    final found = filterEntries(
      rows,
      const TransactionFilter(query: 'misc'),
      _now,
      categoryName: (_) => 'Misc',
    );
    expect(_ids(found), [1, 2]);
  });

  test('isActive follows each field', () {
    expect(const TransactionFilter(query: ' x ').isActive, isTrue);
    expect(const TransactionFilter(query: '  ').isActive, isFalse);
    expect(const TransactionFilter(category: 'food').isActive, isTrue);
    expect(
      const TransactionFilter(direction: Direction.debit).isActive,
      isTrue,
    );
    expect(const TransactionFilter(date: DatePreset.week).isActive, isTrue);
  });

  test('search matches the payee, ignoring case', () {
    expect(run(const TransactionFilter(query: 'SWIG')), [1]);
  });

  test('search matches the note of a hand-added entry', () {
    final found = filterEntries(
      [entry(id: 1, note: 'Two cups'), entry(id: 2)],
      const TransactionFilter(query: 'cups'),
      _now,
    );
    expect(_ids(found), [1]);
  });

  test('search matches the UPI ID', () {
    expect(run(const TransactionFilter(query: 'okhdfc')), [3]);
  });

  test('search matches an amount typed any usual way', () {
    expect(run(const TransactionFilter(query: '486')), [1]);
    expect(run(const TransactionFilter(query: '₹486.00')), [1]);
    expect(run(const TransactionFilter(query: '1,23,456')), [2]);
    expect(run(const TransactionFilter(query: '123456.00')), [2]);
    expect(run(const TransactionFilter(query: '₹')), isEmpty);
  });

  test('search that matches nothing returns nothing', () {
    expect(run(const TransactionFilter(query: 'zzz')), isEmpty);
  });

  test('category and direction filters', () {
    expect(run(const TransactionFilter(category: 'food')), [3]);
    expect(run(const TransactionFilter(direction: Direction.credit)), [2]);
    expect(run(const TransactionFilter(direction: Direction.debit)), [1, 3, 4]);
  });

  test('the unsure filter keeps only unsure spend and income', () {
    final list = [
      entry(id: 1, unsure: true),
      entry(id: 2),
      entry(id: 3, unsure: true, looksRight: true),
      entry(id: 4, unsure: true, ledgerClass: LedgerClass.transfer),
    ];
    const filter = TransactionFilter(unsureOnly: true);
    expect(filter.isActive, isTrue);
    expect([for (final e in filterEntries(list, filter, _now)) e.id], [1]);
  });

  test('the ids filter keeps exactly the payments behind a card', () {
    final f = TransactionFilter.fromQuery({
      'ids': '1,3,x, 4 ',
      'title': 'Rides',
    });
    expect(f.ids, {1, 3, 4});
    expect(f.title, 'Rides');
    expect(f.hasLinkedPart && f.isActive && f.narrowsMonth, isTrue);
    expect(run(f), [1, 3, 4]);
    // It combines with the other parts.
    expect(
      run(
        TransactionFilter(
          ids: const {1, 2, 3},
          direction: Direction.debit,
          category: 'food',
        ),
      ),
      [3],
    );
    expect(run(TransactionFilter(ids: const {1, 2}, query: 'swig')), [1]);
    expect(f.copyWith(query: 'x').ids, {1, 3, 4});
    expect(f.copyWith(query: 'x').title, 'Rides');
    // The chip clears the card's part.
    expect(f.withoutLinkedPart().ids, isNull);
    expect(f.withoutLinkedPart().title, isNull);
    expect(f.withoutLinkedPart().isActive, isFalse);
  });

  test('the ids link round-trips and ignores junk', () {
    final route = Routes.transactionsFiltered(
      ids: [5, 6],
      title: 'Food, orders & more',
    );
    final f = TransactionFilter.fromQuery(Uri.parse(route).queryParameters);
    expect(f.ids, {5, 6});
    expect(f.title, 'Food, orders & more');
    final junk = TransactionFilter.fromQuery({'ids': 'a,,b', 'title': ' '});
    expect(junk.ids, isNull);
    expect(junk.title, isNull);
    expect(TransactionFilter.fromQuery({}).ids, isNull);
  });

  test('the needs-review filter keeps the rows the Home pill counts', () {
    final list = [
      entry(id: 1, direction: Direction.unknown),
      entry(id: 2),
      entry(id: 3, direction: Direction.unknown, excluded: true),
      entry(id: 4, unsure: true, ledgerClass: LedgerClass.needsReview),
    ];
    final filter = TransactionFilter.fromQuery({'review': '1'});
    expect(filter.needsReviewOnly, isTrue);
    expect(
      filter.hasLinkedPart && filter.isActive && filter.narrowsMonth,
      true,
    );
    expect([for (final e in filterEntries(list, filter, _now)) e.id], [1, 4]);
    // A link's part is cleared with the chip.
    expect(filter.withoutLinkedPart().needsReviewOnly, isFalse);
    expect(filter.withoutLinkedPart().isActive, isFalse);
  });

  test('the Home links carry the month and the filter', () {
    final from = DateTime.utc(2026, 12);
    final to = DateTime.utc(2026, 12, 31);
    final unsure = Routes.transactionsFiltered(
      from: from,
      to: to,
      unsureOnly: true,
    );
    final review = Routes.transactionsFiltered(
      from: from,
      to: to,
      needsReviewOnly: true,
    );
    expect(unsure, '/transactions?from=2026-12-01&to=2026-12-31&unsure=1');
    expect(review, '/transactions?from=2026-12-01&to=2026-12-31&review=1');
    final f = TransactionFilter.fromQuery(Uri.parse(unsure).queryParameters);
    expect((f.unsureOnly, f.from, f.to), (true, from, to));
  });

  test('search finds a payment by its merchant name too', () {
    final list = [
      entry(
        id: 1,
        counterparty: 'BLINKIT COMMERCE PVT',
        merchantName: 'Blinkit',
        merchantId: 'blinkit',
      ),
      entry(id: 2, counterparty: 'Ramesh'),
    ];
    List<int> hits(String q) => [
      for (final e in filterEntries(list, TransactionFilter(query: q), _now))
        e.id,
    ];
    expect(hits('blinkit'), [1]);
    expect(hits('BLINKIT'), [1]);
    expect(hits('commerce'), [1]);
    expect(hits('zzz'), isEmpty);
  });

  test('date presets use IST months and a rolling week', () {
    // Entries 1 to 3 default to 2026-12-08 16:12 UTC: this month, within 7 days.
    expect(run(const TransactionFilter(date: DatePreset.thisMonth)), [1, 2, 3]);
    expect(run(const TransactionFilter(date: DatePreset.lastMonth)), [4]);
    expect(run(const TransactionFilter(date: DatePreset.week)), [1, 2, 3]);
    expect(run(const TransactionFilter(date: DatePreset.any)), [1, 2, 3, 4]);
  });

  test('the Free window is this IST month and the two before', () {
    expect(freeHistoryStartUtc(_now), DateTime.utc(2026, 9, 30, 18, 30));
  });

  group('spent and received are by effective class', () {
    final mixed = [
      entry(id: 1),
      entry(id: 2, direction: Direction.credit),
      entry(id: 3, ledgerClass: LedgerClass.transfer),
      entry(
        id: 4,
        direction: Direction.credit,
        ledgerClass: LedgerClass.transfer,
      ),
      entry(id: 5, ledgerClass: LedgerClass.transfer),
    ];
    List<int> by(Direction? d) =>
        _ids(filterEntries(mixed, TransactionFilter(direction: d), _now));

    test('Spent leaves out a transfer and a card bill', () {
      expect(by(Direction.debit), [1]);
    });

    test('Received leaves out a transfer credit', () {
      expect(by(Direction.credit), [2]);
    });

    test('an unknown direction matches nothing', () {
      expect(by(Direction.unknown), isEmpty);
    });

    test('All keeps them', () {
      expect(by(null), [1, 2, 3, 4, 5]);
    });
  });

  test('a merchant or payee link keeps that group and names it', () {
    final all = [
      entry(id: 1, merchantId: 'b', merchantName: 'Blinkit'),
      entry(id: 2, merchantId: 'b', merchantName: 'Blinkit'),
      entry(id: 3, counterparty: ' Ramesh '),
      entry(id: 4, counterparty: null, upiId: 'x@y'),
    ];
    List<int> ids(Map<String, String> q) => [
      for (final e in filterEntries(all, TransactionFilter.fromQuery(q), _now))
        e.id,
    ];
    expect(ids({'merchant': 'b'}), [1, 2]);
    expect(ids({'payee': 'ramesh'}), [3]);
    expect(ids({'payee': 'x@y'}), [4]);
    final merchant = TransactionFilter.fromQuery({'merchant': 'b'});
    expect(merchant.hasLinkedPart, isTrue);
    expect(spendSubject(all, merchant), 'Blinkit');
    expect(
      spendSubject(all, TransactionFilter.fromQuery({'payee': 'ramesh'})),
      ' Ramesh ',
    );
    expect(
      spendSubject(all, TransactionFilter.fromQuery({'payee': 'x@y'})),
      'x@y',
    );
    expect(
      spendSubject(all, TransactionFilter.fromQuery({'payee': 'nobody'})),
      isNull,
    );
  });

  group('subcategory', () {
    final entries = [
      entry(id: 1, category: 'transport', subcategory: 'auto'),
      entry(id: 2, category: 'transport', subcategory: 'cab'),
      entry(id: 3, category: 'transport'),
      // A deleted own subcategory counts as none.
      entry(id: 4, category: 'transport', subcategory: 'custom:gone'),
      entry(id: 5, category: 'food'),
    ];
    List<int> ids(TransactionFilter f) => [
      for (final e in filterEntries(entries, f, _now)) e.id,
    ];

    test('keeps one subcategory, or the payments with none', () {
      const transport = TransactionFilter(category: 'transport');
      expect(ids(transport), [1, 2, 3, 4]);
      expect(ids(transport.copyWith(subcategory: () => 'auto')), [1]);
      expect(ids(transport.copyWith(subcategory: () => '')), [3, 4]);
    });

    test('changing the category clears it', () {
      final auto = const TransactionFilter(
        category: 'transport',
      ).copyWith(subcategory: () => 'auto');
      expect(auto.copyWith(query: 'a').subcategory, 'auto');
      expect(auto.copyWith(category: () => 'transport').subcategory, 'auto');
      expect(auto.copyWith(category: () => 'food').subcategory, isNull);
      expect(auto.copyWith(category: () => null).subcategory, isNull);
    });

    test('a link keeps an empty `sub` apart from a missing one', () {
      TransactionFilter read(String route) =>
          TransactionFilter.fromQuery(Uri.parse(route).queryParameters);
      String link([String? sub]) =>
          Routes.transactionsFiltered(category: 'transport', sub: sub);
      expect(read(link('')).subcategory, '');
      expect(read(link('auto')).subcategory, 'auto');
      expect(read(link()).subcategory, isNull);
      // Beside a category pill it belongs to the pills.
      expect(read(link('auto')).hasLinkedPart, isFalse);
      expect(read(link('auto')).withoutLinkedPart().subcategory, 'auto');
      // With no category to belong to, it is left out.
      final alone = read(Routes.transactionsFiltered(sub: 'auto'));
      expect(alone.subcategory, isNull);
      expect(alone.isActive, isFalse);
    });
  });

  test('search finds the amounts and words a row shows', () {
    final split = entry(
      id: 1,
      paise: 125000,
      paidPaise: 500000,
      myShare: 125000,
    );
    final bill = entry(id: 2, counterparty: null);
    List<int> found(String q) => _ids(
      filterEntries(
        [split, bill],
        TransactionFilter(query: q),
        _now,
        rowText: (e) => e.id == 2 ? 'UPI payment · HDFC' : 'Swiggy',
      ),
    );
    expect(found('5000'), [1]);
    expect(found('hdfc'), [2]);
  });
}
