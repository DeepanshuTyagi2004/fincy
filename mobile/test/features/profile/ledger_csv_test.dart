import 'package:fincy/features/profile/ledger_csv.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/entries.dart';

void main() {
  group('ledgerCsv', () {
    test('header only for an empty ledger', () {
      expect(ledgerCsv(const []), '${ledgerCsvHeader.join(',')}\r\n');
    });

    test('paise become rupees and the time is IST', () {
      // 16:12 UTC on 8 Dec is 21:42 IST the same day; 20:00 UTC is next day.
      final csv = ledgerCsv([
        entry(paise: 48650, at: DateTime.utc(2026, 12, 8, 16, 12)),
        entry(
          id: 2,
          paise: 5,
          direction: Direction.credit,
          counterparty: null,
          last4: null,
          upiId: 'a@upi',
          at: DateTime.utc(2026, 12, 8, 20),
        ),
        entry(
          id: 3,
          paise: 1234567890,
          direction: Direction.unknown,
          method: PaymentMethod.card,
          at: DateTime.utc(2026, 12, 31, 20),
        ),
      ]).split('\r\n');
      expect(
        lines(csv, 1),
        '2026-12-08,21:42,Spent,Debit,486.50,other,Swiggy,,HDFC,4521,upi,',
      );
      expect(
        lines(csv, 2),
        '2026-12-09,01:30,Received,Credit,0.05,,,a@upi,HDFC,,upi,',
      );
      expect(
        lines(csv, 3),
        '2027-01-01,01:30,Needs review,Unknown,12345678.90,other,Swiggy,,HDFC,4521,card,',
      );
      expect(csv.last, '');
    });

    test('a received payment exports its income category, blank when none', () {
      final csv = ledgerCsv([
        entry(
          direction: Direction.credit,
          category: 'salary',
          categorySource: CategorySource.userTxn,
        ),
        entry(id: 2, direction: Direction.credit, category: 'other_income'),
        entry(
          id: 3,
          direction: Direction.credit,
          category: 'other_income',
          categorySource: CategorySource.userTxn,
        ),
        entry(id: 4, category: 'food'),
      ]).split('\r\n');
      expect(lines(csv, 1), contains(',Credit,486.00,salary,'));
      expect(lines(csv, 2), contains(',Credit,486.00,,'));
      expect(lines(csv, 3), contains(',Credit,486.00,other_income,'));
      expect(lines(csv, 4), contains(',Debit,486.00,food,'));
    });

    test('a held credit guess exports no category', () {
      final csv = ledgerCsv([
        entry(
          direction: Direction.credit,
          ledgerClass: LedgerClass.needsReview,
          category: 'other',
        ),
      ]).split('\r\n');
      expect(lines(csv, 1), contains(',Needs review,Credit,486.00,,'));
    });

    test('a self-transfer credit keeps its transfer category', () {
      final csv = ledgerCsv([
        entry(
          direction: Direction.credit,
          ledgerClass: LedgerClass.transfer,
          category: 'personal_transfer',
        ),
      ]).split('\r\n');
      expect(lines(csv, 1), contains(',Credit,486.00,personal_transfer,'));
    });

    test('the class labels the row, so a transfer is a Transfer', () {
      final csv = ledgerCsv([
        entry(ledgerClass: LedgerClass.transfer),
        // A guess held in review has a direction but is not spent money.
        entry(id: 2, ledgerClass: LedgerClass.needsReview),
        entry(id: 3, ledgerClass: LedgerClass.grouped),
      ]).split('\r\n');
      expect(lines(csv, 1), contains(',Transfer,'));
      expect(lines(csv, 2), contains(',Needs review,'));
      expect(lines(csv, 3), contains(',Linked,'));
    });

    test(
      'a clubbed group exports each payment as it is on the statement',
      () async {
        LedgerEntry row(
          int id,
          int paise,
          Direction direction, {
          GroupStatus? status = GroupStatus.clubbed,
          int? group = 7,
          LedgerClass cls = LedgerClass.grouped,
        }) => LedgerEntry(
          id: id,
          amount: Paise(paise),
          direction: direction,
          ledgerClass: cls,
          occurredAt: DateTime.utc(2026, 12, 8, 16, 12),
          bank: 'HDFC',
          method: PaymentMethod.upi,
          groupId: group,
          groupStatus: status,
        );
        // The ledger shows the anchor as the net (200 credit); the group holds
        // its own 500 credit, and the member's own 300 debit.
        final ledger = [
          row(1, 20000, Direction.credit, cls: LedgerClass.income),
          row(2, 30000, Direction.debit),
          row(3, 900, Direction.debit, status: GroupStatus.suggested, group: 9),
          row(4, 100, Direction.debit, status: null, group: null),
        ];
        var asked = <int>[];
        final own = await withOwnAmounts(ledger, (id) async {
          asked.add(id);
          return LinkSuggestion(
            id: id,
            counterparty: 'Asha',
            members: [row(1, 50000, Direction.credit), ledger[1]],
            net: const Paise(20000),
            netDirection: Direction.credit,
          );
        });
        expect(asked, [7]);
        final csv = ledgerCsv(own).split('\r\n');
        expect(csv[0], contains(',Linked group'));
        expect(lines(csv, 1), contains(',Linked,Credit,500.00,'));
        expect(lines(csv, 1), endsWith(',upi,7 clubbed'));
        expect(lines(csv, 2), contains(',Linked,Debit,300.00,'));
        expect(lines(csv, 2), endsWith(',upi,7 clubbed'));
        expect(lines(csv, 3), endsWith(',upi,9 suggested'));
        expect(lines(csv, 4), endsWith(',upi,'));
        // A group the engine no longer knows keeps the ledger's own row.
        final gone = await withOwnAmounts(ledger, (_) async => null);
        expect(gone.first.amount, const Paise(20000));
      },
    );

    test('quotes commas, quotes and line breaks', () {
      final csv = ledgerCsv([entry(counterparty: 'Raj, "Sons"\nLtd')]);
      expect(csv, contains('"Raj, ""Sons""\nLtd"'));
    });

    test('a payee that starts like a formula cannot run as one', () {
      for (final bad in ['=SUM(A1)', '+1', '-1', '@x', '\tx']) {
        final csv = ledgerCsv([entry(counterparty: bad)]);
        expect(csv, contains(",'$bad,"), reason: bad);
      }
    });
  });
}

String lines(List<String> l, int i) => l[i];
