import 'package:drift/native.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:test/test.dart';

import 'support.dart';

/// Common bank alerts that count from the first day, and their near misses.
void main() {
  Future<List<LedgerEntry>> read(String code, String body) async {
    final engine = await FincyEngine.open(
      executor: NativeDatabase.memory(),
      parserBundleJson: bundleJson(),
      merchantsJson: merchantsJson(),
      shopWordsJson: shopWordsJson(),
      fingerprintKey: List<int>.generate(32, (i) => i),
    );
    addTearDown(engine.close);
    await engine.ingest([
      IncomingSms(
        sender: 'VM-$code',
        body: RawText(body),
        receivedAt: DateTime.utc(2026, 12, 9, 10),
      ),
    ]);
    return engine.watchLedger().first;
  }

  Iterable<LedgerEntry> counted(List<LedgerEntry> rows) =>
      rows.where((r) => r.ledgerClass != LedgerClass.needsReview);

  group('counts', () {
    // (name, sender, message, amount in paise, direction, account, payee)
    for (final (name, code, body, paise, direction, account, payee) in [
      (
        'HDFC money transfer',
        'HDFCBK',
        'Money Transfer:Rs 640.00 from HDFC Bank A/c **5521 on 09-12-26 to '
            'TARA PILLAI UPI: 640812000001\nNot you? Ring the bank',
        64000,
        Direction.debit,
        '5521',
        'TARA PILLAI',
      ),
      (
        'HDFC money transfer on several lines, no reference',
        'HDFCBN',
        'Money Transfer:Rs 75 from\nHDFC Bank A/c **5521\non 09-12-26 to '
            'GREEN LEAF CAFE\nAvl bal Rs 900',
        7500,
        Direction.debit,
        '5521',
        'GREEN LEAF CAFE',
      ),
      (
        'BoB to a UPI id',
        'BOBTXN',
        'Rs.640 Dr. from A/C XXXXXX5522 and Cr. to tara.p@okbank. '
            'Ref:640812000002. AvlBal:Rs410.00 -BoB',
        64000,
        Direction.debit,
        '5522',
        null,
      ),
      (
        'SBI debit by transfer',
        'SBIINB',
        'Your A/C XXXXX5523 has a debit by transfer of Rs 410.00 on 09/12/26. '
            'Money left is shown in your passbook app, do check it. -SBI',
        41000,
        Direction.debit,
        '5523',
        null,
      ),
      (
        'SBI credit for',
        'CBSSBI',
        'Your A/C XXXXX5523 has credit for BY SALARY of Rs 42,000.00 on '
            '09/12/26. Your passbook app shows the money left, do check. -SBI',
        4200000,
        Direction.credit,
        '5523',
        'SALARY',
      ),
      (
        'SBI annual fee as a debit by',
        'SBIINB',
        'Your A/C XXXXX5523 has a debit by ATM card annual fee of Rs 147.50 '
            'on 09/12/26. -SBI',
        14750,
        Direction.debit,
        '5523',
        null,
      ),
      (
        'SBI annual charges',
        'SBIBNK',
        'Your A/c XX5523 has been debited by Rs 236.00 on 09/12/26 towards '
            'debit card annual maintenance charges. -SBI',
        23600,
        Direction.debit,
        '5523',
        null,
      ),
      (
        'IDFC debit by INR',
        'IDFCFB',
        'Your A/C XXXXXXX5524 is debited by INR 640.00 on 09/12/26 14:05. '
            'Money left is in the IDFC FIRST Bank app, please check it there.',
        64000,
        Direction.debit,
        '5524',
        null,
      ),
      (
        'ICICI IMPS',
        'ICICIT',
        'ICICI Bank Acct XX525 debited with Rs 640.00 on 09-Dec-26 & Acct '
            'XX901 is credited. IMPS: 640812000004. Call us to dispute',
        64000,
        Direction.debit,
        '525',
        null,
      ),
      (
        'Axis third party transfer',
        'AXISBK',
        'INR 640.00 debited\nA/c no. XX5526\n09-12-26, 14:05:00\n'
            'MOB/TPFT/TARA PILLAI/7012\nBlock UPI if not you',
        64000,
        Direction.debit,
        '5526',
        'TARA PILLAI',
      ),
      (
        'HDFC towards LIC',
        'HDFCBK',
        'UPDATE: INR 3,150.00 deducted from HDFC Bank A/c XX5521 on '
            '09-DEC-26 towards LIC OF INDIA PREMIUM. Avl bal INR 700.00',
        315000,
        Direction.debit,
        '5521',
        'LIC OF INDIA PREMIUM',
      ),
      (
        'Central Bank two accounts',
        'CENTBK',
        'A/c XX5527 debited by Rs. 640.00 Total Bal: Rs 100.00 CR. A/c XX9012 '
            'credited -CBoI',
        64000,
        Direction.debit,
        '5527',
        null,
      ),
      (
        'IDBI debit',
        'IDBIBK',
        'IDBI Bank A/C NN5528 debited for Rs 640.00 on 09-12-26 14:05. Bal '
            'Rs 100.00',
        64000,
        Direction.debit,
        '5528',
        null,
      ),
      (
        'IDBI credit',
        'IDBIBK',
        'IDBI Bank A/C NN5528 credited for Rs 640.00 on 09-12-26 14:05. Bal '
            'Rs 740.00',
        64000,
        Direction.credit,
        '5528',
        null,
      ),
      (
        'transfer to an account from another',
        'HDFCBK',
        'INR 640 transferred to a/c XX9012 from A/c XX5521',
        64000,
        Direction.debit,
        '5521',
        null,
      ),
    ]) {
      test(name, () async {
        final rows = await read(code, body);
        // The last has no payee or reference: held, but under the right
        // account.
        final row = name.startsWith('transfer to')
            ? rows.single
            : counted(rows).single;
        expect(row.amount, Paise(paise));
        expect(row.direction, direction);
        expect(row.accountLast4, account);
        if (payee != null) expect(row.counterparty, payee);
      });
    }
  });

  group('a payment channel is no payer', () {
    for (final channel in [
      'NEFT',
      'IMPS',
      'RTGS',
      'UPI',
      'TRANSFER',
      'CASH',
      'CHEQUE',
      'BY NEFT TRANSFER',
    ]) {
      test(channel, () async {
        final row = counted(
          await read(
            'SBIINB',
            'Your A/C XXXXX5523 has credit for $channel of Rs 1,300.00 on '
                '09/12/26. -SBI',
          ),
        ).single;
        expect(row.direction, Direction.credit);
        expect(row.amount, const Paise(130000));
        expect(row.counterparty, isNull);
      });
    }
  });

  test('BoB keeps the UPI id a payment went to', () async {
    final row = counted(
      await read(
        'BOBTXN',
        'Rs.640 Dr. from A/C XXXXXX5522 and Cr. to tara.stores@ybl. '
            'Ref:640812000021 -BoB',
      ),
    ).single;
    expect(row.upiId, 'tara.stores@ybl');
  });

  group('never counts', () {
    for (final (code, body) in [
      // HDFC money transfer
      (
        'HDFCBK',
        'Money Transfer:Rs 640.00 from HDFC Bank A/c **5521 on 09-12-26 to '
            'TARA PILLAI has failed',
      ),
      (
        'HDFCBK',
        'Money Transfer:Rs 640.00 from HDFC Bank A/c **5521 on 09-12-26 to '
            'TARA PILLAI UPI: 640812000001 is pending',
      ),
      (
        'HDFCBK',
        'Money Transfer:Rs 640.00 from HDFC Bank A/c **5521 on 09-12-26 to '
            'TARA PILLAI was declined',
      ),
      (
        'HDFCBK',
        'Money Transfer:Rs 640.00 from HDFC Bank A/c **5521 will be done on '
            '10-12-26 to TARA PILLAI',
      ),
      (
        'HDFCBK',
        'Request for Money Transfer:Rs 640.00 from HDFC Bank A/c **5521 on '
            '09-12-26 to TARA PILLAI',
      ),
      (
        'HDFCBK',
        '482913 is your OTP for Money Transfer:Rs 640.00 from HDFC Bank A/c '
            '**5521 on 09-12-26 to TARA PILLAI',
      ),
      (
        'HDFCBK',
        'Money Transfer offer: get 5% cashback when you send Rs 640 from '
            'HDFC Bank A/c **5521',
      ),
      // BoB
      (
        'BOBTXN',
        'Rs.640 will be Dr. from A/C XX5522 and Cr. to tara.p@okbank on '
            '10-12-26. Ref:640812000002',
      ),
      (
        'BOBTXN',
        'Request: Rs.640 Dr. from A/C XX5522 and Cr. to tara.p@okbank on '
            'approval. Ref:640812000002',
      ),
      (
        'BOBTXN',
        'Rs.640 Dr. from A/C XX5522 and Cr. to tara.p@okbank. '
            'Ref:640812000002 failed, amount reversed',
      ),
      (
        'BOBTXN',
        'Rs.640 Dr. from A/C XX5522 and Cr. to A/c XX9012. Ref:640812000003 '
            'is declined',
      ),
      (
        'BOBTXN',
        'OTP 482913 for Rs.640 Dr. from A/C XX5522 and Cr. to A/c XX9012',
      ),
      // SBI
      (
        'SBIINB',
        'Your A/C XXXXX5523 will have a debit by transfer of Rs 410.00 on '
            '10/12/26. -SBI',
      ),
      (
        'SBIINB',
        'Your request: A/C XXXXX5523 has a debit by transfer of Rs 410.00 on '
            '09/12/26 is pending approval',
      ),
      (
        'SBIINB',
        'Your A/C XXXXX5523 has a debit by transfer of Rs 410.00 on '
            '09/12/26. Transaction failed and reversed',
      ),
      (
        'SBIINB',
        'Your A/C XXXXX5523 has pre-approved credit for a loan of Rs '
            '42,000.00. Apply now',
      ),
      (
        'SBIINB',
        'Your A/C XXXXX5523 has credit for BY SALARY of Rs 42,000.00 on '
            '09/12/26 which was returned',
      ),
      (
        'SBIINB',
        'Annual maintenance charges of Rs 236.00 will be debited from your '
            'A/c XX5523 on 10/12/26',
      ),
      // IDFC
      (
        'IDFCFB',
        'Your A/C XXXXXXX5524 is debited by INR 640.00 on 09/12/26 14:05 has '
            'been declined',
      ),
      (
        'IDFCFB',
        'Your A/C XXXXXXX5524 will be debited by INR 640.00 on 10/12/26',
      ),
      (
        'IDFCFB',
        'If your A/C XXXXXXX5524 is debited by INR 640.00 without your '
            'knowledge, call us',
      ),
      // ICICI
      (
        'ICICIT',
        'ICICI Bank Acct XX525 debited with Rs 640.00 on 09-Dec-26 & Acct '
            'XX901 is credited. IMPS: 640812000004 - this one failed, sorry',
      ),
      (
        'ICICIT',
        'ICICI Bank Acct XX525 will be debited with Rs 640.00 on 10-Dec-26 & '
            'Acct XX901 is credited. IMPS: 640812000004',
      ),
      (
        'ICICIT',
        'Collect request: ICICI Bank Acct XX525 to be debited with Rs 640.00 '
            'once you approve',
      ),
      // Axis
      (
        'AXISBK',
        'INR 640.00 to be debited\nA/c no. XX5526\n10-12-26, 14:05:00\n'
            'MOB/TPFT/TARA PILLAI/7012',
      ),
      (
        'AXISBK',
        'INR 640.00 debited\nA/c no. XX5526\n09-12-26, 14:05:00\n'
            'MOB/TPFT/TARA PILLAI/7012\nTransaction failed',
      ),
      (
        'AXISBK',
        'OTP is 482913 for INR 640.00 MOB/TPFT/TARA PILLAI from A/c XX5526',
      ),
      // LIC
      (
        'HDFCBK',
        'INR 3,150.00 will be deducted from HDFC Bank A/c XX5521 on '
            '10-DEC-26 towards LIC OF INDIA PREMIUM',
      ),
      (
        'HDFCBK',
        'INR 3,150.00 deducted from HDFC Bank A/c XX5521 on 09-DEC-26 towards '
            'LIC OF INDIA PREMIUM has been reversed',
      ),
      (
        'HDFCBK',
        'Your LIC premium of INR 3,150.00 is due. Get it deducted from HDFC '
            'Bank A/c XX5521 towards LIC, apply now',
      ),
      // Central
      (
        'CENTBK',
        'A/c XX5527 will be debited by Rs. 640.00 and A/c XX9012 credited on '
            '10-12-26',
      ),
      (
        'CENTBK',
        'A/c XX5527 debited by Rs. 640.00 Total Bal: Rs 100.00 CR. A/c XX9012 '
            'credited. Transaction unsuccessful',
      ),
      (
        'CENTBK',
        'Money request: A/c XX5527 debited by Rs. 640.00 and A/c XX9012 '
            'credited only if you accept',
      ),
      // IDBI
      ('IDBIBK', 'IDBI Bank A/C NN5528 will be debited for Rs 640.00 on 10-12'),
      (
        'IDBIBK',
        'IDBI Bank A/C NN5528 debited for Rs 640.00 on 09-12-26 was rejected',
      ),
      (
        'IDBIBK',
        'IDBI Bank A/C NN5528 can be credited for Rs 640.00 on this offer. '
            'Apply now',
      ),
      // Own transfers stay held. BoB words one to another account of the
      // user's the same way as one to anyone.
      (
        'BOBSMS',
        'Rs.1,250.00 Dr. from A/C XX5522 and Cr. to A/c XX9012. '
            'Ref:640812000003 -BoB',
      ),
      (
        'BOBTXN',
        'Rs.640 Dr. from your A/C XX5522 and Cr. to your A/c XX9012. '
            'Ref:640812000009',
      ),
      (
        'HDFCBK',
        'Money Transfer:Rs 640.00 from HDFC Bank A/c **5521 on 09-12-26 to '
            'your A/c XX9012',
      ),
    ]) {
      test(body, () async {
        expect(counted(await read(code, body)), isEmpty);
      });
    }
  });

  test('a bank named by its sender code is no person', () async {
    for (final (code, word) in [
      ('HDFCBK', 'HDFCBK'),
      ('CANBNK', 'CNRB'),
      ('MAHABK', 'MAHABANK'),
      ('CITIBK', 'CITIBANK'),
    ]) {
      final rows = await read(
        code,
        'Rs 640 debited from $word A/c XX5521 and credited to a/c XX9012 '
        'Ref 640812000010',
      );
      expect(counted(rows).map((r) => r.direction), [
        Direction.debit,
      ], reason: word);
    }
  });

  group('a statement row that is no cash never joins a withdrawal', () {
    for (final start in ['POS 4411', 'ACH D-', 'CHQ PAID', 'EMI', 'NEFT DR-']) {
      test(start, () async {
        final reading = readStatement([
          'HDFC Bank\nAccount No: XXXXXXXX5521\n'
              'Opening Balance 10,000.00\n'
              '09/12/2026 $start SAMPLE 640.00 9,360.00\n',
        ], loadBundle());
        expect(reading.rows.single.notCash, isTrue);
      });
    }

    test('a cash narration may be cash', () {
      final reading = readStatement([
        'HDFC Bank\nAccount No: XXXXXXXX5521\nOpening Balance 10,000.00\n'
            '09/12/2026 ATW SAMPLE ROAD 640.00 9,360.00\n',
      ], loadBundle());
      expect(reading.rows.single.notCash, isFalse);
    });
  });
}
