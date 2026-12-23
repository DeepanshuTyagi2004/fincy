import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/parse/parser.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  final bundle = loadBundle();
  final parser = Parser(bundle);
  final at = DateTime.utc(2026, 12, 23, 10);

  String? bankOf(String from) => parser.emailSender(from, const {})?.bank?.id;

  test('each sender is well formed and belongs to one bank', () {
    final owner = <String, String>{};
    for (final b in bundle.banks) {
      for (final s in b.emailSenders) {
        expect(s, matches(r'^[a-z0-9._-]*@[a-z0-9-]+(\.[a-z0-9-]+)+$'));
        expect(owner[s], isNull, reason: s);
        owner[s] = b.id;
        final address = s.startsWith('@') ? 'alerts$s' : s;
        expect(bankOf(address), b.id, reason: s);
      }
    }
  });

  test('a .bank.in domain covers its subdomains, a lookalike does not', () {
    expect(bankOf('noreply@alerts.jkb.bank.in'), 'jk');
    expect(bankOf('Noreply@Txn.Alerts.JKB.bank.in'), 'jk');
    for (final from in [
      'a@evil-jkb.bank.in',
      'a@jkb.bank.in.example.com',
      'a@jkbbank.in',
      'jkb.bank.in',
      'x.jkb.bank.in',
      // Outside .bank.in only the exact domain counts.
      'a@offers.sbicard.com',
      'a@evil.jkbmail.com',
    ]) {
      expect(bankOf(from), isNull, reason: from);
    }
  });

  test('a small credit is read from every bank that sends email', () async {
    final engine = await openTestEngine();
    addTearDown(engine.close);
    final banks = [
      for (final b in bundle.banks)
        if (b.emailSenders.isNotEmpty) b,
    ];
    for (final (i, b) in banks.indexed) {
      final s = b.emailSenders.last;
      final report = await engine.ingestEmails([
        emailOf(
          id: b.id,
          from: s.startsWith('@') ? 'alerts$s' : s,
          body:
              'Dear Customer, Rs ${120 + i}.00 has been credited to your '
              'account XX${1000 + i} by UPI from Asha Rao. Ref no '
              '${634512340000 + i}.',
          at: at.add(Duration(hours: i)),
        ),
      ]);
      expect(report.parsed, 1, reason: b.id);
    }
    final rows = await engine.watchLedger().first;
    expect(rows, hasLength(banks.length));
    expect(rows.map((e) => e.direction), everyElement(Direction.credit));
    expect([
      for (final r in rows)
        if (r.ledgerClass == LedgerClass.needsReview) r.bank,
    ], isEmpty);
  });

  group('a strict bank', () {
    Future<List<LedgerEntry>> read(String from, String body) async {
      final engine = await openTestEngine();
      addTearDown(engine.close);
      await engine.ingestEmails([emailOf(from: from, body: body, at: at)]);
      return engine.watchLedger().first;
    }

    for (final (from, body) in [
      (
        'offers@dbs.com',
        'Get Rs 5,00,000 credited to your account XX1234 from DBS instantly',
      ),
      (
        'x@airtelbank.com',
        'Insurance cover of Rs 2,00,000: premium Rs 20 paid from account '
            'XX1234 to LIC every year. Enrol today',
      ),
    ]) {
      test('holds "$body"', () async {
        final rows = await read(from, body);
        expect(
          rows.where((e) => e.ledgerClass != LedgerClass.needsReview),
          isEmpty,
        );
      });
    }

    test('counts an alert with a transaction date and no reference', () async {
      final rows = await read(
        'alerts@dbs.com',
        'Rs 20 debited from your account XX1234 to Asha Rao on 23-Dec-26.',
      );
      expect(rows.single.ledgerClass, LedgerClass.spend);
    });
  });

  test('payment companies send no bank mail', () {
    for (final from in [
      'no-reply@paytm.com',
      'a@paytmbank.com',
      'a@paytm.bank.in',
      'a@mobikwik.com',
    ]) {
      expect(bankOf(from), isNull, reason: from);
    }
  });

  test('a sender needs one @ and a full host', () {
    for (final from in ['a@x@jkb.bank.in', 'a@.jkb.bank.in', '@jkb.bank.in@']) {
      expect(bankOf(from), isNull, reason: from);
    }
  });
}
