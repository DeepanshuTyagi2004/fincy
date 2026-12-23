import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/reconcile/cross_channel.dart'
    show narrationCouldBeCash;
import 'package:test/test.dart';

import 'history_archive.dart';
import 'support.dart';

/// What the review of the common bank formats found: nothing a payment says
/// is lost, a failed one never counts, and a typed entry is not counted twice.
void main() {
  final at = DateTime.utc(2026, 12, 3, 13);

  Future<FincyEngine> open([String? bundle, NativeDatabase? on]) async {
    final engine = await FincyEngine.open(
      executor: on ?? NativeDatabase.memory(),
      parserBundleJson: bundle ?? bundleJson(),
      merchantsJson: merchantsJson(),
      shopWordsJson: shopWordsJson(),
      fingerprintKey: List<int>.generate(32, (i) => i),
    );
    addTearDown(engine.close);
    return engine;
  }

  File tempDatabase() {
    final dir = Directory.systemTemp.createTempSync('fincy_typed');
    addTearDown(() => dir.deleteSync(recursive: true));
    return File('${dir.path}/ledger.db');
  }

  IncomingSms sms(String sender, String body, {int id = 1}) => IncomingSms(
    sender: sender,
    body: RawText(body),
    receivedAt: at,
    inboxId: id,
  );

  Future<List<LedgerEntry>> read(String sender, String body) async {
    final engine = await open();
    await engine.ingest([sms(sender, body)]);
    return engine.watchLedger().first;
  }

  bool counts(LedgerEntry r) => r.ledgerClass != LedgerClass.needsReview;

  test('a row that says how it was paid is never cash', () {
    for (final way in ['POS', 'ACH', 'CHQ', 'EMI', 'NEFT']) {
      expect(
        narrationCouldBeCash('$way 4321 ATM ROAD WDL', '633813409040'),
        isFalse,
        reason: way,
      );
      expect(narrationCouldBeCash('$way CASH CORNER', null), isFalse);
    }
    expect(narrationCouldBeCash('ATM WDL SECTOR 12', '633813409040'), isTrue);
    expect(narrationCouldBeCash(null, null), isTrue);
  });

  test('a machine word is cash beside a reference only where it starts', () {
    const reference = '633813409041';
    for (final cash in [
      'ATM WDL SECTOR 9',
      'NFS CASH SECTOR 9',
      'NWD-SECTOR 9',
    ]) {
      expect(narrationCouldBeCash(cash, reference), isTrue, reason: cash);
    }
    for (final cash in [
      'CASH WDL ATM',
      'CASH WITHDRAWAL',
      'TO ATM WDL',
      'BY ATM WDL',
      'TO CASH ATM',
      'SELF ATM CASH',
      'TO WITHDRAWAL TRANSFER ATM',
    ]) {
      expect(narrationCouldBeCash(cash, reference), isTrue, reason: cash);
    }
    expect(narrationCouldBeCash('CASH TEA STALL', reference), isFalse);
    expect(narrationCouldBeCash('TO ATM WDL UPI', reference), isFalse);
    for (final shop in [
      'POS NFS STORES',
      'CHEMIST NFS STORES',
      'SECTOR 9 ATM ROAD DAIRY',
    ]) {
      expect(narrationCouldBeCash(shop, reference), isFalse, reason: shop);
    }
  });

  // Bundles before version 9 held the second of two telling one payment.
  for (final (name, second, spent) in [
    ('another sender code of the bank stays held', 'VM-CBSSBI', 64000),
    ('the same sender counts again', 'VM-SBIUPI', 128000),
  ]) {
    test('a held second telling by $name', () async {
      const paid =
          'Rs 640.00 debited from A/c XX5523 to TARA PILLAI on 03-12-26.';
      final engine = await open();
      final archive = FakeArchive([
        (id: 1, sms: sms('VM-SBIUPI', paid)),
        (
          id: 2,
          sms: IncomingSms(
            sender: second,
            body: RawText('$paid Thank you.'),
            receivedAt: at.add(const Duration(minutes: 12)),
            inboxId: 2,
          ),
        ),
      ]);
      await engine.backfill(archive).drain<void>();
      // As the old app left them: the payee unread, the second one held.
      for (final sql in [
        'UPDATE source_events SET counterparty = NULL',
        'UPDATE transactions SET counterparty = NULL',
        "UPDATE transactions SET ledger_class = 'needsReview' "
            'WHERE id = (SELECT MAX(id) FROM transactions)',
      ]) {
        await engine.database.customStatement(sql);
      }
      await engine.rescan(archive).drain<void>();
      await engine.rescan(archive).drain<void>();
      expect((await engine.monthSummary(2026, 12)).spend.value, spent);
    });
  }

  group('a failed, refunded or promised payment never counts', () {
    for (final (sender, body) in [
      (
        'VM-HDFCBK-S',
        'Money Transfer:Rs 1500.00 from HDFC Bank A/c **7781 on 03-12-26 '
            'to RAVI KUMAR UPI: 633813401041 could not be processed. Please '
            'retry',
      ),
      (
        'VM-HDFCBK-S',
        'Money Transfer:Rs 1500.00 from HDFC Bank A/c **7781 on 03-12-26 '
            'to RAVI KUMAR not completed due to technical issue',
      ),
      (
        'VM-HDFCBK-S',
        'Money Transfer:Rs 1500.00 from HDFC Bank A/c **7781 on 03-12-26 '
            'to RAVI KUMAR UPI: 633813401043 is under process',
      ),
      (
        'VM-HDFCBK-S',
        'Money Transfer:Rs 1500.00 from HDFC Bank A/c **7781 on 03-12-26 '
            'to RAVI KUMAR UPI: 633813401044 timed out. Any debit is refunded '
            'in 3 days',
      ),
      (
        'VM-HDFCBK-S',
        'Money Transfer:Rs 1500.00 from HDFC Bank A/c **7781 on 03-12-26 '
            'to RAVI KUMAR needs your approval. Use OTP 482913',
      ),
      (
        'VM-HDFCBK-S',
        'Money Transfer:Rs 1500.00 from HDFC Bank A/c **7781 on 03-12-26 '
            'to RAVI KUMAR was blocked for your safety. Call 18002586161',
      ),
      (
        'VM-HDFCBK-S',
        'Money Transfer:Rs 1500.00 from HDFC Bank A/c **7781 on 03-12-26 '
            'to RAVI KUMAR on hold. Reply YES to confirm',
      ),
      (
        'VM-HDFCBK-S',
        'Money Transfer: Rs 5000 cashback on transfers from HDFC Bank A/c '
            '**7781 on 03-12-26. T&C',
      ),
      (
        'VM-HDFCBK-S',
        'Beware of SMS like Money Transfer:Rs 1500.00 from HDFC Bank A/c '
            '**7781 on 03-12-26 to RAVI KUMAR UPI: 633813401049. It is fake',
      ),
      (
        'VM-HDFCBK-S',
        'Money Transfer:Rs 1500.00 from HDFC Bank A/c **7781 on 03-12-26 '
            'to RAVI KUMAR - such SMS from unknown numbers are fraud. Do not '
            'click links',
      ),
      (
        'VM-HDFCBK-S',
        'Money Transfer:Rs 1500.00 from HDFC Bank A/c **7781 on 05-12-26 '
            'to RAVI KUMAR set as standing instruction',
      ),
      (
        'VM-HDFCBK-S',
        'INR 2,300.00 deducted from HDFC Bank A/c XX7781 on 05-DEC-26 '
            'towards LIC OF INDIA is due. Keep balance ready',
      ),
      (
        'VM-HDFCBK-S',
        'INR 2,300.00 deducted from HDFC Bank A/c XX7781 towards LIC OF '
            'INDIA refunded to your account on 03-DEC-26',
      ),
      (
        'VM-HDFCBK-S',
        'Mandate set! INR 2,300.00 to be deducted from HDFC Bank A/C No '
            '7781 towards LIC OF INDIA every month UMRN HDFC7000000012345678',
      ),
      (
        'VM-BOBTXN-S',
        'Rs.60.00 Dr. from A/C XXXXXX1234 and Cr. to kirana@ybl. '
            'Ref:633813401056. Txn could not be completed-BOB',
      ),
      (
        'VM-BOBTXN-S',
        'Rs.60.00 Dr. from A/C XXXXXX1234 and Cr. to kirana@ybl. '
            'Ref:633813401057 was refunded on 03-12-26-BOB',
      ),
      (
        'VM-BOBTXN-S',
        'Rs.60.00 Dr. from A/C XXXXXX1234 and Cr. to kirana@ybl. '
            'Ref:633813401058 timed out-BOB',
      ),
      (
        'VM-BOBTXN-S',
        'UPI AutoPay: Rs.199.00 Dr. from A/C XXXXXX1234 and Cr. to '
            'netflix@hdfcbank on 05-12-26 once mandate runs. '
            'Ref:633813401060-BOB',
      ),
      (
        'VM-BOBTXN-S',
        'Rs.60.00 will be Dr. from A/C XXXXXX1234 and Cr. to '
            'netflix@hdfcbank. Ref:633813401061 on 05-12-26-BOB',
      ),
      (
        'VM-CBSSBI-S',
        'Your A/C XXXXX229931 has a debit by transfer of Rs 899.00 on '
            '05/12/26 scheduled for NACH. Maintain balance.-SBI',
      ),
      (
        'VM-CBSSBI-S',
        'Your A/C XXXXX229931 has a debit by transfer of Rs 899.00 on '
            '05/12/26 due. Please maintain balance.-SBI',
      ),
      (
        'VM-CBSSBI-S',
        'Your A/C XXXXX229931 has a debit by transfer of Rs 899.00 on '
            '03/12/26 refunded today.-SBI',
      ),
      (
        'VM-CBSSBI-S',
        'Your A/C XXXXX229931 has credit for upto Rs 5,00,000.00 personal '
            'loan. Apply on YONO by 31/12/26.-SBI',
      ),
      (
        'VM-CBSSBI-S',
        'Your A/C XXXXX229931 has credit for CHQ DEPOSIT of Rs 4,000.00 on '
            '03/12/26 subject to clearing.-SBI',
      ),
      (
        'VM-CBSSBI-S',
        'Your A/C XXXXX229931 has credit for CHQ of Rs 4,000.00 on '
            '03/12/26 dishonoured.-SBI',
      ),
      (
        'VM-CBSSBI-S',
        'Dear Customer, Your A/C XXXXX229931 has been debited by Rs 118.00 '
            'towards annual charges for ATM Card if balance is below limit.-SBI',
      ),
      (
        'VM-IDFCFB-S',
        'Your A/C XXXXXXX1234 is debited by INR 700.00 on 05/12/26 for '
            'NETFLIX mandate. Cancel before then in the app. IDFC FIRST Bank',
      ),
      (
        'VM-IDFCFB-S',
        'Your A/C XXXXXXX1234 is debited by INR 700.00 on 03/12/26 10:20 '
            'but txn did not go through. Refund in 5 days. IDFC FIRST Bank',
      ),
      (
        'VM-IDFCFB-S',
        'Alert: SMS saying Your A/C XXXXXXX1234 is debited by INR 700.00 '
            'on 03/12/26 is fake. IDFC FIRST Bank never asks OTP',
      ),
      (
        'VM-IDFCFB-S',
        'Your A/C XXXXXXX1234 is debited by INR 700.00 on 03/12/26 10:20 '
            'in error and now corrected. IDFC FIRST Bank',
      ),
      (
        'VM-ICICIT-S',
        'ICICI Bank Acct XX771 debited with Rs 900.00 on 03-Dec-26 & Acct '
            'XX432 credited. IMPS:633813401074 could not be completed. Amount '
            'credited back',
      ),
      (
        'VM-ICICIT-S',
        'ICICI Bank Acct XX771 debited with Rs 900.00 on 03-Dec-26 & Acct '
            'XX432 credited. IMPS:633813401075 refunded on 04-Dec-26',
      ),
      (
        'VM-ICICIT-S',
        'ICICI Bank Acct XX771 debited with Rs 900.00 on 05-Dec-26 & Acct '
            'XX432 credited. IMPS:633813401076 is a scheduled transfer',
      ),
      (
        'VM-ICICIT-S',
        'Use OTP 482913 to pay. ICICI Bank Acct XX771 debited with Rs '
            '900.00 on 03-Dec-26 & Acct XX432 credited. IMPS:633813401077',
      ),
      (
        'AX-AXISBK-S',
        'INR 5000.00 debited\nA/c no. XX4412\n03-12-26, 10:20:11\n'
            'MOB/TPFT/RAMESH S/8890\nTransaction could not be completed\nAxis '
            'Bank',
      ),
      (
        'AX-AXISBK-S',
        'INR 5000.00 debited\nA/c no. XX4412\n03-12-26, 10:20:11\n'
            'MOB/TPFT/RAMESH S/8890\nRefunded on 04-12-26\nAxis Bank',
      ),
      (
        'AX-AXISBK-S',
        'INR 5000.00 debited\nA/c no. XX4412\n03-12-26, 10:20:11\n'
            'MOB/TPFT/RAMESH S/8890\nReversal credited\nAxis Bank',
      ),
      (
        'VM-CENTBK-S',
        'A/c XX1234 debited by Rs.60.00 and A/c XX8890 credited subject to '
            'your approval-CBoI',
      ),
      (
        'VM-CENTBK-S',
        'A/c XX1234 debited by Rs.60.00 A/c XX8890 credited (UPI Ref no '
            '633813401082) timed out, money will come back-CBoI',
      ),
      (
        'VM-IDBIBK-S',
        'IDBI Bank A/C NN1234 debited for Rs 60.00 on 05-12-26 for mandate '
            'NETFLIX. Cancel in app',
      ),
      (
        'VM-IDBIBK-S',
        'IDBI Bank A/C NN1234 debited for Rs 60.00 on 03-12-26 could not '
            'be completed',
      ),
      (
        'VM-IDBIBK-S',
        'IDBI Bank A/C NN1234 credited for Rs 60.00 on 03-12-26 only after '
            'KYC. Update now',
      ),
      (
        'VM-IDBIBK-S',
        'IDBI Bank A/C NN1234 is credited for Rs 5,000 on 1st txn as '
            'cashback offer! T&C apply',
      ),
      (
        'VM-BOBTXN-S',
        'Rs.60.00 Cr. to A/C XXXXXX1234 and Dr. from kirana@ybl. '
            'Ref:633813401090-BOB',
      ),
      (
        'VM-HDFCBK-S',
        'Money Transfer:Rs 1500.00 from HDFC Bank A/c **7781 on 03-12-26 '
            'to self A/c XX8890 UPI: 633813401091',
      ),
    ]) {
      test(body, () async {
        final rows = (await read(sender, body)).where(counts);
        // A move to the user's own account may be a credit, never a debit.
        expect(
          body.contains('Cr. to A/C')
              ? rows.where((r) => r.direction == Direction.debit)
              : rows,
          isEmpty,
        );
      });
    }
  });

  group('closing words do not undo a completed payment', () {
    for (final (sender, body) in [
      (
        'VM-IDFCFB',
        'Your A/C XXXXXXX1234 is debited by INR 1500.00 on 03/12/26 towards '
            'BAJAJ FINANCE. RRN 633813409050. Next EMI is due on 03/01/27',
      ),
      (
        'VM-IDFCFB',
        'Your A/C XXXXXXX1234 is debited by INR 1500.00 on 03/12/26 to '
            'NETFLIX. RRN 633813409051. Cancel in app',
      ),
      (
        'VM-CBSSBI',
        'Your A/C XXXXX229931 has a debit by transfer of Rs 1500.00 on '
            '03/12/26 to KIRAN S. Do not click on suspicious links.-SBI',
      ),
      (
        'VM-CBSSBI',
        'Your A/C XXXXX229931 has credit for BY SALARY of Rs 1500.00 on '
            '03/12/26. Bal is subject to clearing.-SBI',
      ),
      (
        'VM-HDFCBK',
        'Money Transfer:Rs 1500.00 from HDFC Bank A/c **7781 on 03-12-26 to '
            'KIRAN S UPI: 633813409052\nIf txn timed out at merchant, call us',
      ),
      (
        'VM-IDFCFB',
        'Your A/C XXXXXXX1234 is debited by INR 1500.00 on 03/12/26 to '
            'KIRAN S, if under process call us',
      ),
    ]) {
      test(body, () async {
        final row = (await read(sender, body)).single;
        expect(counts(row), isTrue);
      });
    }

    test('a payment only said to be due waits for the user', () async {
      final row = (await read(
        'VM-HDFCBK',
        'INR 2,300.00 deducted from HDFC Bank A/c XX7781 on 05-DEC-26 '
            'towards LIC OF INDIA is due. Keep balance ready',
      )).single;
      expect(counts(row), isFalse);
    });

    // A weak word beside the amount leaves it to the generic reading.
    test('a weak word beside the amount never drops the message', () async {
      final row = (await read(
        'VM-IDFCFB',
        'Your A/C XXXXXXX1234 is debited by INR 1500.00 on 03/12/26 to '
            'KIRAN S in error entry of UPI Ref 633813409053',
      )).single;
      expect(row.accountLast4, '1234');
    });
  });

  group('what follows the alert is kept', () {
    // (message, direction, account, payee, reference)
    for (final (sender, body, direction, account, payee, reference) in [
      (
        'VM-IDFCFB-S',
        'Your A/C XXXXXXX1234 is debited by INR 500.00 on 03/12/26 towards '
            'UPI to KIRANA STORE. RRN 633813401092. Funds in hand now INR '
            '4,321.50 at IDFC FIRST',
        Direction.debit,
        '1234',
        'KIRANA STORE',
        '633813401092',
      ),
      (
        'VM-IDFCFB-S',
        'Your A/C XXXXXXX1234 is debited by INR 500.00 on 03/12/26 to '
            'KIRANA STORE. UPI Ref 633813401093',
        Direction.debit,
        '1234',
        'KIRANA STORE',
        '633813401093',
      ),
      (
        'VM-IDFCFB-S',
        'Your A/C XXXXXXX1234 is debited by INR 500.00 on 03/12/26 for ATM '
            'withdrawal. Funds in hand now INR 4,321.50 at IDFC FIRST',
        Direction.debit,
        '1234',
        null,
        null,
      ),
      (
        'VM-IDFCFB-S',
        'Your A/C XXXXXXX1234 is debited by INR 500.00 on 03/12/26 towards '
            'NACH BAJAJ FINANCE LTD. Funds in hand now INR 4,321.50 at IDFC '
            'FIRST',
        Direction.debit,
        '1234',
        null,
        null,
      ),
      (
        'VM-IDFCFB-S',
        'Your A/C XXXXXXX1234 is debited by INR 500.00 on 03/12/26 & A/C '
            'XX8890 credited. IMPS Ref 633813401096',
        Direction.debit,
        '1234',
        null,
        '633813401096',
      ),
      (
        'VM-IDBIBK-S',
        'IDBI Bank A/C NN1234 debited for Rs 500.00 on 03-12-26 to KIRANA '
            'STORE UPI Ref 633813401097',
        Direction.debit,
        '1234',
        'KIRANA STORE',
        '633813401097',
      ),
      (
        'VM-IDBIBK-S',
        'IDBI Bank A/C NN1234 debited for Rs 500.00 on 03-12-26 towards '
            'ATM withdrawal. Bal Rs 900.00',
        Direction.debit,
        '1234',
        null,
        null,
      ),
      (
        'VM-IDBIBK-S',
        'IDBI Bank A/C NN1234 credited for Rs 500.00 on 03-12-26 from '
            'KIRAN S. UPI Ref 633813401099',
        Direction.credit,
        '1234',
        'KIRAN S',
        '633813401099',
      ),
      (
        'VM-CBSSBI-S',
        'Your A/C XXXXX229931 has a debit by transfer of Rs 500.00 on '
            '03/12/26 to KIRAN S. Ref 633813401100. Funds in hand now stand at '
            'Rs 4,321.50, visit your branch for queries -SBI',
        Direction.debit,
        '9931',
        'KIRAN S',
        '633813401100',
      ),
      (
        'VM-CBSSBI-S',
        'Your A/C XXXXX229931 has a debit by transfer of Rs 500.00 on '
            '03/12/26 towards LIC PREMIUM. Funds in hand now stand at Rs '
            '4,321.50, visit your branch for queries -SBI',
        Direction.debit,
        '9931',
        null,
        null,
      ),
      (
        'VM-CENTBK-S',
        'A/c XX1234 debited by Rs. 500.00 and A/c XX8890 credited to KIRAN '
            'S (UPI Ref no 633813401102)-CBoI',
        Direction.debit,
        '1234',
        'KIRAN S',
        '633813401102',
      ),
      (
        'VM-CENTBK-S',
        'A/c XX1234 debited by Rs. 500.00 Total Bal: Rs. 900.00 CR. A/c '
            'XX8890 credited. UPI Ref no 633813401103-CBoI',
        Direction.debit,
        '1234',
        null,
        '633813401103',
      ),
      (
        'VM-HDFCBK-S',
        'Money Transfer:Rs 500.00 from HDFC Bank A/c **7781 on 03-12-26 to '
            'a/c **8890 UPI: 633813401104 Not you? Call 18002586161',
        Direction.debit,
        '7781',
        null,
        null,
      ),
      (
        'VM-CBSSBI-S',
        'Your A/C XXXXX229931 has credit for BY TRANSFER of Rs 500.00 on '
            '03/12/26. Funds in hand now stand at Rs 4,321.50, visit your '
            'branch for queries -SBI',
        Direction.credit,
        '9931',
        null,
        null,
      ),
      (
        'VM-CBSSBI-S',
        'Your A/C XXXXX229931 has credit for reversal of Rs 500.00 on '
            '03/12/26. Funds in hand now stand at Rs 4,321.50, visit your '
            'branch for queries -SBI',
        Direction.credit,
        '9931',
        null,
        null,
      ),
      (
        'VM-CBSSBI-S',
        'Your A/C XXXXX229931 has credit for REFUND of Rs 500.00 on '
            '03/12/26. Funds in hand now stand at Rs 4,321.50, visit your '
            'branch for queries -SBI',
        Direction.credit,
        '9931',
        null,
        null,
      ),
    ]) {
      test(body, () async {
        final engine = await open();
        await engine.ingest([sms(sender, body)]);
        final row = (await engine.watchLedger().first).single;
        expect(row.direction, direction);
        expect(row.accountLast4, account);
        if (payee != null) expect(row.counterparty, payee);
        if (reference != null) {
          final stored = await engine.database
              .customSelect('SELECT reference FROM transactions')
              .getSingle();
          expect(stored.read<String?>('reference'), reference);
        }
      });
    }
  });

  test('a payee written after the date is kept, with its category', () async {
    final row = (await read(
      'VM-IDFCFB',
      'Your A/C XXXXXXX1234 is debited by INR 1500.00 on 03/12/26 to SWIGGY. '
          'UPI Ref 633813409001',
    )).single;
    expect(row.counterparty, 'SWIGGY');
    expect(row.category, 'food');
  });

  test('a payee that reads like a failure is a shop', () async {
    final row = (await read(
      'VM-HDFCBK',
      'Money Transfer:Rs 1500.00 from HDFC Bank A/c **7781 on 03-12-26 to '
          'RETURNED GOODS CO UPI: 633813409002',
    )).single;
    expect(counts(row), isTrue);
  });

  group('not masked, or worded another way', () {
    for (final (sender, body, direction, amount) in [
      (
        'VM-HDFCBK',
        'PAYMENT ALERT!\nINR 2300.00 deducted from HDFC Bank A/C No 7781 towards LIC OF INDIA UMRN: HDFC7000000012345678',
        Direction.debit,
        230000,
      ),
      (
        'AX-AXISBK',
        'INR 5000.00 debited from A/c no. XX4412 on 03-12-2026 at 10:20:11 IST. Info- MOB/TPFT/RAMESH S/XX8890. Avl Bal INR 900.00',
        Direction.debit,
        500000,
      ),
      (
        'VM-ICICIT',
        'ICICI Bank Account XX771 is debited with INR 6,000.00 on 03-Dec-26 & Acct XX432 is credited. IMPS 633813409003.',
        Direction.debit,
        600000,
      ),
      (
        'VM-ICICIT',
        'ICICI Bank Acct XX771 debited with Rs 6,000.00 on 03-Dec-26; Acct XX432 credited. IMPS:633813409004.',
        Direction.debit,
        600000,
      ),
      (
        'VM-IDFCFB',
        'Your A/C XXXXXXX1234 is credited by INR 713.45 on 03/12/26 10:20. '
            'as noted in records of IDFC FIRST Bank',
        Direction.credit,
        71345,
      ),
      (
        'VM-CBSSBI',
        'Your A/C XXXXX229931 has a debit by NACH of Rs 899.00 on 03/12/26.',
        Direction.debit,
        89900,
      ),
      (
        'VM-IDBIBK',
        'IDBI Bank A/C NN1234 debited INR 60.00 Det:UPI-633813409005-KIRANA. Bal INR 900.00',
        Direction.debit,
        6000,
      ),
      (
        'VM-CENTBK',
        'A/c X1234 debited by Rs.60.00 Total Bal Rs.900.00 CR on 03-12-26 A/c X8890 credited UPI:633813409006 -Central Bank of India',
        Direction.debit,
        6000,
      ),
      (
        'VM-CENTBK',
        'A/c XX1234 debited by Rs. 60.00 Total Bal: Rs. 900.00 CR Clr Bal: Rs. 900.00 CR. A/c XX8890 credited (UPI Ref no 633813409007)',
        Direction.debit,
        6000,
      ),
    ]) {
      test(body, () async {
        final row = (await read(sender, body)).single;
        expect((counts(row), row.direction), (true, direction));
        expect(row.amount, Paise(amount));
      });
    }
  });

  test('a word for how money came is no payer', () async {
    for (final (word, hint) in [
      ('ACHCr', null),
      ('TRANSFER', null),
      ('CASH', null),
      ('CASH DEPOSIT SELF', null),
      ('CHQ', null),
      ('REFUND', 'refund'),
      ('BY SALARY', 'salary'),
      ('INTEREST CREDIT', 'interest'),
    ]) {
      final row = (await read(
        'VM-CBSSBI',
        'Your A/C XXXXX229931 has credit for $word of Rs 210.00 on 03/12/26.',
      )).single;
      expect(counts(row), isTrue, reason: word);
      if (hint == null || hint == 'refund') {
        expect(row.counterparty, isNull, reason: word);
      }
      if (hint != null) expect(row.category, hint, reason: word);
    }
  });

  group('a rescan never takes back what is stored', () {
    // A later bundle with a template that reads only the amount and account.
    String bare() {
      final json = jsonDecode(bundleJson()) as Map<String, Object?>;
      (json['templates']! as List<Object?>).insert(0, {
        'id': 'bare',
        'rev': 1,
        'bank': 'Kotak',
        'senders': ['KOTAKB'],
        'direction': 'debit',
        'method': 'other',
        'pattern':
            r'Rs\.(?<amount>\d+) (?:withdrawn|sent) from A/c XX(?<account>\d{4})',
      });
      return jsonEncode({...json, 'version': (json['version']! as int) + 1});
    }

    for (final (name, body, payee) in [
      (
        'the cash mark',
        'Rs.2500 withdrawn from A/c XX2201 at KOTAK ATM on 03-12-26.',
        null,
      ),
      (
        'the payee and reference',
        'Rs.2500 sent from A/c XX2201 to KIRAN S on 03-12-26. UPI Ref '
            '633813409020',
        'KIRAN S',
      ),
    ]) {
      test(name, () async {
        final file = tempDatabase();
        final old = await open(null, NativeDatabase(file));
        final archive = FakeArchive([(id: 1, sms: sms('VM-KOTAKB', body))]);
        await old.backfill(archive).drain<void>();
        final before = (await old.watchLedger().first).single;
        await old.close();
        final engine = await open(bare(), NativeDatabase(file));
        await engine.rescan(archive).drain<void>();
        final row = (await engine.watchLedger().first).single;
        expect((counts(before), counts(row)), (true, true));
        expect(row.counterparty, payee);
        final stored = await engine.database
            .customSelect('SELECT reference FROM transactions')
            .getSingle();
        expect(
          stored.read<String?>('reference'),
          payee == null ? null : '633813409020',
        );
      });
    }
  });

  group('a typed entry and a rescan', () {
    // The bundle before these templates.
    String before() {
      final json = jsonDecode(bundleJson()) as Map<String, Object?>;
      (json['templates']! as List<Object?>).removeWhere(
        (t) => (t! as Map<String, Object?>)['guarded'] == true,
      );
      final classifier = json['classifier']! as Map<String, Object?>;
      (classifier['debitWords']! as List<Object?>).removeWhere(
        (w) => (w! as String).contains('money transfer'),
      );
      return jsonEncode({...json, 'version': 10});
    }

    const dropped =
        'Money Transfer:Rs 640.00 from HDFC Bank A/c **5521 on 03-12-26 to '
        'TARA PILLAI';
    const heldThen =
        'Your A/C XXXXX5523 has a debit by transfer of Rs 640.00 on '
        '03/12/26.';

    Future<(FincyEngine, FakeArchive)> readBefore(
      List<(String, String)> messages, [
      Future<void> Function(FincyEngine)? then,
    ]) async {
      final file = tempDatabase();
      final old = await open(before(), NativeDatabase(file));
      final archive = FakeArchive([
        for (final (i, (sender, body)) in messages.indexed)
          (id: i + 1, sms: sms(sender, body, id: i + 1)),
      ]);
      await old.backfill(archive).drain<void>();
      await then?.call(old);
      await old.close();
      return (await open(null, NativeDatabase(file)), archive);
    }

    Future<int> type(FincyEngine engine, [Duration after = Duration.zero]) =>
        engine.addManualExpense(
          amount: const Paise(64000),
          occurredAt: at.add(after),
          label: 'Tara',
        );

    Future<int> spend(FincyEngine engine) async =>
        (await engine.monthSummary(2026, 12)).spend.value;

    for (final (name, sender, body) in [
      ('a dropped message', 'VM-HDFCBK', dropped),
      ('a held row', 'VM-SBIINB', heldThen),
    ]) {
      test('$name is held beside it, on every rescan', () async {
        final (engine, archive) = await readBefore([(sender, body)]);
        await type(engine, const Duration(hours: 20));
        await engine.rescan(archive).drain<void>();
        expect(await spend(engine), 64000);
        await engine.rescan(archive).drain<void>();
        expect(await spend(engine), 64000);
        final held = (await engine.watchLedger().first).singleWhere(
          (r) => !counts(r),
        );
        await engine.confirmLooksRight(held.id);
        await engine.rescan(archive).drain<void>();
        expect(await spend(engine), 128000);
      });

      test('$name counts beside an entry of another day', () async {
        final (engine, archive) = await readBefore([(sender, body)]);
        await type(engine, const Duration(days: 3));
        await engine.rescan(archive).drain<void>();
        expect(await spend(engine), 128000);
      });
    }

    test('an alert with no direction before is held beside it', () async {
      final (engine, archive) = await readBefore([
        (
          'VM-CENTBK',
          'A/c XX1234 debited by Rs. 640.00 Total Bal: Rs. 900.00 CR. A/c '
              'XX8890 credited (UPI Ref no 633813409060)-CBoI',
        ),
      ], type);
      await engine.rescan(archive).drain<void>();
      expect(await spend(engine), 64000);
      await engine.rescan(archive).drain<void>();
      expect(await spend(engine), 64000);
    });

    test('one typed entry holds one payment', () async {
      final (engine, archive) = await readBefore([
        ('VM-HDFCBK', '$dropped UPI: 633813409011'),
        ('VM-HDFCBK', '$dropped UPI: 633813409012'),
      ], type);
      await engine.rescan(archive).drain<void>();
      expect(await spend(engine), 128000);
    });

    Future<int> count(FincyEngine engine, String sql) async =>
        (await engine.database.customSelect(sql).getSingle()).read<int>('n');

    test('the hold is no decision of the user', () async {
      final (engine, archive) = await readBefore([
        ('VM-HDFCBK', dropped),
      ], type);
      final before = await count(
        engine,
        'SELECT COUNT(*) AS n FROM user_decisions',
      );
      await engine.rescan(archive).drain<void>();
      expect(await spend(engine), 64000);
      expect(
        await count(engine, 'SELECT COUNT(*) AS n FROM user_decisions'),
        before,
      );
    });

    test('deleting the typed entry leaves the payment held', () async {
      late int typed;
      final (engine, archive) = await readBefore([
        ('VM-SBIINB', heldThen),
      ], (old) async => typed = await type(old));
      await engine.rescan(archive).drain<void>();
      expect(await engine.deleteManualEntry(typed), DeleteEntryResult.deleted);
      await engine.rescan(archive).drain<void>();
      expect(await spend(engine), 0);
      final held = (await engine.watchLedger().first).single;
      await engine.confirmLooksRight(held.id);
      expect(await spend(engine), 64000);
    });

    test('a deleted entry or payment holds nothing afterwards', () async {
      late int typed;
      final (engine, archive) = await readBefore([
        ('VM-HDFCBK', '$dropped UPI: 633813409011'),
      ], (old) async => typed = await type(old));
      await engine.rescan(archive).drain<void>();
      await engine.deleteManualEntry(typed);
      // A new entry stands for another payment, whatever the old one held.
      await type(engine);
      final more = FakeArchive([
        (id: 2, sms: sms('VM-HDFCBK', '$dropped UPI: 633813409012', id: 2)),
        (id: 1, sms: sms('VM-HDFCBK', '$dropped UPI: 633813409011')),
      ]);
      await engine.rescan(more).drain<void>();
      expect(await spend(engine), 64000);
      expect((await engine.watchLedger().first).where(counts), hasLength(1));
    });

    test('delete all data forgets the holds', () async {
      final (engine, archive) = await readBefore([
        ('VM-HDFCBK', dropped),
      ], type);
      await engine.rescan(archive).drain<void>();
      const holds =
          "SELECT COUNT(*) AS n FROM cursors WHERE name LIKE 'typed_hold:%'";
      expect(await count(engine, holds), 1);
      await engine.wipe();
      expect(await count(engine, holds), 0);
    });

    // An older app stored no reference: the rescan makes the row again.
    test('a payment that counted stays counted when made again', () async {
      const paid =
          'Rs 640.00 debited from A/c XX5521 to VPA tara@okaxis on 03-12-26. '
          'UPI Ref 633813409031';
      final (engine, archive) = await readBefore([('VM-YESBNK', paid)], (
        old,
      ) async {
        expect(await spend(old), 64000);
        await type(old);
        for (final table in ['source_events', 'transactions']) {
          await old.database.customStatement(
            'UPDATE $table SET reference = NULL',
          );
        }
      });
      final first = (await engine.watchLedger().first)
          .where((r) => r.upiId != null)
          .single;
      await engine.rescan(archive).drain<void>();
      final again = (await engine.watchLedger().first)
          .where((r) => r.upiId != null)
          .single;
      expect(again.id, isNot(first.id));
      expect(counts(again), isTrue);
      expect(await spend(engine), 128000);
      await engine.rescan(archive).drain<void>();
      expect(await spend(engine), 128000);
    });

    test('entries typed with the account keep counting', () async {
      final (engine, archive) = await readBefore([('VM-HDFCBK', dropped)], (
        old,
      ) async {
        for (var i = 0; i < 2; i++) {
          await old.addManualExpense(
            amount: const Paise(64000),
            occurredAt: at,
            label: 'Tara',
            bank: 'HDFC',
            accountLast4: '5521',
          );
        }
      });
      await engine.rescan(archive).drain<void>();
      expect(await spend(engine), 128000);
      await engine.rescan(archive).drain<void>();
      expect(await spend(engine), 128000);
    });

    test('a new message beside a typed entry counts', () async {
      final engine = await open();
      await type(engine);
      await engine.ingest([sms('VM-HDFCBK', dropped)]);
      expect(await spend(engine), 128000);
    });
  });
}
