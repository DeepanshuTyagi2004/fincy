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
        '2026-12-08,21:42,Spent,486.50,other,Swiggy,,HDFC,4521,upi',
      );
      expect(
        lines(csv, 2),
        '2026-12-09,01:30,Received,0.05,other,,a@upi,HDFC,,upi',
      );
      expect(
        lines(csv, 3),
        '2027-01-01,01:30,Needs review,12345678.90,other,Swiggy,,HDFC,4521,card',
      );
      expect(csv.last, '');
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
