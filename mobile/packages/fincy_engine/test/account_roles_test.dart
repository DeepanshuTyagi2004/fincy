import 'package:drift/native.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:test/test.dart';

import 'support.dart';

/// Which account of a message is the user's, and what a new install counts.
void main() {
  Future<List<LedgerEntry>> read(String sender, String body) async {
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
        sender: sender,
        body: RawText(body),
        receivedAt: DateTime.utc(2026, 12, 4, 10),
      ),
    ]);
    return engine.watchLedger().first;
  }

  // (want, account ending, sender, message)
  for (final (want, account, sender, body) in [
    (
      'debit',
      '9931',
      'AD-SBIINB-S',
      'Dear user, a debit of Rs.900.00: your a/c XX9931 is debited and a/c XX8890 credited, ref 633812996001',
    ),
    (
      'debit',
      '9931',
      'AD-SBIUPI-S',
      'SBI update: Rs.900.00 is debited for your a/c XX9931 and credited to a/c XX8890, ref 633812996002',
    ),
    (
      'debit',
      '7781',
      'VM-HDFCBK-S',
      'Transfer done: Rs.900.00 debited from HDFC Bank A/c XX7781 and credited to a/c XX8890, ref 633812996003',
    ),
    (
      'debit',
      '7781',
      'VM-HDFCBK-S',
      'UPI payment done. Rs 900.00 debited from a/c **7781, sent on to a/c **8890, ref 633812996004 (HDFC Bank)',
    ),
    (
      'debit',
      '7781',
      'VM-HDFCBK-S',
      'Rs 900 debited from Savings Max A/c XX7781 and credited to A/c '
          'XX8890 via IMPS Ref 633812996005',
    ),
    (
      'unreferenced',
      '771',
      'VM-ICICIT-S',
      'Acct XX771 of ICICI Bank: debited by Rs 900.00 today & Acct XX890 credited. Ref 633812996006 by IMPS',
    ),
    (
      'debit',
      '4412',
      'AX-AXISBK-S',
      'INR 900.00 debited from Axis Bank A/c no. XX4412 on 03-12-26 and '
          'credited to A/c no. XX8890. IMPS Ref 633812996007. Not you? SMS '
          'BLOCKUPI',
    ),
    (
      'debit',
      '4412',
      'AX-AXISBK-S',
      'INR 900 debited from Burgundy A/c no. XX4412 on 03-12-26 & credited '
          'to a/c XX8890, your Avl Bal is INR 9,000. Ref 633812996008',
    ),
    (
      'debit',
      '2201',
      'VM-KOTAKB-S',
      'Rs.900.00 debited from Kotak Bank AC X2201 and credited to AC X8890 '
          'on 03-12-26. UPI Ref 633812996009. Not you, kotak.com/fraud',
    ),
    (
      'debit',
      '2201',
      'VM-KOTAKB-S',
      'Rs 900 debited from Kotak811 A/c XX2201 and credited to A/c XX8890 '
          'on 03-12-26. Ref 633812996010',
    ),
    (
      'debit',
      '0012',
      'VM-PNBSMS-S',
      'A/c XX0012 debited INR 900.00 Dt 03-12-26 11:20 thru '
          'UPI:633812996011 and A/c XX8890 credited. Not You? Fwd SMS to '
          '9264192641 -PNB',
    ),
    (
      'debit',
      '3121',
      'VM-BOBSMS-S',
      'Rs.900 transferred from A/c ...3121 and credited to A/c XX8890 '
          'through IMPS/633812996012 by self. Total Bal:Rs.9000.00CR. -Bank of '
          'Baroda',
    ),
    (
      'debit',
      '3121',
      'VM-BOBTXN-S',
      'Rs.900 debited from A/C XXXXXX3121 and credited to A/c XX8890 '
          '(Ref:633812996013). If not you, call your branch or 18005700-BOB',
    ),
    (
      'debit',
      '3310',
      'AX-CANBNK-S',
      'Rs.900.00 debited thru A/C XX3310 on 03-12-26 and credited to A/c '
          'XX8890, UPI Ref 633812996014 -Canara Bank',
    ),
    (
      'debit',
      '3310',
      'AX-CANBNK-S',
      'An amount of INR 900.00 has been debited from SB-GEN A/c XX3310 and '
          'credited to A/c XX8890 on 03/12/2026. UTR CNRBR62026 -Canara Bank',
    ),
    (
      'debit',
      '2210',
      'VM-UNIONB-S',
      'Union Bank: SB A/c *2210 debited Rs 900.00 & A/c *8890 credited, ref 633812996015',
    ),
    (
      'debit',
      '7781',
      'VM-IDFCFB-S',
      'Your IDFC FIRST Bank A/C XXXX7781 is debited by INR 900.00 and A/C '
          'XXXX8890 is credited on 03/12/26. RRN 633812996016 (If not done by '
          'you, call 180010888)',
    ),
    (
      'debit',
      '3301',
      'VM-INDUSB-S',
      'IndusInd Bank: a/c XX3301 debited Rs 900.00 & credited to a/c XX8890, ref 633812996017, balance 900.10',
    ),
    (
      'debit',
      '7710',
      'VM-YESBNK-S',
      'INR 900.00 debited from YES BANK A/c X7710 and credited to A/c '
          'XX8890 on 03-DEC-26. RRN 633812996018 (Not you? Report to your bank)',
    ),
    (
      'debit',
      '5510',
      'VM-SIBSMS-S',
      'Dear Customer, Your A/c X5510 is debited with Rs.900 on 03-12-26 '
          'and A/c X8890 is credited. UPI Ref 633812996019 -South Indian Bank',
    ),
    (
      'debit',
      '5510',
      'VM-CUBANK-S',
      'CUB update: Rs.900.00 is debited for your a/c XX5510 and credited to a/c XX8890, ref 633812996020',
    ),
    (
      'credit',
      '5510',
      'VM-CUBANK-S',
      'CUB update: your a/c XX5510 is credited by Rs.900.00 and debited from a/c XX8890, ref 633812996021',
    ),
    (
      'debit',
      '5510',
      'VM-KVBANK-S',
      'Rs.900 debited from KVB A/c XX5510 and credited to a/c XX8890 on '
          '03-12-26 Ref 633812996022 -KVB',
    ),
    (
      'debit',
      '5510',
      'VM-IOBANK-S',
      'Your IOB a/c XX5510 is debited for Rs.900 and credited to a/c '
          'XX8890 on 03-12-26 Ref 633812996023',
    ),
    (
      'debit',
      '5510',
      'VM-DBSBNK-S',
      'INR 900 debited from DBS Treasures account XX5510 and credited to '
          'account XX8890 on 03 Dec. Ref 633812996024',
    ),
    (
      'debit',
      '5510',
      'VM-UJJIVN-S',
      'Rs 900 debited from Ujjivan SFB A/c XX5510 and credited to A/c '
          'XX8890 on 03-12-26 Ref 633812996025',
    ),
    (
      'debit',
      '5510',
      'VM-JKBANK-S',
      'Your JKB A/c XX5510 debited INR 900 and credited to A/c XX8890 on '
          '03-12-26 Ref 633812996026',
    ),
    (
      'unreferenced',
      '5510',
      'VM-DOPBNK-S',
      'POSB Account No. XXXXXXXX5510 DEBIT with amount Rs. 900.00 and '
          'Account XX8890 CREDIT on 03-12-2026. [S5510]',
    ),
    (
      'debit',
      '5510',
      'VM-IPBMSG-S',
      'IPPB A/c X5510 debited Rs.900.00 & credited to A/c X8890 on '
          '03-12-26 Ref 633812996027 -IPPB',
    ),
    (
      'debit',
      '5510',
      'VM-BOIIND-S',
      'BOI - Rs.900.00 debited from your Pension A/c XX5510 and credited '
          'to A/c XX8890 on 03-12-26 Ref 633812996028',
    ),
    (
      'credit',
      '9931',
      'AD-SBIINB-S',
      'Your A/c X9931 is credited by Rs.900 on 03Dec26 and debited from '
          'A/c X8890 of MOHAN. Ref 633812996029 (If not known to you call '
          '1800111109)',
    ),
    (
      'notdebit',
      null,
      'VM-HDFCBK-S',
      'Rs 900 debited from KABIR a/c XX8890 and credited to a/c XX7781 on '
          '03-12-26 Ref 633812996030',
    ),
    (
      'notdebit',
      null,
      'VM-HDFCBK-S',
      'Rs 900 debited from a/c XX8890 (MOHAN) and credited to a/c XX7781 '
          'on 03-12-26 Ref 633812996031',
    ),
    (
      'notdebit',
      null,
      'VM-CANBNK-S',
      'Rs 900 sent by MOHAN from a/c XX8890 and credited to a/c XX3310 Ref '
          '633812996032',
    ),
    (
      'notdebit',
      null,
      'VM-SBIINB-S',
      'Rs 900 debited from A/c XX8890 and credited to A/c XX9931 (your '
          'savings account) on 03-12-26 Ref 633812996033',
    ),
    (
      'notdebit',
      null,
      'VM-SBIINB-S',
      'Rs 900 debited from MOHAN\'s A/c XX8890 and credited to A/c XX9931 '
          'Ref 633812996034',
    ),
    (
      'debit',
      '1234',
      'VM-HDFCBK-S',
      'EMI for Loan a/c 401012345678 of Rs 5,000.00 has been debited from '
          'your A/c XX1234 on 03-12-26. Ref 633812996035',
    ),
    (
      'debit',
      '1234',
      'VM-CANBNK-S',
      'Rs 5,000.00 for beneficiary a/c 110012345678 debited from A/c '
          'XX1234 on 03-12-26 by NEFT. UTR CNRBN62026120',
    ),
    (
      'debit',
      '1234',
      'VM-PNBSMS-S',
      'NEFT to RAVI a/c no 110012345678 of Rs 5,000 debited from your A/c '
          'XX1234 on 03-12-26. Ref 633812996036',
    ),
    (
      'debit',
      '1234',
      'VM-SBIINB-S',
      'Rs 5000 transferred to PPF a/c 330012345678 by debit to A/c XX1234 '
          'on 03-12-26 Ref 633812996037',
    ),
    (
      'debit',
      '1234',
      'VM-UNIONB-S',
      'Your RD a/c 660012345678 instalment Rs 5000 debited from A/c *1234 '
          'on 03-12-26 Ref 633812996038',
    ),
    (
      'debit',
      '5678',
      'VM-CANBNK-S',
      'Your account 110012345678 debited Rs 5,000 on 03-12-26 and credited '
          'to a/c XX8890. Ref 633812996039',
    ),
    (
      'credit',
      '5678',
      'VM-IOBANK-S',
      'Rs 5000 credited to your a/c 110012345678 on 03-12-26 from A/c '
          'XX8890. Ref 633812996040',
    ),
    (
      'debit',
      '1234',
      'VM-ICICIT-S',
      'ICICI Bank Loan A/c 401012345678: EMI Rs 5,000 debited from Acct '
          'XX1234 on 03-Dec-26. Ref 633812996041',
    ),
    (
      'debit',
      '1234',
      'VM-SBIINB-S',
      'A/c XX1234 debited Rs 300 on 03-12-26 for recharge of your account '
          '9876543210. Ref 633812996042',
    ),
    (
      'debit',
      '1234',
      'VM-AXISBK-S',
      'Bill for your account 98765432101 of Rs 300 paid from A/c no. '
          'XX1234 on 03-12-26. Ref 633812996043',
    ),
    (
      'debit',
      '1190',
      'VM-HDFCBK-S',
      'Cash paid out by HDFC Bank Card x1190, Rs.3000 withdrawn at an '
          'ATM in PUNE on 03-12-26',
    ),
    (
      'debit',
      '1190',
      'VK-ATMSBI-S',
      'Dear Customer, transaction number 7741 for Rs.2000 by SBI Debit '
          'Card X1190 at S1BW000112 on 03Dec26. Available balance Rs.9000.',
    ),
    (
      'debit',
      '1190',
      'VK-ATMSBI-S',
      'Dear Customer, transaction number 7742 for Rs.2000.00 by SBI Debit '
          'Card X1190 done at S10A009876017 on 03Dec26 at 10:20:11. Your '
          'updated available balance is Rs.900.00.',
    ),
    (
      'debit',
      '1190',
      'VK-ATMSBI-S',
      'Dear Customer, transaction number 7743 for Rs.2000.00 by SBI Debit '
          'Card X1190 done at SPCNE1234 on 03Dec26 at 10:20:11. Your updated '
          'available balance is Rs.900.00.',
    ),
    (
      'debit',
      '1190',
      'VK-ATMSBI-S',
      'Dear Customer, transaction number 7744 for Rs.450.00 by SBI Debit '
          'Card X1190 done at BIGBAZAAR on 03Dec26 at 10:20:11. Your updated '
          'available balance is Rs.900.00.',
    ),
    (
      'debit',
      '1234',
      'VM-PNBSMS-S',
      'A/c XX1234 debited Rs.3000.00 on 03-12-26 thru ATM. Bal Rs.5100.00 '
          'CR. For purchase limit change use PNB ONE',
    ),
    (
      'debit',
      '1234',
      'VM-CANBNK-S',
      'Rs 3000 cash withdrawal from A/c XX1234 at ATM on 03-12-26. Out of '
          '5 free txn you have spent 1. Bal Rs 900',
    ),
    (
      'debit',
      '1234',
      'VM-AXISBK-S',
      'INR 3000 withdrawn from A/c no. XX1234 at AXIS ATM on 03-12-26. ATM '
          'withdrawal limit INR 40000/day',
    ),
    (
      'debit',
      '1234',
      'VM-UNIONB-S',
      'A/c *1234 debited for Rs 23.60 on 03-12-26 towards ATM withdrawal '
          'charges. Avl Bal Rs 900',
    ),
    (
      'debit',
      '1190',
      'VM-HDFCBK-S',
      'Rs.700 spent on HDFC Bank Card x1190 at DMART on 03-12-26. Get 5 '
          'free cash withdrawals at any ATM',
    ),
    (
      'debit',
      '1190',
      'VM-KOTAKB-S',
      'Rs.700 debited via Kotak Debit Card XX1190 at DMART on 03-12-26. '
          'Avl bal Rs 900. Cash withdrawal at POS also available',
    ),
    (
      'none',
      null,
      'VM-HDFCBK-S',
      'Your UPI mandate of Rs.199.00 to NETFLIX from A/c XX7781 revoked on '
          '03-12-26. UMN 9912@hdfcbank',
    ),
    (
      'none',
      null,
      'VM-ICICIT-S',
      'UPI Mandate for Rs.199.00 towards Spotify, Acct XX771, has been '
          'successfully revoked on 03-Dec-26. RRN 633812996050',
    ),
    (
      'none',
      null,
      'VM-SBIUPI-S',
      'Your UPI-Mandate for Rs.199.00 in favour of NETFLIX from A/c X9931 '
          'is now revoked. Ref 633812996051 -SBI',
    ),
    (
      'none',
      null,
      'VM-AXISBK-S',
      'Mandate for INR 199 to HOTSTAR from A/c no. XX4412 '
          'cancelled/revoked by customer on 03-12-26. Ref 633812996052',
    ),
    (
      'debit',
      '7781',
      'VM-HDFCBK-S',
      'Rs.199.00 debited from A/c XX7781 on 03-12-26 to NETFLIX for UPI '
          'mandate. If not required, mandate can be revoked in the app. Ref '
          '633812996053',
    ),
    (
      'debit',
      '4412',
      'VM-AXISBK-S',
      'INR 199.00 debited from A/c no. XX4412 on 03-12-26 towards SPOTIFY. '
          'If the mandate is revoked by you, ignore. Ref 633812996054',
    ),
    (
      'none',
      null,
      'VM-PNBSMS-S',
      'Request of Rs 350 sent to RAVI from A/c XX0012 via UPI collect. PNB',
    ),
    (
      'none',
      null,
      'VM-PNBSMS-S',
      'Your collect request of Rs.350.00 has been sent to ravi@ybl for '
          'credit to A/c XX0012. Ref 633812996055',
    ),
    (
      'debit',
      '0012',
      'VM-PNBSMS-S',
      'A/c XX0012 debited Rs 350.00 on 03-12-26 for request of Rs 350.00 '
          'sent by RAVI. UPI Ref 633812996056',
    ),
    (
      'credit',
      '3003',
      'VM-ICICIB-S',
      'Cashback of INR 75.00 is credited to your ICICI Bank Credit Card '
          'XX3003 on 04-Dec-26.',
    ),
    (
      'none',
      null,
      'VM-ICICIB-S',
      'Cashback of INR 75.00 credited to your ICICI Bank Card XX3003 on '
          '05-Dec-26 for spends today. T&C apply',
    ),
    (
      'debit',
      '4412',
      'AX-AXISBK-S',
      'A/c no. XX4412 debited INR 900 on 03-12-26 & credited to a/c '
          'XX8890, your Avl Bal is INR 9,000. Ref 633812997001',
    ),
    (
      'debit',
      '9931',
      'AD-SBIINB-S',
      'Your A/c XX9931 debited Rs 900 and credited to A/c XX8890 on '
          '03-12-26 (Not done by you? Call 1800111109) Ref 633812997002',
    ),
    (
      'debit',
      '7781',
      'VM-IDFCFB-S',
      'Your A/C XX7781 is debited by INR 900 and credited to A/C XX8890 '
          '(contact your branch if not done) Ref 633812997003',
    ),
    (
      'debit',
      '2210',
      'VM-UNIONB-S',
      'A/c *2210 debited for Rs 900 and credited to A/c *8890 on 03-12-26, '
          'ur Avl Bal Rs 90. Ref 633812997004',
    ),
    (
      'debit',
      '3310',
      'AX-CANBNK-S',
      'Rs.900 debited via A/c XX3310 and credited to a/c XX8890 on '
          '03-12-26 Ref 633812997005',
    ),
    (
      'debit',
      '5510',
      'VM-KVBANK-S',
      'Your KVB A/c XX5510 is debited Rs.900 and credited to a/c XX8890 on '
          '03-12-26 Ref 633812997006',
    ),
    (
      'debit',
      '5510',
      'VM-TMBANK-S',
      'Your TMB A/c XX5510 is debited Rs.900 and credited to a/c XX8890 on '
          '03-12-26 Ref 633812997007',
    ),
    (
      'debit',
      '5510',
      'VM-MAHABK-S',
      'Your BOM A/c XX5510 is debited Rs.900 and credited to a/c XX8890 on '
          '03-12-26 Ref 633812997008',
    ),
    (
      'debit',
      '5510',
      'VM-SIBSMS-S',
      'Your SIB A/c XX5510 is debited Rs.900 and credited to a/c XX8890 on '
          '03-12-26 Ref 633812997009',
    ),
    (
      'debit',
      '5510',
      'VM-PSBANK-S',
      'Your PSB A/c XX5510 is debited Rs.900 and credited to a/c XX8890 on '
          '03-12-26 Ref 6338129970010',
    ),
    (
      'debit',
      '5510',
      'VM-INDBNK-S',
      'Your Indian Bank A/c XX5510 is debited Rs.900 and credited to a/c '
          'XX8890 on 03-12-26 Ref 6338129970011',
    ),
    (
      'debit',
      '5510',
      'VM-DBSBNK-S',
      'Your Treasures account XX5510 is debited INR 900 and credited to '
          'a/c XX8890 on 03-12-26 Ref 6338129970012',
    ),
    (
      'debit',
      '4412',
      'AX-AXISBK-S',
      'Your Prestige A/c no. XX4412 is debited INR 900 and credited to a/c '
          'XX8890 on 03-12-26 Ref 6338129970013',
    ),
    (
      'debit',
      '771',
      'VM-ICICIT-S',
      'Your ICICI Bank Privilege Account XX771 is debited Rs 900 and '
          'Account XX890 is credited on 03-Dec-26. Ref 6338129970014',
    ),
    (
      'debit',
      '1234',
      'VM-SBIINB-S',
      'Rs 5,000 transferred to your loan a/c 401012345678 from A/c XX1234 '
          'on 03-12-26 Ref 6338129970015',
    ),
    (
      'debit',
      '1234',
      'VM-HDFCBK-S',
      'Rs 5,000 debited from A/c XX1234 on 03-12-26 for loan a/c '
          '401012345678 Ref 6338129970016',
    ),
    (
      'debit',
      '1234',
      'VM-CANBNK-S',
      'SIP folio a/c 110012345678: Rs 5,000 debited from your A/c XX1234 '
          'on 03-12-26 Ref 6338129970017',
    ),
    (
      'debit',
      '1234',
      'VM-PNBSMS-S',
      'NACH for loan account 401012345678 of Rs 5,000 debited from A/c '
          'XX1234 on 03-12-26 Ref 6338129970018',
    ),
  ]) {
    test(body, () async {
      final rows = await read(sender, body);
      final counted = rows.where(
        (r) => r.ledgerClass != LedgerClass.needsReview,
      );
      switch (want) {
        case 'none':
          expect(counted, isEmpty);
        case 'notdebit':
          expect(counted.where((r) => r.direction == Direction.debit), isEmpty);
        case 'unreferenced':
          // The right way round; held only for lack of a payee or reference.
          expect(rows.map((r) => r.direction), [Direction.debit]);
          expect(rows.single.accountLast4, account);
        case _:
          expect(counted.map((r) => r.direction.name), [want]);
          if (account != null) expect(counted.single.accountLast4, account);
      }
    });
  }
}
