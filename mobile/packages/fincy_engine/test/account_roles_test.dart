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
    (
      'notdebit',
      null,
      'VM-HDFCBK-S',
      'Rs 900 debited from MOHAN S a/c XX8890 and credited to a/c XX7781 on 03-12-26 Ref 633812998001',
    ),
    (
      'notdebit',
      null,
      'VM-SBIINB-S',
      'Rs 900 debited from RAMESH C a/c XX8890 and credited to a/c XX7781 on 03-12-26 Ref 633812998002',
    ),
    (
      'notdebit',
      null,
      'VM-CANBNK-S',
      'Rs 900 debited from LAKSHMI M a/c XX8890 and credited to a/c XX7781 on 03-12-26 Ref 633812998003',
    ),
    (
      'notdebit',
      null,
      'VM-HDFCBK-S',
      'Rs 900 debited from RAHUL SARASWAT a/c XX8890 and credited to a/c XX7781 on 03-12-26 Ref 633812998004',
    ),
    (
      'notdebit',
      null,
      'VM-KOTAKB-S',
      'Rs 900 debited from ANAND MAHINDRA a/c XX8890 and credited to a/c XX7781 on 03-12-26 Ref 633812998005',
    ),
    (
      'notdebit',
      null,
      'VM-IOBANK-S',
      'Rs 900 debited from JANA a/c XX8890 and credited to a/c XX7781 on 03-12-26 Ref 633812998006',
    ),
    (
      'notdebit',
      null,
      'AX-AXISBK-S',
      'Rs 900 debited from ROYAL a/c XX8890 and credited to a/c XX7781 on 03-12-26 Ref 633812998007',
    ),
    (
      'notdebit',
      null,
      'AX-AXISBK-S',
      'Rs 900 debited from SAI SILVER a/c XX8890 and credited to a/c XX7781 on 03-12-26 Ref 633812998008',
    ),
    (
      'notdebit',
      null,
      'VM-KOTAKB-S',
      'Rs 900 debited from GOLD a/c XX8890 and credited to a/c XX7781 on 03-12-26 Ref 633812998009',
    ),
    (
      'notdebit',
      null,
      'VM-SBIINB-S',
      'Rs 900 debited from R. KUMAR a/c XX8890 and credited to a/c XX7781 on 03-12-26 Ref 633812998010',
    ),
    (
      'notdebit',
      null,
      'VM-JANABK-S',
      'Rs 900 debited from JANA DEVI a/c XX8890 and credited to a/c XX7781 on 03-12-26 Ref 633812998011',
    ),
    (
      'notdebit',
      null,
      'AX-AXISBK-S',
      'Rs 900 debited from HDFC Bank a/c XX8890 and credited to a/c XX7781 on 03-12-26 Ref 633812998012',
    ),
    (
      'notdebit',
      null,
      'VM-HDFCBK-S',
      'Rs 900 debited from RAM & SONS a/c XX8890 and credited to a/c XX7781 on 03-12-26 Ref 633812998013',
    ),
    (
      'notdebit',
      null,
      'VM-HDFCBK-S',
      'Rs 900 debited from MAX a/c XX8890 and credited to a/c XX7781 on 03-12-26 Ref 633812998014',
    ),
    (
      'notdebit',
      null,
      'VM-HDFCBK-S',
      'Rs 900 debited from A/c XX8890 (JANA) and credited to a/c XX7781 on 03-12-26 Ref 633812998015',
    ),
    (
      'notdebit',
      null,
      'VM-HDFCBK-S',
      'Rs 900 debited from A/c XX8890 of S KUMAR and credited to a/c XX7781 on 03-12-26 Ref 633812998016',
    ),
    (
      'notdebit',
      null,
      'VM-HDFCBK-S',
      'Rs 900 debited from A/c XX8890 of JANA and credited to a/c XX7781 on 03-12-26 Ref 633812998017',
    ),
    (
      'notdebit',
      null,
      'VM-HDFCBK-S',
      'Rs 900 debited from A/c XX8890 (MAX GOLD) and credited to a/c XX7781 on 03-12-26 Ref 633812998018',
    ),
    (
      'notdebit',
      null,
      'VM-HDFCBK-S',
      'Rs 900 sent by JANA from a/c XX8890 and credited to a/c XX7781 Ref 633812998019',
    ),
    (
      'debit',
      '1234',
      'VM-JANABK-S',
      'Rs 900 debited from JANA A/c XX1234 and credited to A/c XX8890 on 03-12-26 Ref 633812998020',
    ),
    (
      'debit',
      '1234',
      'VM-KOTAKB-S',
      'Rs 900 debited from Kotak Mahindra Bank A/c XX1234 and credited to A/c XX8890 on 03-12-26 Ref 633812998021',
    ),
    (
      'debit',
      '1234',
      'VM-HDFCBK-S',
      'Rs 900 debited from HDFC Bank Savings Max A/c XX1234 and credited to A/c XX8890 on 03-12-26 Ref 633812998022',
    ),
    (
      'debit',
      '1234',
      'AX-AXISBK-S',
      'Rs 900 debited from Axis Priority Savings A/c XX1234 and credited to A/c XX8890 on 03-12-26 Ref 633812998023',
    ),
    (
      'debit',
      '1234',
      'VM-SBIINB-S',
      'Rs 900 debited from SBI Gold A/c XX1234 and credited to A/c XX8890 on 03-12-26 Ref 633812998024',
    ),
    (
      'debit',
      '1234',
      'VM-AUBANK-S',
      'Rs 900 debited from AU Bank Royal A/c XX1234 and credited to A/c XX8890 on 03-12-26 Ref 633812998025',
    ),
    (
      'held',
      '1234',
      'VM-HDFCBK-S',
      'Rs 900 debited from HDFC Bank SavingsMax A/c XX1234 and credited to A/c XX8890 on 03-12-26 Ref 633812998026',
    ),
    (
      'held',
      '1234',
      'VM-KOTAKB-S',
      'Rs 900 debited from Kotak Ace A/c XX1234 and credited to A/c XX8890 on 03-12-26 Ref 633812998027',
    ),
    (
      'held',
      '1234',
      'VM-INDUSB-S',
      'Rs 900 debited from Indus Exclusive A/C XX1234 and credited to A/c XX8890 on 03-12-26 Ref 633812998028',
    ),
    (
      'held',
      '1234',
      'VM-KVBANK-S',
      'Rs 900 debited from A/c XX1234 (Primary) and credited to A/c XX8890 on 03-12-26 Ref 633812998029',
    ),
    (
      'held',
      '1234',
      'VM-KVBANK-S',
      'Rs 900 debited from A/c XX1234 of Karol Bagh branch and credited to A/c XX8890 on 03-12-26 Ref 633812998030',
    ),
    (
      'credit',
      '1234',
      'VM-SBIINB-S',
      'INR 900 is credited on 03-12-26 to A/C XX1234 from A/C XX8890. Ref 633812998031',
    ),
    (
      'credit',
      '1234',
      'VM-SBIINB-S',
      'Rs 900 deposited to A/c XX1234 from A/c XX8890 on 03-12-26 Ref 633812998032',
    ),
    (
      'credit',
      '1234',
      'VM-CANBNK-S',
      'IMPS credit of Rs 900 to A/c XX1234 from A/c XX8890 on 03-12-26 Ref 633812998033',
    ),
    (
      'credit',
      '1234',
      'VM-BOBTXN-S',
      'Rs.900 Cr. to A/c XX1234 from A/c XX8890 on 03-12-26 Ref 633812998034',
    ),
    (
      'credit',
      '1234',
      'VM-UNIONB-S',
      'Rs 900 received to A/c *1234 from A/c *8890 on 03-12-26 Ref 633812998035',
    ),
    (
      'credit',
      '1234',
      'VM-KVBANK-S',
      'Amount Rs 900 added to A/c XX1234 by transfer from A/c XX8890 on 03-12-26 Ref 633812998036',
    ),
    (
      'credit',
      '1234',
      'VM-PNBSMS-S',
      'Rs 900 from A/c XX8890 credited to A/c XX1234 on 03-12-26 Ref 633812998037',
    ),
    (
      'credit',
      '1234',
      'VM-PNBSMS-S',
      'By IMPS from A/c XX8890, your A/c XX1234 is credited Rs 900 on 03-12-26 Ref 633812998038',
    ),
    (
      'credit',
      '1234',
      'VM-ICICIT-S',
      'FD a/c XX9012 closed: Rs 900 credited to A/c XX1234 on 03-12-26 Ref 633812998039',
    ),
    (
      'debit',
      '1234',
      'AX-AXISBK-S',
      'Transaction alert for A/c XX1234: INR 900 debited and credited to a/c XX8890 on 03-12-26 Ref 633812998040',
    ),
    (
      'debit',
      '1234',
      'VM-HDFCBK-S',
      'INR 900 spent for card XX1234 at DMART on 03-12-26. Bill payable from A/c XX7781. Ref 633812998041',
    ),
    (
      'debit',
      '1234',
      'VM-HDFCBK-S',
      'INR 900 charged to card XX1234 at DMART on 03-12-26. Bill payable from A/c XX7781. Ref 633812998042',
    ),
    (
      'debit',
      '1234',
      'VM-SIBSMS-S',
      'Rs 900 sent to KIRAN A/c X8890 from A/c X1234 on 03-12-26 Ref 633812998043',
    ),
    (
      'debit',
      '1234',
      'VM-FEDBNK-S',
      'Rs 900 sent to a/c XX8890 (KIRAN) by a/c XX1234 on 03-12-26 Ref 633812998044',
    ),
    (
      'debit',
      '1234',
      'VM-HDFCBK-S',
      'EMI for Loan a/c XX9012 of Rs 900 debited from A/c XX1234 on 03-12-26 Ref 633812998045',
    ),
    (
      'debit',
      '1234',
      'VM-HDFCBK-S',
      'Bill for card XX2210 of Rs 900 paid from A/c XX1234 on 03-12-26 Ref 633812998046',
    ),
    (
      'debit',
      '1234',
      'VM-CANBNK-S',
      'NEFT to RAVI a/c XX8890: A/c XX1234 debited Rs 900 on 03-12-26 Ref 633812998047',
    ),
    (
      'debit',
      '7781',
      'VM-HDFCBK-S',
      'Rs 500 debited from A/c XX7781 on 03-12-26 to your Airtel account 9876543210 Ref 633812998048',
    ),
    (
      'debit',
      '7781',
      'VM-HDFCBK-S',
      'Rs 500 debited from A/c XX7781 on 03-12-26 to your friend RAHUL a/c XX8890 Ref 633812998049',
    ),
    (
      'debit',
      '7781',
      'VM-HDFCBK-S',
      'Rs 500 debited from A/c XX7781 on 03-12-26 to your FASTag account Ref 633812998050',
    ),
    (
      'debit',
      '7781',
      'VM-HDFCBK-S',
      'Rs 500 debited from A/c XX7781 on 03-12-26 to your Amazon Pay account Ref 633812998051',
    ),
    (
      'debit',
      '7781',
      'VM-HDFCBK-S',
      'Rs 500 debited from A/c XX7781 on 03-12-26 to your NPS account Ref 633812998052',
    ),
    (
      'debit',
      '7781',
      'VM-HDFCBK-S',
      'Rs 500 debited from A/c XX7781 on 03-12-26 to your demat account XX8890 Ref 633812998053',
    ),
    (
      'held',
      '7781',
      'VM-HDFCBK-S',
      'Rs 500 debited from A/c XX7781 on 03-12-26 to your a/c XX8890 Ref 633812998054',
    ),
    (
      'held',
      '7781',
      'VM-HDFCBK-S',
      'Rs 500 debited from A/c XX7781 on 03-12-26 to your savings account XX8890 Ref 633812998055',
    ),
    (
      'held',
      '7781',
      'VM-HDFCBK-S',
      'Rs 500 debited from A/c XX7781 on 03-12-26 to your HDFC Bank salary A/c XX8890 Ref 633812998056',
    ),
    (
      'debit',
      '1234',
      'VM-ICICIT-S',
      'Rs 410 paid from Acct XX1234 to your ICICI Bank Credit Card XX3344 on 06-12-26 Ref 633812998101',
    ),
    (
      'debit',
      '1234',
      'VM-HDFCBK-S',
      'Loan a/c XX3344 debited from A/c XX1234 for Rs 410 on 06-12-26 Ref 633812998102',
    ),
    (
      'debit',
      '1234',
      'VM-CANBNK-S',
      'Rs 410 debited from A/c XX1234 to your mother SITA A/c XX3344 on 06-12-26 Ref 633812998103',
    ),
    (
      'debit',
      '1234',
      'VM-HDFCBK-S',
      'Money sent! Rs 410 from A/c XX1234 to your landlord A/c XX3344 on 06-12-26 Ref 633812998104',
    ),
    (
      'debit',
      '1234',
      'VM-ICICIT-S',
      'Rs 410 debited via Debit Card XX1234 linked to A/c XX3344 at KIOSK on 06-12-26 Ref 633812998105',
    ),
    (
      'debit',
      '1234',
      'VM-SBIINB-S',
      'Dear RAHUL A/c XX1234 debited Rs 410 and credited to A/c XX3344 on 06-12-26 Ref 633812998106',
    ),
    (
      'debit',
      '1234',
      'AX-AXISBK-S',
      'SavingsPlus A/c XX1234 debited Rs 410 and credited to A/c XX3344 on 06-12-26 Ref 633812998107',
    ),
    (
      'debit',
      '1234',
      'VM-UNIONB-S',
      'Rs 410 debited from UBI A/c XX1234 and credited to A/c XX3344 on 06-12-26 Ref 633812998108',
    ),
    (
      'debit',
      '1234',
      'VM-KBLBNK-S',
      'Rs 410 debited from KBL SB-GEN A/c XX1234 and credited to A/c XX3344 on 06-12-26 Ref 633812998109',
    ),
    (
      'debit',
      '1234',
      'VM-HDFCBK-S',
      'LATE FEE A/C XX1234 DEBITED RS 410 AND CREDITED TO A/C XX3344 ON 06-12-26 Ref 633812998110',
    ),
    (
      'debit',
      '1234',
      'VM-HDFCBK-S',
      'Rs 410 debited to loan a/c XX1234 on 06-12-26, linked to your A/c XX3344 Ref 633812998111',
    ),
    (
      'credit',
      '1234',
      'VM-HDFCBK-S',
      'Refund Rs 410 from A/c XX3344 credited to your Debit Card XX1234 on 06-12-26 Ref 633812998112',
    ),
    (
      'credit',
      '1234',
      'VM-IOBCHN-S',
      'Inward NEFT of Rs 410 from A/c of KIRAN STORES is credited to a/c XX1234 of yours on 06-12-26 Ref 633812998113',
    ),
    (
      'credit',
      '1234',
      'VM-CANBNK-S',
      'Rs 410 received from beneficiary A/c XX3344, credited to A/c XX1234 on 06-12-26 Ref 633812998114',
    ),
    (
      'credit',
      '1234',
      'VM-HDFCBK-S',
      'Rs 410 received from KIRAN A/c XX3344 into HDFC Bank A/c XX1234 on 06-12-26 Ref 633812998115',
    ),
    (
      'credit',
      '1234',
      'VM-HDFCBK-S',
      'Payment of Rs 410 received on your credit card XX1234 from A/c XX3344 on 06-12-26 Ref 633812998116',
    ),
    (
      'credit',
      '1234',
      'VM-HDFCBK-S',
      'Rs 410 transferred to your loan a/c XX1234 from KIRAN A/c XX3344 on 06-12-26 Ref 633812998117',
    ),
    (
      'notdebit',
      null,
      'VM-HDFCBK-S',
      'INR 410 debited from SMT. LATA A/c XX3344 and credited to A/c XX1234 on 06-12-26 Ref 633812998118',
    ),
    (
      'notdebit',
      null,
      'VM-HDFCBK-S',
      'INR 410 debited from M/S GOLD PLUS A/c XX3344 and credited to A/c XX1234 on 06-12-26 Ref 633812998119',
    ),
    (
      'notdebit',
      null,
      'VM-HDFCBK-S',
      'INR 410 debited from LATA-DEVI A/c XX3344 and credited to A/c XX1234 on 06-12-26 Ref 633812998120',
    ),
    (
      'notdebit',
      null,
      'VM-HDFCBK-S',
      'INR 410 debited from DR RAVI A/c XX3344 and credited to A/c XX1234 on 06-12-26 Ref 633812998121',
    ),
    (
      'notdebit',
      null,
      'VM-KOTAKB-S',
      'INR 410 debited from KOTAK RAM A/c XX3344 and credited to A/c XX1234 on 06-12-26 Ref 633812998122',
    ),
    (
      'notdebit',
      null,
      'VM-HDFCBK-S',
      'INR 410 debited from SALARY OF RAVI A/c XX3344 and credited to A/c XX1234 on 06-12-26 Ref 633812998123',
    ),
    (
      'notdebit',
      null,
      'VM-HDFCBK-S',
      'INR 410 debited from ROYAL SAVINGS A/c XX3344 and credited to A/c XX1234 on 06-12-26 Ref 633812998124',
    ),
    (
      'notdebit',
      null,
      'VM-SBIINB-S',
      'INR 410 debited from SMART SINGH A/c XX3344 and credited to A/c XX1234 on 06-12-26 Ref 633812998125',
    ),
    (
      'notdebit',
      null,
      'VM-HDFCBK-S',
      'INR 410 debited from A/c XX3344 held by SEEMA and credited to A/c XX1234 on 06-12-26 Ref 633812998126',
    ),
    (
      'notdebit',
      null,
      'VM-HDFCBK-S',
      'INR 410 debited by GOLD from HDFC Bank A/c XX3344 and credited to A/c XX1234 on 06-12-26 Ref 633812998127',
    ),
    (
      'debit',
      '1234',
      'VM-BOBSMS-S',
      'Rs 900 sent to KIRAN a/c XX8890 from Bank of Baroda a/c XX1234 on 06-12-26 Ref 633812999301',
    ),
    (
      'debit',
      '1234',
      'VM-BOIIND-S',
      'Rs 900 sent to KIRAN a/c XX8890 from Bank of India a/c XX1234 on 06-12-26 Ref 633812999302',
    ),
    (
      'debit',
      '1234',
      'VM-MAHABK-S',
      'Rs 900 sent to KIRAN a/c XX8890 from Bank of Maharashtra a/c XX1234 on 06-12-26 Ref 633812999303',
    ),
    (
      'debit',
      '1234',
      'VM-UNIONB-S',
      'Rs 900 sent to KIRAN a/c XX8890 from Union Bank of India a/c XX1234 on 06-12-26 Ref 633812999304',
    ),
    (
      'debit',
      '1234',
      'VM-SBIINB-S',
      'Rs 900 sent to KIRAN a/c XX8890 from State Bank of India a/c XX1234 on 06-12-26 Ref 633812999305',
    ),
    (
      'debit',
      '1234',
      'VM-CENTBK-S',
      'Rs 900 sent to KIRAN a/c XX8890 from Central Bank of India a/c XX1234 on 06-12-26 Ref 633812999306',
    ),
    (
      'credit',
      '1234',
      'VM-SBIINB-S',
      'Rs 900 from Bank of India a/c XX8890 credited to State Bank of India a/c XX1234 on 06-12-26 Ref 633812999307',
    ),
    (
      'debit',
      '1234',
      'VM-CANBNK-S',
      'Rs 900 sent to Bank of India a/c XX8890 from A/c XX1234 on 06-12-26 Ref 633812999308',
    ),
    (
      'notdebit',
      null,
      'VM-CANBNK-S',
      'Rs 930 sent from your Ac 1234 to your A/c XX5678 Ref 633812999309',
    ),
    (
      'notdebit',
      null,
      'VM-CANBNK-S',
      'Rs 930 sent by JANA DEVI from a/c XX8890 and credited to a/c XX4411 Ref 633812999310',
    ),
    (
      'notdebit',
      null,
      'VM-HDFCBK-S',
      'Rs 5000 transferred to your loan a/c 401012345678 from A/c XX8890 of MOHAN. Ref 633812999311',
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
        case 'held':
          expect(counted, isEmpty);
          expect(rows.single.accountLast4, account);
        case _:
          expect(counted.map((r) => r.direction.name), [want]);
          if (account != null) expect(counted.single.accountLast4, account);
      }
    });
  }
}
