import 'package:fincy_engine/fincy_engine.dart';
import 'package:test/test.dart';

import 'support.dart';

/// An AutoPay set up, paused or stopped moves no money; the debit that
/// follows has its own message.
void main() {
  final at = DateTime.utc(2026, 12, 15, 7, 19);
  const setUp_ =
      "UPI AutoPay successfully created towards SAMPLEJOBS from 15 Dec '26 to "
      "15 Dec '28 for Rs. 2,250 with AS_PRESENTED frequency. "
      '01a2sample@slc. If not you, call 080-0000-0000 - slice';
  const sent =
      'UPI Mandate:\nSent Rs.2250.00\nfrom HDFC Bank A/c 1234\nTo SAMPLEJOBS\n'
      '15/12/26\nRef 100000000537\nNot You? Call 1800/SMS BLOCK UPI to 7300';

  Future<List<LedgerEntry>> read(List<(String, String)> messages) async {
    final engine = await openTestEngine();
    addTearDown(engine.close);
    for (final (i, (sender, body)) in messages.indexed) {
      await engine.ingest([
        smsOf(body, at.add(Duration(seconds: i)), sender: sender),
      ]);
    }
    return engine.watchLedger().first;
  }

  for (final (order, messages) in [
    ('first', [('JK-SLCBNK-S', setUp_), ('VM-HDFCBK-S', sent)]),
    ('last', [('VM-HDFCBK-S', sent), ('JK-SLCBNK-S', setUp_)]),
  ]) {
    test('a set-up notice read $order adds no second payment', () async {
      final row = (await read(messages)).single;
      expect(row.bank, 'HDFC');
      expect(row.counterparty, 'SAMPLEJOBS');
      expect(row.ledgerClass, LedgerClass.spend);
    });
  }

  for (final (sender, body) in [
    (
      'JD-SLCBNK-S',
      'UPI AutoPay for SAMPLEJOBS from slice a/c XX1234 for Rs. 700 is '
          'revoked. UMN - 0a@slc - slice',
    ),
    (
      'JD-SLCBNK-S',
      'UPI AutoPay for SAMPLEJOBS from slice a/c XX1234 for Rs. 700 is '
          'paused. UMN - 0a@slc - slice',
    ),
    (
      'AD-HDFCBK-S',
      'Autopay registered for NETFLIX of Rs 649.00 from A/c XX1234',
    ),
    (
      'AD-ICICIT-S',
      'Your UPI Autopay for Rs 199.00 towards SPOTIFY from A/c XX1234 is '
          'activated.',
    ),
    (
      'AD-AXISBK-S',
      'You have set up AutoPay of INR 500.00 to JIO from A/c no. XX1234 on '
          'UPI.',
    ),
    (
      'AD-AXISBK-S',
      'AutoPay of INR 500.00 to JIO from A/c no. XX1234 was modified '
          'successfully.',
    ),
  ]) {
    test('no payment: $body', () async {
      expect(await read([(sender, body)]), isEmpty);
    });
  }

  for (final (sender, body, amount) in [
    (
      'AD-HDFCBK-S',
      'Rs 649.00 debited from A/c XX1234 for Autopay created on 04-12-26 to '
          'NETFLIX. Ref 123456',
      64900,
    ),
    (
      'AD-ICICIT-S',
      'Autopay done: Rs 199.00 paid from A/c XX1234 to SPOTIFY. '
          'Ref 612345678901',
      19900,
    ),
    (
      'AD-AXISBK-S',
      'UPI AutoPay of INR 500.00 to JIO from A/c no. XX1234 successful. '
          'Ref 612345678901',
      50000,
    ),
    (
      'VM-SLCBNK-S',
      'Successfully paid Rs.64 from slice a/c XX1234 to JioHotstar on '
          '29-Nov-26 via UPI AutoPay. UMN - 0a@slc - slice',
      6400,
    ),
  ]) {
    test('still a payment: $body', () async {
      final row = (await read([(sender, body)])).single;
      expect(row.amount.value, amount);
      expect(row.ledgerClass, LedgerClass.spend);
    });
  }
}
