import 'dart:convert';

import 'package:fincy/app/subcategories.dart';
import 'package:fincy/features/profile/ledger_csv.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/entries.dart';

void main() {
  group('ledgerCsv', () {
    test('header only for an empty ledger', () {
      expect(ledgerCsv(const []), '\uFEFF${ledgerCsvHeader.join(',')}\r\n');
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
        '2026-12-08,21:42,Spent,Debit,486.50,486.50,other,,Swiggy,,HDFC,4521,upi,,',
      );
      expect(
        lines(csv, 2),
        '2026-12-09,01:30,Received,Credit,0.05,0.05,,,,a@upi,HDFC,,upi,,',
      );
      expect(
        lines(csv, 3),
        '2027-01-01,01:30,Needs review,Unknown,12345678.90,0.00,other,,Swiggy,,HDFC,4521,card,,',
      );
      expect(csv.last, '');
    });

    test('a note is the last column, never a formula', () {
      expect(ledgerCsvHeader.last, 'Note');
      final csv = ledgerCsv([entry(note: '=two, cups')]).split('\r\n');
      expect(lines(csv, 1), endsWith(',"\'=two, cups"'));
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
      expect(lines(csv, 1), contains(',Credit,486.00,486.00,salary,,'));
      expect(lines(csv, 2), contains(',Credit,486.00,486.00,,,'));
      expect(lines(csv, 3), contains(',Credit,486.00,486.00,other_income,,'));
      expect(lines(csv, 4), contains(',Debit,486.00,486.00,food,,'));
    });

    test('the subcategory follows the category', () {
      CustomSubcategories.put(
        const CustomSubcategory(
          id: 'custom:1',
          category: 'transport',
          name: 'Office cab',
        ),
      );
      addTearDown(CustomSubcategories.clear);
      expect(ledgerCsvHeader.indexOf('Subcategory'), 7);
      expect(ledgerCsvHeader[6], 'Category');
      final csv = ledgerCsv([
        entry(category: 'transport', subcategory: 'auto'),
        entry(id: 2, category: 'transport', subcategory: 'custom:1'),
        entry(id: 3, category: 'transport', subcategory: 'custom:gone'),
        entry(id: 4, category: 'transport'),
      ]).split('\r\n');
      expect(lines(csv, 1), contains(',transport,auto,Swiggy,'));
      expect(lines(csv, 2), contains(',transport,Office cab,Swiggy,'));
      expect(lines(csv, 3), contains(',transport,,Swiggy,'));
      expect(lines(csv, 4), contains(',transport,,Swiggy,'));
    });

    test('a held credit guess exports no category', () {
      final csv = ledgerCsv([
        entry(
          direction: Direction.credit,
          ledgerClass: LedgerClass.needsReview,
          category: 'other',
        ),
      ]).split('\r\n');
      expect(lines(csv, 1), contains(',Needs review,Credit,486.00,0.00,,,'));
    });

    test('a self-transfer credit keeps its transfer category', () {
      final csv = ledgerCsv([
        entry(
          direction: Direction.credit,
          ledgerClass: LedgerClass.transfer,
          category: 'personal_transfer',
        ),
      ]).split('\r\n');
      expect(lines(csv, 1), contains(',Credit,486.00,0.00,personal_transfer,'));
    });

    test('a payment marked "Not a payment" is not exported as in review', () {
      final csv = ledgerCsv([
        entry(excluded: true, ledgerClass: LedgerClass.needsReview),
      ]);
      expect(csv, contains(',Not a payment,'));
      expect(csv, isNot(contains('Needs review')));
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

    test('the bank amount and the counted amount are separate columns', () {
      expect(ledgerCsvHeader.sublist(4, 6), [
        'Bank amount (INR)',
        'Counted in spend or income (INR)',
      ]);
      final csv = ledgerCsv([
        // A ₹1,000 payment split four ways.
        entry(paise: 25000, paidPaise: 100000, myShare: 25000),
        // A ₹500 credit of which ₹300 settled up.
        entry(
          id: 2,
          direction: Direction.credit,
          paise: 20000,
          paidPaise: 50000,
          settledPaise: 30000,
        ),
        entry(id: 3, ledgerClass: LedgerClass.transfer),
        entry(
          id: 4,
          ledgerClass: LedgerClass.transfer,
          transfer: TransferKind.cardBill,
        ),
      ]).split('\r\n');
      expect(lines(csv, 1), contains(',Spent,Debit,1000.00,250.00,'));
      expect(lines(csv, 2), contains(',Received,Credit,500.00,200.00,'));
      expect(lines(csv, 3), contains(',Transfer,Debit,486.00,0.00,'));
      expect(lines(csv, 4), contains(',Transfer,Debit,486.00,0.00,'));
    });

    test(
      'a clubbed group exports each payment as it is on the statement',
      () async {
        LedgerEntry row(
          int id,
          int paise,
          Direction direction, {
          int? paid,
          GroupStatus? status = GroupStatus.clubbed,
          int? group = 7,
          LedgerClass cls = LedgerClass.grouped,
        }) => LedgerEntry(
          id: id,
          amount: Paise(paise),
          paidAmount: paid == null ? null : Paise(paid),
          direction: direction,
          ledgerClass: cls,
          occurredAt: DateTime.utc(2026, 12, 8, 16, 12),
          bank: 'HDFC',
          method: PaymentMethod.upi,
          groupId: group,
          groupStatus: status,
        );
        // The ledger shows the anchor as the net (200 debit); on the
        // statement it is a 500 credit.
        final ledger = [
          row(1, 20000, Direction.debit, paid: 50000, cls: LedgerClass.spend),
          row(2, 70000, Direction.debit),
          row(3, 900, Direction.debit, status: GroupStatus.suggested, group: 9),
          row(4, 100, Direction.debit, status: null, group: null),
        ];
        var asked = <int>[];
        final own = await ownDirections(ledger, (id) async {
          asked.add(id);
          return LinkSuggestion(
            id: id,
            counterparty: 'Asha',
            members: [row(1, 50000, Direction.credit), ledger[1]],
            net: const Paise(20000),
            netDirection: Direction.debit,
          );
        });
        expect(asked, [7]);
        final csv = ledgerCsv(ledger, own: own).split('\r\n');
        expect(csv[0], contains(',Linked group'));
        expect(lines(csv, 1), contains(',Linked,Credit,500.00,200.00,'));
        expect(lines(csv, 1), endsWith(',upi,7 clubbed,'));
        expect(lines(csv, 2), contains(',Linked,Debit,700.00,0.00,'));
        expect(lines(csv, 2), endsWith(',upi,7 clubbed,'));
        expect(lines(csv, 3), endsWith(',upi,9 suggested,'));
        expect(lines(csv, 4), endsWith(',upi,,'));
        // A group the engine no longer knows keeps the ledger's direction.
        expect(await ownDirections(ledger, (_) async => null), isEmpty);
      },
    );

    test('starts with the byte order mark Excel needs', () {
      final bytes = utf8.encode(ledgerCsv([entry(counterparty: '₹ Café')]));
      expect(bytes.take(3), [0xEF, 0xBB, 0xBF]);
    });

    test('quotes commas, quotes and line breaks', () {
      final csv = ledgerCsv([entry(counterparty: 'Raj, "Sons"\nLtd')]);
      expect(csv, contains('"Raj, ""Sons""\nLtd"'));
    });

    test('a payee that starts like a formula cannot run as one', () {
      for (final bad in ['=SUM(A1)', '+1', '-1', '@x', '\tx']) {
        final csv = ledgerCsv([entry(counterparty: bad)]);
        expect(csv, contains(",'$bad,"), reason: bad);
      }
      for (final bad in ['\rx', '\n=1']) {
        final csv = ledgerCsv([entry(counterparty: bad)]);
        expect(csv, contains(',"\'$bad",'), reason: bad);
      }
    });
  });
}

String lines(List<String> l, int i) => l[i];
