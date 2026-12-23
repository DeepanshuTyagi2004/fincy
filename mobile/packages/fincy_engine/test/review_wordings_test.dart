import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/parse/generic.dart';
import 'package:fincy_engine/src/parse/outcome.dart';
import 'package:fincy_engine/src/parse/parser.dart';
import 'package:test/test.dart';

import 'support.dart';

/// Wordings from an independent review of the day-one rules. `D` debit, `K`
/// credit, `CU` never read as a debit, `N` nothing counted or directed. A
/// payee of `-` means none may be read.
const _rows = [
  (
    'D',
    'AD-HDFCBK-S',
    'HDFC Bank mandate alert for A/c XX7781: Rs.1200.00 debited on 03-12-26 towards ACH D- LIC OF INDIA-88213.',
    null,
  ),
  (
    'D',
    'VM-ICICIT-S',
    'Dear Customer, your Acct XX771 is debited with INR 5,000.00 on 03-Dec-26 and Acct XX902 is credited. IMPS Ref 633812998123. Not you? Call 18002662',
    null,
  ),
  (
    'K',
    'VM-ICICIT-S',
    'Your Acct XX902 is credited with INR 5,000.00 on 03-Dec-26 and debited from Acct XX771. IMPS Ref 633812998123',
    null,
  ),
  (
    'CU',
    'JD-SBIUPI-S',
    'Rs.750 debited from RAMESH a/c XX1200 and credited to your a/c XX9931 on 03Dec26. UPI Ref 633812998777 -SBI',
    null,
  ),
  (
    'CU',
    'JD-UNIONB-S',
    'Money received! Rs 750 debited from A/c XX1200 of Ramesh K and credited to A/c XX9931 via UPI Ref 633812998771',
    null,
  ),
  (
    'CU',
    'AX-CANBNK-S',
    'Rs 2,500.00 debited from SURESH and credited to a/c XX3310 on 02/12/26 UPI Ref 633812990001 - Canara Bank',
    null,
  ),
  (
    'N',
    'VM-SBICRD-S',
    'Get Rs 500 cashback credited to your SBI Card on spending Rs 5,000 on 10 Dec at Croma. T&C',
    null,
  ),
  (
    'N',
    'VM-HDFCBK-S',
    'Spend Rs.20,000 on your HDFC Bank Card XX2210 by 31-12-26 & Rs.1,000 cashback is credited on 15 Jan 27. Know more hdfcbk.io/a',
    null,
  ),
  (
    'N',
    'AX-KOTAKB-S',
    'Win big! Cashback of Rs 250 credited on 12 Dec for every bill paid with Kotak811 A/c XX2201. Register now',
    null,
  ),
  (
    'N',
    'VK-RBLBNK-S',
    'Flat Rs 300 cashback on first purchase. Cashback credited on 15 Dec 2026 to card XX8821. Activate today.',
    null,
  ),
  (
    'N',
    'AD-SBIUPI-S',
    'Your mandate for Rs 499.00 towards SPOTIFY could not be successfully executed on 02-12-26 due to low balance in A/c XX9931.',
    null,
  ),
  (
    'D',
    'VM-HDFCBK-S',
    'Loan no 88120031 update: Rs. 3,410.00 debited from A/c XX7781, collecting the EMI due on 05-12-26. You have Rs 9,100.00 left.',
    null,
  ),
  (
    'D',
    'VM-CBSSBI-S',
    'Dear Customer, Rs.4000 withdrawn at SBI ATM S1BW000112 from A/c XX9931 on 03Dec26 Txn# 2210. If cash not received call 1800111109',
    null,
  ),
  (
    'N',
    'VM-SBIINB-S',
    'A/c XX9931 mini stmt: 01/12/26 500.00 DR 02/12/26 1200.00 CR 03/12/26 90.00 DR Bal Rs 8,000.00 CR',
    null,
  ),
  (
    'N',
    'VM-UCOBNK-S',
    'Your a/c XX2241 was not debited for Rs 810 as the merchant did not confirm.',
    null,
  ),
  (
    'D',
    'VM-UCOBNK-S',
    'A/c XX2241 debited Rs 810 on 03-12-26 to BESCOM Ref 633812990333. If account is not debited by you, call 1800.',
    null,
  ),
  (
    'N',
    'VM-HDFCBK-S',
    'Your NEFT of Rs 12,000.00 with UTR HDFCN52612 has been credited to beneficiary ANITA RAO on 03-12-26 at 11:02.',
    null,
  ),
  (
    'D',
    'VM-SBINB-S',
    'Rs 12,000.00 debited from your A/c XX9931 by NEFT to beneficiary ANITA RAO on 03-12-26. UTR SBIN626123400. Amount will be credited to beneficiary in 2 hrs.',
    null,
  ),
  (
    'D',
    'VM-PSBANK-S',
    'IMPS of Rs 12,000.00 debited from your A/c XX3121 and credited to beneficiary A/c XX4120 on 03-12-26. RRN 633812990444',
    null,
  ),
  (
    'D',
    'VM-BOBSMS-S',
    'Rs.8000.00 transferred from A/c ...3121 to a/c 7710 through IMPS and credited to beneficiary. Ref 633812990445 Bal Rs 200.00',
    null,
  ),
  (
    'K',
    'VM-IOBCHN-S',
    'Your NEFT inward of Rs 8,000.00 from A/c of KIRAN TRADERS is credited to a/c XX8120 of yours on 03-12-26 UTR IOBAN7712341',
    null,
  ),
  (
    'K',
    'VM-ICICIB-S',
    'Refund of Rs 1,299.00 from AJIO has been credited to your ICICI Bank Card XX3003 on 03-Dec-26.',
    null,
  ),
  (
    'D',
    'VM-IOBANK-S',
    'Your a/c XX7741 debited Rs..50 on 03-12-26 for SMS charges. Bal Rs 300.00',
    null,
  ),
  (
    'K',
    'VM-MAHABK-S',
    'Rs.500credited to A/c XX1230 by UPI from SEEMA JAIN Ref 633812990666',
    null,
  ),
  (
    'N',
    'VM-DBSBNK-S',
    'INR 1,000.00 sent from your digibank A/c XX9012 to your A/c XX7781 with HDFC on 03 Dec. Ref 633812990777',
    null,
  ),
  (
    'K',
    'VM-AXISBK-S',
    'Rs 300 received in A/c XX4412 from VOUCHER WORLD on 03-12-26. UPI Ref 633812991001 - Axis Bank',
    null,
  ),
  (
    'K',
    'VM-BNDNBK-S',
    'Dear Customer, INR 3,000.00 received in A/c XX6100 against payment voucher 221 on 03-12-26. Ref 633812991002',
    null,
  ),
  (
    'D',
    'VM-IPBMSG-S',
    'You have paid Rs.100.00 to Sunita Devi from A/C XX3320 on 03-12-2026. UPI Ref 633812991003 -IPPB',
    null,
  ),
  (
    'K',
    'VM-DOPBNK-S',
    'Post office counter: CREDIT with amount Rs. 4000.00 to Account No. XXXXXXXX1120, value date 03-12-2026. Your passbook now shows Rs.9000.00.',
    null,
  ),
  (
    'K',
    'VM-SARBNK-S',
    'Interest Rs.88.00 paid in your a/c XX1140 on 01-12-26. Bal Rs 9,000.00',
    null,
  ),
  (
    'CU',
    'VM-HDFCBK-S',
    'Rs 9,000 debited from your A/c XX7781 and credited to your A/c XX1102 on 03-12-26. Ref 633812991005',
    null,
  ),
  (
    'D',
    'VM-SBINB-S',
    'Rs 700.00 debited from A/c XX9931 on 03-12-26 to MEERA STORES Ref 633812991009. Beware of fraudulent messages like your KYC expired.',
    null,
  ),
  (
    'D',
    'VM-EQUTAS-S',
    'ANIL SHARMA has received Rs 210.00 from your A/c XX4410 on 03-12-26. UPI Ref 633812991012',
    null,
  ),
  (
    'D',
    'VM-UJJIVN-S',
    'Rs 210.00 sent to your contact ANIL SHARMA from A/c XX4410 on 03-12-26 UPI Ref 633812991013',
    null,
  ),
  (
    'D',
    'VM-TMBANK-S',
    'Your A/c XX2310 is debited for Rs.1500.00 on 03-12-26 and A/c XX8841 of ST MARYS SCHOOL is credited. UPI Ref 633812991014',
    null,
  ),
  (
    'K',
    'VM-HDFCBK-S',
    'Rs 2,00,000.00 loan amount credited to A/c XX7781 on 03-12-26. EMI of Rs 6,400 due on 05th of every month.',
    null,
  ),
  (
    'K',
    'VM-HDFCBK-S',
    'Rs 12,000.00 deposited in HDFC Bank A/c XX7781 on 03-DEC-26 for rent due on 01-DEC. Full month from your tenant, thank you for banking with HDFC. Avl bal Rs 20,000.00',
    null,
  ),
  (
    'N',
    'VM-HDFCBK-S',
    'Beware! Do not trust SMS such as \'Rs 50,000 credited to your a/c XX1234\'. Banks never ask OTP.',
    null,
  ),
  (
    'N',
    'VM-ICICIB-S',
    'Beware of fake SMS stating Rs 5,000 is debited from your A/c XX1111 by mistake.',
    null,
  ),
  (
    'D',
    'VM-RBLCRD-S',
    'INR 3,300 spent on RBL Card XX8821 at BIGBASKET on 03-12-26. Bill due on 20-12. Avl limit INR 40,000',
    null,
  ),
  (
    'D',
    'VM-HDFCBK-S',
    'Rs 500.00 credited to RAVI KUMAR and debited from A/c XX7781 on 03-12-26. UPI Ref 633812992001',
    'RAVI KUMAR',
  ),
  (
    'D',
    'VM-AXISBK-S',
    'INR 500.00 credited to VPA ravi.k@okaxis and debited from A/c XX4412 on 03-12-26. UPI Ref 633812992002',
    null,
  ),
  (
    'CU',
    'VM-SBINB-S',
    'Rs 500.00 withdrawn from wallet of SURESH and credited to a/c XX9931 on 03-12-26 Ref 633812992003',
    null,
  ),
  (
    'CU',
    'VM-HDFCBK-S',
    'Rs 500.00 paid by SURESH and credited to A/c XX7781 on 03-12-26. UPI Ref 633812992004',
    null,
  ),
  (
    'CU',
    'VM-IDFCBK-S',
    'Payment of Rs 500.00 sent by SURESH and credited to A/c XX7781 on 03-12-26. UPI Ref 633812992005',
    null,
  ),
  (
    'CU',
    'VM-FEDSMS-S',
    'Rs 500.00 transferred from SURESH debited & a/c XX1190 credited via IMPS Ref 633812992006',
    null,
  ),
  (
    'CU',
    'VM-BOBBNK-S',
    'Rs 40,000.00 debited from your FD A/c XX8831 on closure and credited to your Savings A/c XX3121 on 03-12-26 Ref 633812992007',
    null,
  ),
  (
    'D',
    'VM-KVBANK-S',
    'Rs 500.00 sent to your beneficiary RAVI from A/c XX5510 on 03-12-26. Ref 633812992008',
    null,
  ),
  (
    'D',
    'VM-ICICIT-S',
    'INR 2,000.00 sent to your friend RAVI via UPI from Acct XX771 on 03-Dec-26. RRN 633812992009',
    null,
  ),
  (
    'D',
    'VM-HDFCBK-S',
    'Rs 1500 debited from A/c XX7781 by NEFT on 03-12-26 & credited to beneficiary RAVI KUMAR. UTR HDFCN5261299',
    null,
  ),
  (
    'D',
    'VM-UNIONB-S',
    'A/c *2210 debited for Rs:900.00 on 03-12-26 by IMPS and credited to beneficiary. RRN 633812992010 Avl Bal Rs 10.00',
    null,
  ),
  (
    'N',
    'VM-UCOBNK-S',
    'Your A/c XX2241 is not debited for Rs 810. Please retry.',
    null,
  ),
  (
    'N',
    'VM-UCOBNK-S',
    'Your account XX2241 has not been debited with Rs 810.00 for txn 633812992011.',
    null,
  ),
  (
    'N',
    'VM-HDFCBK-S',
    'Rs 3,410 to be auto debited from A/c XX7781 for EMI due on 05-12-26.',
    null,
  ),
  (
    'N',
    'VM-HDFCBK-S',
    'Please ensure Rs 3,410 gets debited from A/c XX7781 for EMI due on 05-12-26. Ref 633812992012',
    null,
  ),
  (
    'N',
    'VM-HDFCBK-S',
    'Rs 3,410 will get debited from A/c XX7781 for EMI due on 05-12-26. Ref 633812992013',
    null,
  ),
  (
    'N',
    'VM-HDFCBK-S',
    'Rs 3,410 is not yet debited from A/c XX7781 for EMI due on 05-12-26.',
    null,
  ),
  (
    'D',
    'VM-HDFCBK-S',
    'Rs 3,410 debited from A/c XX7781 for EMI due on 05-12-26 & next EMI of Rs 3,410 due on 05-01-27. Ref 633812992014',
    null,
  ),
  (
    'D',
    'VM-EQUTAS-S',
    'Dear Customer, RAVI KUMAR has received Rs 210.00 from your A/c XX4410 on 03-12-26. UPI Ref 633812992015',
    'RAVI KUMAR',
  ),
  (
    'D',
    'VM-EQUTAS-S',
    'Hi, your beneficiary has received Rs 210.00 from your A/c XX4410 on 03-12-26. UPI Ref 633812992016',
    '-',
  ),
  (
    'D',
    'VM-ICICIB-S',
    'ICICI Bank Acct XX771 debited with INR 1,210.00 on 03-Dec-26. Info: BIL*ONL*001928*TORRENT POW. Avbl Bal INR 900.00',
    'TORRENT POW',
  ),
  (
    'D',
    'VM-ICICIB-S',
    'ICICI Bank Acct XX771 debited with INR 1,210.00 on 03-Dec-26. InfoBIL*INFT*001928*RENT. Avbl Bal INR 900.00',
    'RENT',
  ),
  (
    'D',
    'VM-CANBNK-S',
    'A/c XX3310 debited Rs 90.00 on 03-12-26; balance low; late fee credited',
    '-',
  ),
  (
    'D',
    'VM-SBIINB-S',
    'Rs 90.00 debited from A/c XX9931 on 03/12/26. Last txns: 02/12/26 500.00 DR, 01/12/26 40.00 DR. Ref 633812992017',
    null,
  ),
  (
    'D',
    'VM-PNBSMS-S',
    'A/c XX0012 debited 03-12-26 100.00 DR AMC and 03-12-26 18.00 DR GST. Total Rs 118.00 debited. Bal Rs 400.00',
    null,
  ),
  (
    'N',
    'VM-YESBCC-S',
    'Your YES BANK Card XX7710 can be used at 5 lakh stores. Get Rs 200 off on min spend Rs 999.',
    null,
  ),
  (
    'N',
    'VM-RBLCRD-S',
    'Your RBL Card XX8821 can now be used at metro stations for Rs 50 and above.',
    null,
  ),
  (
    'K',
    'VM-SBICRD-S',
    'Congrats! Cashback of Rs 75 credited on 02 Dec 26 in your SBI Card XX8812.',
    null,
  ),
  (
    'N',
    'VM-SBICRD-S',
    'Diwali bonanza! Cashback of Rs 7,500 credited on 25 Dec 26 for EMI purchases with SBI Card XX8812. Visit store',
    null,
  ),
  (
    'N',
    'VM-AXISBK-S',
    'Festive deal: 10% instant discount. Cashback credited on 25 Jan. Max Rs 1,500 on Axis Card XX4412',
    null,
  ),
  (
    'N',
    'VM-KOTAKD-S',
    'MERCHANT X requested money Rs 99 from your a/c XX2201. Approve on app; a/c gets debited.',
    null,
  ),
  (
    'D',
    'VM-IDFCBK-S',
    'Rs 2,100.00 debited from your A/c XX7781 on 03-12-26 and credited to KIRANA MART a/c XX1209. RRN 633812992019',
    null,
  ),
  (
    'D',
    'VM-HDFCBK-S',
    'Interest Rs 210.00 paid on OD A/c XX7781 on 01-12-26 Ref 633812992021',
    null,
  ),
  (
    'K',
    'VM-HDFCBK-S',
    'Interest paid Rs 210.00 credited to A/c XX7781 on 01-12-26',
    null,
  ),
  (
    'D',
    'VM-HDFCBK-S',
    'Rs 499 spent on HDFC Bank Card XX2210 at NYKAA on 03-12-26. Convert your card outstanding into SmartEMI: hdfcbk.io/x',
    null,
  ),
  (
    'K',
    'VM-HDFCBK-S',
    'Rs 800 credited to A/c XX7781 on 03-12-26 from RAVI Ref 633812992022. Congrats you received an e-voucher on PayZapp',
    null,
  ),
  (
    'N',
    'AD-ICICIT-S',
    'Your UPI mandate for Rs.199.00 towards SPOTIFY was not successfully executed. A/c XX771',
    null,
  ),
  (
    'N',
    'AD-ICICIT-S',
    'Mandate request for Rs 9,000.00 from A/c XX771 to ZERODHA is successfully executed for registration. Debits start 05-01-27',
    null,
  ),
  (
    'D',
    'VM-HDFCBK-S',
    'Sent Rs.900.00 from HDFC Bank A/c XX7781 to RAVI for rent due on 05-12-26. Keep this UPI reference for your records, Ref 633812992025',
    'RAVI',
  ),
  (
    'N',
    'VM-HDFCBK-S',
    'Rs 3,410 could not be debited from A/c XX7781 for EMI due on 05-12-26',
    null,
  ),
  (
    'N',
    'VM-HDFCBK-S',
    'Rs 3,410 was never debited from A/c XX7781 for EMI due on 05-12-26. Pay now ref 633812992026',
    null,
  ),
  (
    'D',
    'VM-SCBANK-S',
    'Your StanChart card XX4418 limit is Rs 90,000. INR 200.00 spent at MCD on 03-Dec-26',
    null,
  ),
  (
    'D',
    'VM-ICICIB-S',
    'Rs 1,250.00 spent on ICICI Bank Card XX3003 on 02-Dec-26 at LENSKART. To convert your outstanding balance to EMIs SMS EMI',
    null,
  ),
  (
    'N',
    'VM-HDFCBK-S',
    'If txn fails, Rs 500 gets reversed to your A/c XX7781 within 3 days',
    null,
  ),
  (
    'CU',
    'VM-KOTAKP-S',
    'Rs.300.00 debited from your A/c XX2201 and credited to your PPF A/c XX8812 on 03-12-26',
    null,
  ),
  (
    'N',
    'VM-SCBANK-S',
    'Payment of Rs 2,000 for StanChart Card XX4418 is due on 09-12-26. Min amt due Rs 200',
    null,
  ),
  (
    'D',
    'VM-HDFCBK-S',
    'Rs 2,000.00 debited from A/c XX7781 on 03-12-26 towards CRED credit card bill payment. Ref 633812993007',
    null,
  ),
  (
    'N',
    'VM-IDFCBK-S',
    'Cashback of up to 10% credited on 05 Jan. Max Rs 500 on Card XX7781',
    null,
  ),
  // A date with no year: the last 45 days only, so a date to come is last
  // year's and stays an offer.
  (
    'K',
    'VM-SBICRD-S',
    'Cashback of Rs 41 credited to your SBI Card XX8812 on 02 Dec.',
    null,
  ),
  (
    'N',
    'VM-SBICRD-S',
    'Cashback of Rs 41 credited to your SBI Card XX8812 on 30 Dec.',
    null,
  ),
];

void main() {
  final parser = Parser(loadBundle());

  for (final (want, sender, body, payee) in _rows) {
    test('$want: $body', () {
      final o = parser.parse(
        IncomingSms(
          sender: sender,
          body: RawText(body),
          receivedAt: DateTime.utc(2026, 12, 4, 10),
        ),
      );
      final f = o is Parsed ? o.facts : null;
      switch (want) {
        case 'D':
          expect(f?.direction, Direction.debit);
        case 'K':
          expect(f?.direction, Direction.credit);
        case 'CU':
          expect(f?.direction, isNot(Direction.debit));
        case 'N':
          final counts =
              o is Parsed &&
              (!isGenericTemplateId(o.stamp.templateId) ||
                  genericCountsAlone(
                    direction: o.facts.direction,
                    accountLast4: o.facts.accountLast4,
                    counterparty: o.facts.counterparty?.value,
                    upiId: o.facts.upiId?.value,
                    reference: o.facts.reference,
                    creditHint: o.facts.creditHint?.name,
                  ));
          expect(counts, isFalse);
      }
      if (payee != null) {
        expect(f?.counterparty?.value, payee == '-' ? null : payee);
      }
    });
  }
}
