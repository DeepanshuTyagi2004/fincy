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

  group('a strict email in doubt is held', () {
    for (final body in [
      'You spent Rs 5,000 at Croma on 12-12-2026 with your card XX1234. '
          'Convert it to easy EMI today.',
      'Your transaction of Rs 5,000 at Croma on 12-12-2026 using card XX1234 '
          'is eligible for EMI. Convert now.',
      'In November you spent Rs 45,000 from A/c XX1234 at Croma and others. '
          'Statement date 30-11-2026.',
      'Cheque for Rs 5,000 deposited to A/c XX1234 on 23-12-2026 from Asha '
          'Rao is in clearing.',
      'Rs 500 debited from A/c XX1234 to Asha Rao on 01-12-2026. Ref no '
          '634512345678.',
      'Reminder: Rs 500 paid from A/c XX1234 to Asha Rao on 23-12-2026.',
      'Get cashback: Rs 100 paid from A/c XX1234 to Asha Rao on 23-12-2026.',
      'Rs 5,000 credited to your A/c XX1234 on 23-12-2026. Personal loan offer.',
      'Total spends of Rs 5,000 debited from A/c XX1234 this month, on '
          '23-12-2026.',
      'Payment of Rs 500 from A/c XX1234 is pending. Ref no 634512345678.',
      'Your EMI of Rs 500 paid from A/c XX1234 is due on 23-12-2026.',
      'Summary of your transactions: Rs 500 debited from A/c XX1234 on '
          '23-12-2026.',
      'Rs 500 debited from A/c XX1234 to Asha Rao on Dec 12, 2026. Ref no '
          '634512345678.',
      'Request of Rs 500 paid from A/c XX1234 received on 23-12-2026.',
      'Win big! Rs 500 paid from A/c XX1234 to Asha Rao on 23-12-2026.',
      'You spent Rs 5,000 at Croma with card XX1234. Ref no 634512345678. '
          'Transaction date 12-12-2026. Tell us how it went.',
      'You spent Rs 5,000 at Croma with card XX1234. Ref no 634512345678.\n'
          'Date & time:\n12 Dec 2026',
      'Rs 500 debited from A/c XX1234 to Asha Rao. Ref no 634512345678. '
          'Date of transaction: Dec 12, 2026.',
      'Rs 5,000 credited to A/c XX1234 from Asha Rao on 23-12-2026. Funds are '
          'subject to cheque clearing.',
      'Rs 20 debited from your account XX1234 to Asha Rao. Ref no '
          '634512345678. Transaction date: 12/12.',
      'Rs 20 debited from your account XX1234 to Asha Rao on 12/12. Ref no '
          '634512345678.',
      'Get Rs 5,00,000 credited to your account XX1234 from DBS on '
          '23-12-2026.',
      'You will receive Rs 500 credited to your account XX1234 from DBS on '
          '23-12-2026.',
      'Get\nRs 500 credited to your account XX1234 from DBS. Ref no '
          '634512345678.',
      'You will\nreceive Rs 500 credited to your account XX1234 from DBS on '
          '23-12-2026.',
      'Rs 20 debited from your account XX1234 to Asha Rao on Dec 23, 25.',
      "Rs 20 debited from your account XX1234 to Asha Rao on Dec 23 '25.",
      'Rs 20 debited from your account XX1234 to Asha Rao on 23-12-1926.',
    ]) {
      test(body, () async {
        final engine = await openTestEngine();
        addTearDown(engine.close);
        await engine.ingestEmails([
          emailOf(from: 'alerts@dbs.com', body: body, at: at),
        ]);
        expect(
          (await engine.watchLedger().first).where(
            (e) => e.ledgerClass != LedgerClass.needsReview,
          ),
          isEmpty,
        );
      });
    }

    for (final body in [
      'Rs 20 debited from your account XX1234 to Asha Rao on 22-12-2026.',
      'Rs 20 debited from your account XX1234 to Asha Rao on Dec 23, 2026. '
          'Ref no 634512345678. If not done by you, call us. Never share your '
          'OTP.',
      'Rs 20 debited from your account XX1234 to Asha Rao. Ref no '
          '634512345678. Transaction date: 23/12.',
      'Rs 20 debited from your account XX1234 to Asha Rao on Dec 23.',
      'Rs 20 debited from your account XX1234 to Asha Rao on Dec 23, 26.',
      'Rs 20 debited from your account XX1234 to Asha Rao on Dec 23, 10:30.',
      'Rs 20 debited from your account XX1234 to Asha Rao on Dec 23, 10 AM.',
    ]) {
      test('a plain one counts: $body', () async {
        final engine = await openTestEngine();
        addTearDown(engine.close);
        await engine.ingestEmails([
          emailOf(from: 'alerts@dbs.com', body: body, at: at),
        ]);
        final rows = await engine.watchLedger().first;
        expect(rows.single.ledgerClass, LedgerClass.spend);
      });
    }
  });

  test('a credit alert counts, unlike an invitation to one', () async {
    final engine = await openTestEngine();
    addTearDown(engine.close);
    await engine.ingestEmails([
      emailOf(
        from: 'alerts@dbs.com',
        body:
            'Rs 5,00,000 credited to your account XX1234 from DBS on '
            '23-12-2026.',
        at: at,
      ),
    ]);
    final row = (await engine.watchLedger().first).single;
    expect(row.ledgerClass, isNot(LedgerClass.needsReview));
  });

  test('a sender the user added is trusted, under its bank', () async {
    final engine = await openTestEngine();
    addTearDown(engine.close);
    await engine.addEmailSender('alerts@dbs.com');
    await engine.ingestEmails([
      emailOf(
        from: 'alerts@dbs.com',
        body: 'Rs 20 debited from your account XX1234 to Asha Rao.',
        at: at,
      ),
    ]);
    final row = (await engine.watchLedger().first).single;
    expect(row.ledgerClass, LedgerClass.spend);
    expect(
      row.bank,
      parser.rowNameOf(bundle.banks.firstWhere((b) => b.id == 'dbs')),
    );
  });

  group(
    'the time to read an email grows with its length, on a long run of',
    () {
      final sender = parser.emailSender('alerts@dbs.com', const {})!;
      Duration read(String unit, int length) {
        final email = emailOf(
          from: 'alerts@dbs.com',
          body:
              'Rs 20 debited from your account XX1234 '
              '${unit.trim().isEmpty ? 'on date' : ''}'
              '${unit * (length ~/ unit.length)}x',
          at: at,
        );
        final watch = Stopwatch()..start();
        parser.parseEmail(email, sender);
        return watch.elapsed;
      }

      for (final unit in [
        ' ',
        '\n',
        '\n ',
        '\r\n',
        '.',
        '!',
        '?',
        '.!?',
        ' transaction date',
        ' subject to',
      ]) {
        test('"${unit.replaceAll('\n', r'\n').replaceAll('\r', r'\r')}"', () {
          // Four times the text takes about 4 times as long, and 16 times when
          // the reading is quadratic. A busy machine only adds time, so the
          // quickest of several tries is compared, not the clock.
          var short = read(unit, 12500);
          var long = read(unit, 50000);
          for (var i = 0; i < 8 && (i < 3 || long >= short * 8); i++) {
            final (s, l) = (read(unit, 12500), read(unit, 50000));
            if (s < short) short = s;
            if (l < long) long = l;
          }
          expect(long, lessThan(short * 8));
        });
      }
    },
  );

  group('a strict email with a footer counts', () {
    const alert =
        'Rs 20 debited from your account XX1234 to Asha Rao on 23-12-2026. ';
    for (final footer in [
      'As per RBI circular dated 06-07-2017, report fraud within 3 days.',
      'Transaction date: 22-12-2026. See the RBI circular of 06-07-2017.',
      'Keep your cheque book safe.',
      'This transaction can be disputed by calling 1800111222.',
      'For offers visit our website.',
      'Calls will be recorded.',
    ]) {
      test(footer, () async {
        final engine = await openTestEngine();
        addTearDown(engine.close);
        await engine.ingestEmails([
          emailOf(from: 'alerts@dbs.com', body: '$alert$footer', at: at),
        ]);
        final row = (await engine.watchLedger().first).single;
        expect(row.ledgerClass, LedgerClass.spend);
      });
    }
  });

  group('a strict email is not counted for its subject', () {
    for (final subject in [
      'An offer for you',
      'Payment reminder',
      'Your account statement',
    ]) {
      test(subject, () async {
        final engine = await openTestEngine();
        addTearDown(engine.close);
        await engine.ingestEmails([
          emailOf(
            from: 'alerts@dbs.com',
            subject: subject,
            body:
                'Rs 20 debited from your account XX1234 to Asha Rao on '
                '23-12-2026.',
            at: at,
          ),
        ]);
        // An offer is not even read as a payment; the rest wait in review.
        expect(
          (await engine.watchLedger().first).map((e) => e.ledgerClass),
          everyElement(LedgerClass.needsReview),
        );
      });
    }
  });
}
