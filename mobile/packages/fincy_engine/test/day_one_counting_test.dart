import 'package:drift/native.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/parse/generic.dart';
import 'package:test/test.dart';

import 'support.dart';

/// What a new user's inbox counts: each message read into an empty ledger.
void main() {
  late FincyEngine engine;

  setUp(() async {
    engine = await FincyEngine.open(
      executor: NativeDatabase.memory(),
      parserBundleJson: bundleJson(),
      merchantsJson: merchantsJson(),
      shopWordsJson: shopWordsJson(),
      fingerprintKey: List<int>.generate(32, (i) => i),
    );
  });
  tearDown(() => engine.close());

  Future<List<LedgerEntry>> read(String sender, String body) async {
    await engine.ingest([
      IncomingSms(
        sender: sender,
        body: RawText(body),
        receivedAt: DateTime.utc(2026, 12, 4, 10),
      ),
    ]);
    return engine.watchLedger().first;
  }

  group('a completed cash withdrawal counts with no payee', () {
    for (final (sender, body) in [
      (
        'VM-HDFCBK',
        'Withdrawn Rs.1700 From HDFC Bank Card x4411 At LAKE ROAD ATM On '
            '2026-12-03:18:21:09 Bal Rs.5200',
      ),
      (
        'VM-HDFCBK',
        'Withdrawn Rs.1700\nFrom HDFC Bank Card x4411\nAt LAKE ROAD\nOn '
            '2026-12-03:18:21:09',
      ),
      (
        'VM-KOTAKB',
        'Rs.1700 withdrawn from A/c XX4411 at KOTAK ATM on 03-12-26. '
            'Avl Bal Rs.6000.',
      ),
      (
        'VM-KOTAKB',
        'Rs.1700.00 withdrawn via Kotak Debit Card XX4411 on 03/12/2026 at '
            'S1ZZ000000009. Avl Bal Rs.5000.27',
      ),
      (
        'VM-ICICIT',
        'ICICI Bank Acct XX411 debited with INR 1,700.00 on 03-Dec-26. Info: '
            'ATM*CASH WDL*77777*. Avbl Bal INR 6,000.00',
      ),
      (
        'VM-AXISBK',
        'INR 1700.00 debited from A/c no. XX4411 on 03-12-26 at 10:14:12 IST '
            'for ATM-WDL/AXPR/9901/031226. Axis Bank',
      ),
      (
        'VM-PNBSMS',
        'A/c XX4411 debited Rs.1700.00 on 03-12-2026 11:20 thru ATM. '
            'Aval Bal Rs.5100.00 CR.',
      ),
      (
        'VM-BOBTXN',
        'Rs.1700.00 debited from A/C XXXXXX4411 through ATM on 03-12-2026 '
            '10:20. Avl Bal Rs.900.00 -Bank of Baroda',
      ),
      (
        'VM-UNIONB',
        'Union Bank: Rs:1700.00 Debited by ATM from your SB A/c *4411, '
            'balance now Rs:900.00.',
      ),
      (
        'VM-CANBNK',
        'Your A/c XX4411 debited INR 1,700.00 on 03/12/2026 for ATM cash '
            'withdrawal. Total Avail.bal INR 5,000.00.- Canara Bank',
      ),
      (
        'VM-IDFCFB',
        'IDFC FIRST alert: ATM withdrawal. INR 1,700.00 is debited from your '
            'A/C XXXXXXX4411. Balance left INR 2,000.00.',
      ),
      (
        'VM-ATMSBI',
        'Dear Customer, transaction number 5520 for Rs.1700 by SBI Debit Card '
            'X4411 at S1ZZ000000009 on 03Dec26. Available balance Rs.9000.',
      ),
      (
        'VM-ICICIT',
        'ICICI Bank Acc XX411 debited Rs. 1,700.00 on 03-Dec-26 NFSCASH WDL. '
            'Avb Bal Rs. 3,900.20.',
      ),
      (
        'VM-PNBSMS',
        'A/c XX4411 debited with Rs.1700.00,03-12-2026 13:23:22 thru card '
            'XX9922. Out of 5 free txn on PNB ATM, you utilized 1 txn.',
      ),
      (
        'VM-PNBSMS',
        'PNB alert for Ac XX4411: debited with Rs.1700.00 through Debitcard '
            'XXXX9922, used on other bank ATM, 03-12-2026.',
      ),
    ]) {
      test(body, () async {
        final row = (await read(sender, body)).single;
        expect(row.direction, Direction.debit);
        expect(row.ledgerClass, LedgerClass.spend);
        expect(row.counterparty, isNull);
      });
    }

    for (final body in [
      'Rs.1700 withdrawn at KOTAK ATM from A/c XX4411 has been reversed.',
      'Cash withdrawal of Rs.1700 from A/c XX4411 at ATM declined.',
      'ATM WDL of Rs.1700 from A/c XX4411 failed.',
      'ATM cash withdrawal limit of Rs.1700 set on A/c XX4411.',
      'OTP is 221100 for ATM cash withdrawal of Rs.1700 from A/c XX4411.',
      'Rs.1700 could not be withdrawn at ATM from A/c XX4411.',
    ]) {
      test('not: $body', () async {
        final rows = await read('VM-KOTAKB', body);
        expect(rows.where((r) => r.ledgerClass == LedgerClass.spend), isEmpty);
      });
    }
  });

  test('a shop name that opens like an instruction is a payee', () {
    for (final name in [
      'YOU BROADBAND',
      'SUPPORT LOCAL CAFE',
      'CONTACT LENS HUB',
      'CALL A CAB',
      'EXPLORE HOLIDAYS',
      'MANAGE ARTISTS',
    ]) {
      expect(payeeNameFrom(name)?.value, name);
    }
    for (final phrase in [
      'you-Federal Bank',
      'your card',
      'call 18000000000',
      'call us',
      'contact us',
      'contact customer care',
      'support@sample.example',
      'support on the app',
      'manage your Standing Instructions',
      'explore more',
      'explore possibility of it',
    ]) {
      expect(payeeNameFrom(phrase), isNull, reason: phrase);
    }
  });

  group("another person's account is never the user's debit", () {
    for (final body in [
      'Rs 930 debited from a/c XX8890 (KABIR) and credited to a/c XX4411 '
          'Ref 700000000301',
      'Rs 930 transferred by KABIR from a/c XX8890 and credited to a/c XX4411 '
          'Ref 700000000302',
      'Rs 930 sent by KABIR SEN from a/c XX8890 and credited to a/c XX4411 '
          'Ref 700000000303',
    ]) {
      test(body, () async {
        final row = (await read('VM-CANBNK', body)).single;
        expect(row.direction, isNot(Direction.debit));
      });
    }
  });

  group('money sent to someone from the account is spent', () {
    for (final who in ['son', 'landlord', 'tailor']) {
      test(who, () async {
        final row = (await read(
          'VM-YESBNK',
          'INR 310 sent to your $who KABIR via UPI from YES BANK A/c XX4411 '
              'Ref 700000000304',
        )).single;
        expect(row.direction, Direction.debit);
        expect(row.ledgerClass, LedgerClass.spend);
      });
    }
  });

  test('money sent to your account from another is never a debit', () async {
    final rows = await read(
      'VM-CANBNK',
      'Rs 310 sent to your Canara A/c XX4411 from a/c XX8890 of KABIR Ref '
          '700000000308',
    );
    expect(rows.where((r) => r.direction == Direction.debit), isEmpty);
  });

  test('money moved between own accounts waits in review', () async {
    final row = (await read(
      'VM-DBSBNK',
      'INR 1,300.00 sent from your digibank A/c XX4411 to your A/c XX9922 on '
          '03 Dec. Ref 700000000305',
    )).single;
    expect(row.ledgerClass, LedgerClass.needsReview);
  });

  group('a salary or card spend names its payer and counts', () {
    for (final (sender, body, direction, payee) in [
      (
        'VM-AXISBK',
        'INR 58000.00 credited to A/c no. XX4411 on 01-12-26 at 08:00:12 IST. '
            'Info- NEFT/ZZZZ26000001/SAMPLE ORBIT LTD. Avl Bal- INR 70000.00',
        Direction.credit,
        'SAMPLE ORBIT LTD',
      ),
      (
        'VM-UNIONB',
        'Your SB A/c *4411 Credited for Rs:58000.00 on 01-12-2026 09:00:11 by '
            'NEFT SAMPLE ORBIT LTD Avl Bal Rs:70000.00',
        Direction.credit,
        'SAMPLE ORBIT LTD',
      ),
      (
        'VM-INDUSB',
        'Your A/c XX4411 is credited with INR 58,000.00 on 01-12-26 towards '
            'NEFT/ZZZZ26000002/SAMPLE ORBIT LTD. Avl Bal INR 70,000.00',
        Direction.credit,
        'SAMPLE ORBIT LTD',
      ),
      (
        'VM-YESBNK',
        'INR 640.00 spent on YES BANK Card X4411 @SAMPLE BOOKS 03-12-2026 '
            '10:11:12. Avl Lmt INR 9,000.',
        Direction.debit,
        'SAMPLE BOOKS',
      ),
      (
        'VM-AXISBK',
        'Spent INR 640\nAxis Bank Card no. XX4411\n03-12-26 19:20:11 IST\n'
            'SAMPLE BOOKS\nAvl Limit: INR 88000',
        Direction.debit,
        'SAMPLE BOOKS',
      ),
    ]) {
      test(body, () async {
        final row = (await read(sender, body)).single;
        expect(row.direction, direction);
        expect(row.counterparty, payee);
        expect(row.ledgerClass, isNot(LedgerClass.needsReview));
      });
    }
  });

  group('a footer does not hide the payment above it', () {
    for (final (body, payee) in [
      (
        'Rs 320.00 debited from A/c XX4411 on 03-12-26 to KIRANA HUB Ref '
            '700000000306. If txn failed amt will be reversed in 3 days',
        'KIRANA HUB',
      ),
      (
        'EMI of INR 320.00 due on 05-12-26 for Loan XX9911 has been debited '
            'from A/c XX4411. Ref 700000000307',
        null,
      ),
      (
        'INR 320.00 spent using ICICI Bank Card XX4411 on 03-Dec-26 on KIRANA '
            'HUB. Offer: convert to EMI at 14%',
        null,
      ),
      (
        'Rs 320.00 spent on ICICI Bank Card XX4411 on 03-Dec-26 at KIRANA HUB. '
            'To convert your outstanding balance to EMIs SMS EMI',
        'KIRANA HUB',
      ),
      (
        'Rs.320.00 spent on your SBI Credit Card ending 4411 at KIRANAHUB on '
            '03/12/26. Get 10% cashback, T&C apply',
        'KIRANAHUB',
      ),
    ]) {
      test(body, () async {
        final row = (await read('VM-ICICIT', body)).single;
        expect(row.direction, Direction.debit);
        expect(row.ledgerClass, LedgerClass.spend);
        if (payee != null) expect(row.counterparty, payee);
      });
    }
  });

  group('no money moved', () {
    for (final body in [
      'Mandate of Rs 320 towards SAMPLE TV, Acct XX411 revoked successfully; '
          'no autopay executed.',
      'Scam alert! Fraudsters send SMS: Rs 9,320 debited from A/c XX4411 to '
          'win trust.',
      'Request of Rs 320 sent to KABIR from A/c XX4411 via UPI collect.',
    ]) {
      test(body, () async {
        final rows = await read('VM-HDFCBK', body);
        expect(rows.where((r) => r.ledgerClass == LedgerClass.spend), isEmpty);
      });
    }
  });
}
