import 'package:fincy_engine/fincy_engine.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  late FincyEngine engine;

  setUp(() async => engine = await openTestEngine());
  tearDown(() => engine.close());

  Future<List<LedgerEntry>> ledger() => engine.watchLedger().first;

  DateTime t(int h, int m) => DateTime.utc(2026, 12, 8, h, m);

  // HDFC card SMS. The IST date in the body is `h:m` + 5:30.
  IncomingSms cardSms(int h, int m, {int amount = 499}) => smsOf(
    'Rs.$amount spent on HDFC Bank Card x1234 at SWIGGY on '
    '2026-12-08:${(h + 5 + (m + 30) ~/ 60).toString().padLeft(2, '0')}:'
    '${((m + 30) % 60).toString().padLeft(2, '0')}:00.',
    t(h, m),
  );

  IncomingEmail cardEmail(int h, int m, {String id = 'e1', int amount = 499}) =>
      emailOf(
        id: id,
        body:
            'Rs.$amount.00 is debited from your HDFC Bank Credit Card ending '
            '1234 towards SWIGGY on 08 Dec, 2026 at 15:30:00.',
        at: t(h, m),
      );

  test('merges email into SMS without reference', () async {
    await engine.ingest([cardSms(10, 0)]);
    final report = await engine.ingestEmails([cardEmail(10, 20)]);
    expect(report.parsed, 1);
    final entry = (await ledger()).single;
    expect(entry.channels, {Channel.sms, Channel.email});
    expect(entry.amount.value, 49900);
    expect(entry.unsure, isFalse);
  });

  test('an HDFC NEFT credit SMS and its email alert are one row', () async {
    await engine.ingest([
      smsOf(
        'Update! INR 93,089.00 deposited in HDFC Bank A/c XX1234 on '
        '02-DEC-26 for NEFT Cr-ICIC0099999-ACME TECH SOLUTIONS PVT LTD-'
        'Ravi Kumar-INXXXXXXXXXX0353.Avl bal INR 93,160.80. Cheque deposits '
        'in A/C are subject to clearing',
        t(10, 0),
        sender: 'AD-HDFCBK-S',
      ),
    ]);
    await engine.ingestEmails([
      emailOf(
        body:
            'Dear Customer, Amount of INR 93,089.00 has been credited to A/c '
            'XX1234 at MUMBAI on account of NEFT on 02-DEC-2026.',
        at: t(10, 5),
      ),
    ]);
    final entry = (await ledger()).single;
    expect(entry.channels, {Channel.sms, Channel.email});
    expect(entry.amount.value, 9308900);
    expect(entry.counterparty, 'ACME TECH SOLUTIONS PVT LTD');
  });

  group('a generic SMS and the bank\'s own alert for one payment', () {
    IncomingSms alert(int h, int m) => smsOf(
      'Sent Rs.1200.00\nFrom HDFC Bank A/C *1234\nTo BESCOM\nOn 08/12/26\n'
      'Ref 634512345678\nNot You?',
      t(h, m),
    );
    IncomingSms thanks(int h, int m, {String amount = '1,200.00'}) => smsOf(
      'Thank you! Your bill payment of Rs $amount for BESCOM is successful',
      t(h, m),
    );

    test('alert first, then the thank-you: one row', () async {
      await engine.ingest([alert(10, 0)]);
      await engine.ingest([thanks(10, 2)]);
      final entry = (await ledger()).single;
      expect(entry.amount.value, 120000);
      expect(entry.counterparty, 'BESCOM');
    });

    test('thank-you first, then the alert: one row, alert facts win', () async {
      await engine.ingest([thanks(10, 2)]);
      await engine.ingest([alert(10, 0)]);
      final entry = (await ledger()).single;
      expect(entry.occurredAt, t(10, 0));
      expect(entry.counterparty, 'BESCOM');
      expect(entry.unsure, isFalse);
    });

    test('a different amount stays apart', () async {
      await engine.ingest([alert(10, 0), thanks(10, 2, amount: '999.00')]);
      expect(await ledger(), hasLength(2));
    });

    IncomingSms sent(String to, int h, int m, {String ref = '634512345678'}) =>
        smsOf(
          'Sent Rs.100.00\nFrom HDFC Bank A/C *1234\nTo $to\nOn 08/12/26\n'
          'Ref $ref\nNot You?',
          t(h, m),
        );
    IncomingSms paid(String to, int h, int m) =>
        smsOf('Rs 100.00 paid to $to from A/c XX1234 on 08-12-26', t(h, m));

    test('a different payee is a different payment, in either order', () async {
      await engine.ingest([sent('RAVI', 10, 0)]);
      await engine.ingest([paid('SURESH', 10, 3)]);
      expect(await ledger(), hasLength(2));
    });

    test('a different payee, generic first, is two payments', () async {
      await engine.ingest([paid('SURESH', 10, 0)]);
      await engine.ingest([sent('RAVI', 10, 3)]);
      expect(await ledger(), hasLength(2));
    });

    test('a different reference is a different payment', () async {
      await engine.ingest([sent('RAVI', 10, 0)]);
      await engine.ingest([
        smsOf(
          'Rs 100.00 debited from A/c XX1234 on 08-12-26. UPI Ref 999999999',
          t(10, 2),
        ),
      ]);
      expect(await ledger(), hasLength(2));
    });

    test('generic C, template A, generic B are three payments', () async {
      await engine.ingest([paid('CAROL', 10, 0)]);
      await engine.ingest([sent('ALICE', 10, 1)]);
      await engine.ingest([paid('BOB', 10, 2)]);
      expect(await ledger(), hasLength(3));
    });

    test('a second generic SMS never joins a row that has one', () async {
      await engine.ingest([sent('RAVI', 10, 0)]);
      await engine.ingest([thanks(10, 1)]);
      await engine.ingest([thanks(10, 2)]);
      expect(await ledger(), hasLength(2));
    });

    group('a UPI payment and the bank\'s "payment successful" text', () {
      IncomingSms kotakSent() => smsOf(
        'Sent Rs.1200.00 from Kotak Bank AC X1234 to bescom@hdfcbank on '
        '08-12-26.UPI Ref 634512345678. Not you? Call 1800',
        t(10, 0),
        sender: 'AD-KOTAKB',
      );
      for (final wording in [
        'Your payment of Rs 1,200.00 to BESCOM via Kotak UPI is successful',
        'Rs 1,200.00 paid towards BESCOM electricity bill via Kotak UPI',
      ]) {
        IncomingSms generic() => smsOf(wording, t(10, 3), sender: 'AD-KOTAKB');

        test('template first: one row, spend 1200', () async {
          await engine.ingest([kotakSent()]);
          await engine.ingest([generic()]);
          expect(await ledger(), hasLength(1));
          expect((await engine.monthSummary(2026, 12)).spend.value, 120000);
        });

        test('generic first: one row, spend 1200', () async {
          await engine.ingest([generic()]);
          await engine.ingest([kotakSent()]);
          expect(await ledger(), hasLength(1));
          expect((await engine.monthSummary(2026, 12)).spend.value, 120000);
        });
      }
    });

    test(
      'two different UPI ids are two payments, the second in review',
      () async {
        await engine.ingest([
          smsOf(
            'Sent Rs.1200.00 from Kotak Bank AC X1234 to bescom@hdfcbank on '
            '08-12-26.UPI Ref 634512345678. Not you? Call 1800',
            t(10, 0),
            sender: 'AD-KOTAKB',
          ),
        ]);
        await engine.ingest([
          smsOf(
            'Rs 1,200.00 paid to VPA suresh@ybl from A/c XX1234 successful',
            t(10, 3),
            sender: 'AD-KOTAKB',
          ),
        ]);
        final summary = await engine.monthSummary(2026, 12);
        expect(await ledger(), hasLength(2));
        expect(summary.spend.value, 120000);
        expect(summary.needsReview, 1);
      },
    );

    test('a conflicting payee is held for review, out of the totals', () async {
      await engine.ingest([sent('RAVI', 10, 0)]);
      await engine.ingest([paid('SURESH', 10, 3)]);
      final summary = await engine.monthSummary(2026, 12);
      expect(await ledger(), hasLength(2));
      expect(summary.spend.value, 10000);
      expect(summary.needsReview, 1);
    });

    test('generic first, then a conflicting template: one counts', () async {
      await engine.ingest([paid('SURESH', 10, 0)]);
      await engine.ingest([sent('RAVI', 10, 3)]);
      final summary = await engine.monthSummary(2026, 12);
      expect(summary.spend.value, 10000);
      expect(summary.needsReview, 1);
    });

    test('two alerts that fit: the thank-you does not pick one', () async {
      await engine.ingest([
        alert(10, 0),
        smsOf(
          'Sent Rs.1200.00\nFrom HDFC Bank A/C *1234\nTo BESCOM\n'
          'On 08/12/26\nRef 634500000001\nNot You?',
          t(10, 3),
        ),
      ]);
      await engine.ingest([thanks(10, 4)]);
      expect(await ledger(), hasLength(3));
    });

    group('joins only on evidence that it is one payment', () {
      IncomingSms kotakTo(String upi, int h, int m) => smsOf(
        'Sent Rs.100.00 from Kotak Bank AC X1234 to $upi on 08-12-26.UPI Ref '
        '400000000015. Not you? Call 1800',
        t(h, m),
        sender: 'AD-KOTAKB',
      );
      IncomingSms kotak(String body, int h, int m) =>
          smsOf(body, t(h, m), sender: 'AD-KOTAKB');
      Future<(int, int, int)> totals() async {
        final s = await engine.monthSummary(2026, 12);
        return ((await ledger()).length, s.spend.value, s.needsReview);
      }

      test('a name not in the UPI id: two rows, one in review', () async {
        await engine.ingest([kotakTo('ravi.k@okbank', 10, 0)]);
        await engine.ingest([
          kotak('Rs 100.00 paid to SURESH via UPI. Thank you', 10, 3),
        ]);
        expect(await totals(), (2, 10000, 1));
      });

      test('generic first, a name not in the UPI id: the alert keeps its '
          'own payee', () async {
        await engine.ingest([
          kotak('Rs 100.00 paid to SURESH via UPI. Thank you', 10, 0),
        ]);
        await engine.ingest([kotakTo('ravi.k@okbank', 10, 3)]);
        expect(await totals(), (2, 10000, 1));
        final alert = (await ledger()).firstWhere(
          (e) => e.upiId == 'ravi.k@okbank',
        );
        expect(alert.counterparty, isNull);
        expect(alert.ledgerClass, LedgerClass.spend);
      });

      test('a name inside the UPI id: one row', () async {
        await engine.ingest([kotakTo('ravi.k@okbank', 10, 0)]);
        await engine.ingest([
          kotak('Rs 100.00 paid to Ravi via UPI. Thank you', 10, 3),
        ]);
        expect(await totals(), (1, 10000, 0));
      });

      test(
        'generic first, a name inside the UPI id: one row that counts',
        () async {
          await engine.ingest([
            kotak('Rs 100.00 paid to Ravi via UPI. Thank you', 10, 0),
          ]);
          await engine.ingest([kotakTo('ravi.k@okbank', 10, 3)]);
          expect(await totals(), (1, 10000, 0));
        },
      );

      test('an account-less debit with no payee is not joined', () async {
        await engine.ingest([kotakTo('ravi.k@okbank', 10, 0)]);
        await engine.ingest([kotak('Rs 100.00 debited via UPI', 10, 3)]);
        expect(await totals(), (2, 10000, 1));
      });

      test('the same account and no payee is not enough', () async {
        await engine.ingest([kotakTo('ravi.k@okbank', 10, 0)]);
        await engine.ingest([
          kotak('Rs 100.00 debited from A/c XX1234 via UPI', 10, 3),
        ]);
        expect(await totals(), (2, 10000, 1));
      });

      test('the same reference joins', () async {
        await engine.ingest([kotakTo('ravi.k@okbank', 10, 0)]);
        await engine.ingest([
          kotak(
            'Rs 100.00 debited from A/c XX1234. UPI Ref 400000000015',
            10,
            3,
          ),
        ]);
        expect(await totals(), (1, 10000, 0));
      });

      test('"Dr Ravi" and "Dr Suresh" are two payees', () async {
        await engine.ingest([sent('Dr Ravi', 10, 0)]);
        await engine.ingest([
          smsOf('Rs 100.00 paid to Dr Suresh. Thank you', t(10, 3)),
        ]);
        expect(await totals(), (2, 10000, 1));
      });

      test('"Dr Ravi" and "Dr. Ravi Kumar" are one payee', () async {
        await engine.ingest([sent('Dr Ravi', 10, 0)]);
        await engine.ingest([
          smsOf('Rs 100.00 paid to Dr. Ravi Kumar. Thank you', t(10, 3)),
        ]);
        expect(await totals(), (1, 10000, 0));
      });

      test('two alerts with the same payee: the thank-you is held', () async {
        await engine.ingest([sent('RAVI', 10, 0)]);
        await engine.ingest([sent('RAVI', 10, 1, ref: '634500000002')]);
        await engine.ingest([
          smsOf('Rs 100.00 paid to RAVI from A/c XX1234. Thank you', t(10, 3)),
        ]);
        expect(await totals(), (3, 20000, 1));
      });

      test('a template over two fitting guesses holds both', () async {
        await engine.ingest([
          smsOf('Rs 100.00 paid to RAVI from A/c XX1234', t(10, 0)),
          smsOf('Rs 100.00 sent to RAVI from A/c XX1234', t(10, 1)),
        ]);
        expect((await totals()).$2, 20000);
        await engine.ingest([sent('RAVI', 10, 3)]);
        expect(await totals(), (3, 10000, 2));
      });

      test('a bare thank-you joins either way, and counts', () async {
        await engine.ingest([
          smsOf(
            'Thank you! Your bill payment of Rs 100.00 for Bescom Ltd is '
            'successful',
            t(10, 0),
          ),
        ]);
        expect(await totals(), (1, 0, 1));
        await engine.ingest([sent('BESCOM', 10, 2)]);
        expect(await totals(), (1, 10000, 0));
      });
    });
  });

  test('merges SMS into an email-first row, and SMS facts win', () async {
    await engine.ingestEmails([
      emailOf(
        from: 'alerts@hdfcbank.net',
        body:
            'Rs.499.00 is debited from your HDFC Bank Credit Card ending 1234 '
            'towards Swiggy Instamart on 08 Dec, 2026.',
        at: t(10, 20),
      ),
    ]);
    await engine.ingest([cardSms(10, 0)]);
    final entry = (await ledger()).single;
    expect(entry.channels, {Channel.sms, Channel.email});
    expect(entry.counterparty, 'SWIGGY');
    expect(entry.occurredAt, t(10, 0));
  });

  test('ambiguous email stays separate and unsure', () async {
    await engine.ingest([cardSms(10, 0), cardSms(10, 5)]);
    await engine.ingestEmails([cardEmail(10, 20)]);
    final entries = await ledger();
    expect(entries, hasLength(3));
    final fromEmail = entries.singleWhere(
      (e) => e.channels.contains(Channel.email),
    );
    expect(fromEmail.channels, {Channel.email});
    expect(fromEmail.unsure, isTrue);
    expect(entries.where((e) => e.unsure), hasLength(1));
    // Confirming it clears the doubt and survives the next import.
    await engine.confirmLooksRight(fromEmail.id);
    expect((await ledger()).where((e) => e.unsure), isEmpty);
  });

  group('a held generic guess is not a cross-channel candidate', () {
    IncomingSms rival(int h, int m) =>
        smsOf('Rs 499.00 paid to ZOMATO from A/c XX1234', t(h, m));
    Future<(int, int)> totals() async => (
      (await ledger()).length,
      (await engine.monthSummary(2026, 12)).spend.value,
    );

    test(
      'card alert, rival guess, then the email: spend counts once',
      () async {
        await engine.ingest([cardSms(10, 0)]);
        await engine.ingest([rival(10, 2)]);
        await engine.ingestEmails([cardEmail(10, 20)]);
        expect(await totals(), (2, 49900));
        final card = (await ledger()).singleWhere(
          (e) => e.channels.contains(Channel.email),
        );
        expect(card.channels, {Channel.sms, Channel.email});
      },
    );

    test('email first, then the card alert and the rival guess', () async {
      await engine.ingestEmails([cardEmail(10, 20)]);
      await engine.ingest([cardSms(10, 0)]);
      await engine.ingest([rival(10, 2)]);
      expect(await totals(), (2, 49900));
    });

    test('rival guess first, then the card alert and the email', () async {
      await engine.ingest([rival(10, 0)]);
      await engine.ingest([cardSms(10, 2)]);
      await engine.ingestEmails([cardEmail(10, 20)]);
      expect(await totals(), (2, 49900));
    });

    test('an ambiguous arrival waits in review, out of the totals', () async {
      await engine.ingest([cardSms(10, 0), cardSms(10, 5)]);
      await engine.ingestEmails([cardEmail(10, 20)]);
      final summary = await engine.monthSummary(2026, 12);
      expect(await ledger(), hasLength(3));
      expect(summary.spend.value, 99800);
      expect(summary.needsReview, 1);
    });
  });

  test('a second email finds the one SMS row left without an email', () async {
    await engine.ingest([cardSms(10, 0), cardSms(16, 50)]);
    await engine.ingestEmails([cardEmail(10, 10, id: 'e1')]);
    await engine.ingestEmails([cardEmail(10, 20, id: 'e2')]);
    final entries = await ledger();
    // e1 merged into the 10:00 SMS; e2 has no free candidate in 6 h, so it
    // stands alone and is not asked about.
    expect(entries, hasLength(3));
    expect(entries.where((e) => e.unsure), isEmpty);
  });

  test('email outside 6 h is not merged', () async {
    await engine.ingest([cardSms(10, 0)]);
    await engine.ingestEmails([cardEmail(17, 0)]);
    expect(await ledger(), hasLength(2));
  });

  test('notification merges into SMS inside 15 min', () async {
    await engine.ingest([cardSms(10, 0)]);
    await engine.ingestNotifications([
      notificationOf(title: 'Paid ₹499 to Swiggy', text: 'Done', at: t(10, 10)),
    ]);
    final entry = (await ledger()).single;
    expect(entry.channels, {Channel.sms, Channel.notification});
    expect(entry.bank, 'HDFC');
  });

  test('notification outside 15 min not merged', () async {
    await engine.ingest([cardSms(10, 0)]);
    await engine.ingestNotifications([
      notificationOf(title: 'Paid ₹499 to Swiggy', text: 'Done', at: t(10, 20)),
    ]);
    final entries = await ledger();
    expect(entries, hasLength(2));
    expect(entries.where((e) => e.unsure), isEmpty);
  });

  test(
    'a notification row learns its bank from the SMS that follows',
    () async {
      await engine.ingestNotifications([
        notificationOf(
          title: 'Paid ₹499 to Swiggy',
          text: 'Done',
          at: t(10, 10),
        ),
      ]);
      expect((await ledger()).single.bank, 'Google Pay');
      await engine.ingest([cardSms(10, 0)]);
      final entry = (await ledger()).single;
      expect(entry.bank, 'HDFC');
      expect(entry.channels, {Channel.sms, Channel.notification});
    },
  );

  test('email, notification and SMS of one payment are one row', () async {
    await engine.ingest([cardSms(10, 0)]);
    await engine.ingestNotifications([
      notificationOf(title: 'Paid ₹499 to Swiggy', text: 'Done', at: t(10, 5)),
    ]);
    await engine.ingestEmails([cardEmail(10, 8)]);
    expect((await ledger()).single.channels, {
      Channel.sms,
      Channel.notification,
      Channel.email,
    });
  });

  test('different bank or account is not merged', () async {
    await engine.ingest([cardSms(10, 0)]);
    await engine.ingestEmails([
      emailOf(
        from: 'alerts@icicibank.com',
        body:
            'INR 499.00 spent using ICICI Bank Card XX4321 on 08-Dec-26 on SWIGGY.',
        at: t(10, 10),
      ),
      emailOf(
        id: 'm2',
        body:
            'Rs.499.00 is debited from your HDFC Bank Credit Card ending '
            '9999 towards SWIGGY on 08 Dec, 2026.',
        at: t(10, 11),
      ),
    ]);
    expect(await ledger(), hasLength(3));
  });

  test('a different amount or direction is not merged', () async {
    await engine.ingest([cardSms(10, 0)]);
    await engine.ingestEmails([
      cardEmail(10, 10, id: 'a', amount: 500),
      emailOf(
        id: 'b',
        body: 'Rs. 499.00 has been credited to account 1234 from VPA x@okaxis',
        at: t(10, 11),
      ),
    ]);
    expect(await ledger(), hasLength(3));
  });

  test('an unclear direction is never merged', () async {
    await engine.ingest([cardSms(10, 0)]);
    await engine.addEmailSender('x@y.example');
    await engine.ingestEmails([
      emailOf(
        from: 'x@y.example',
        body: 'Rs.499.00 debited and credited on card x1234',
        at: t(10, 10),
      ),
    ]);
    expect(await ledger(), hasLength(2));
  });

  test('a typed-in entry is not a candidate', () async {
    await engine.addManualExpense(
      amount: const Paise(49900),
      occurredAt: t(10, 0),
      label: 'Swiggy',
    );
    await engine.ingestEmails([cardEmail(10, 10)]);
    expect(await ledger(), hasLength(2));
  });

  test('reference match wins over window', () async {
    await engine.ingest([
      smsOf(
        'Sent Rs.499.00\nFrom HDFC Bank A/C x1234\nTo SWIGGY\nOn 08/12/26\nRef 111111111111',
        t(10, 0),
      ),
      smsOf(
        'Sent Rs.499.00\nFrom HDFC Bank A/C x1234\nTo SWIGGY\nOn 08/12/26\nRef 222222222222',
        t(10, 5),
      ),
    ]);
    final report = await engine.ingestEmails([
      emailOf(
        body:
            'Dear Customer,\nRs. 499.00 has been debited from account 1234 to '
            'VPA swiggy@icici on 08-12-26. Your UPI transaction reference '
            'number is 111111111111.',
        at: t(10, 30),
      ),
    ]);
    expect(report.parsed, 1);
    final entries = await ledger();
    expect(entries, hasLength(2));
    final merged = entries.singleWhere(
      (e) => e.channels.contains(Channel.email),
    );
    expect(merged.occurredAt, t(10, 0));
    expect(merged.unsure, isFalse);
    expect(merged.upiId, 'swiggy@icici');
  });

  group('two different bank references are two payments', () {
    IncomingSms upiSms(String ref) => smsOf(
      'Sent Rs.499.00\nFrom HDFC Bank A/C x1234\nTo SWIGGY\nOn 08/12/26\n'
      'Ref $ref',
      t(10, 0),
    );
    IncomingEmail upiEmail(String ref) => emailOf(
      body:
          'Dear Customer,\nRs. 499.00 has been debited from account 1234 to '
          'VPA swiggy@icici on 08-12-26. Your UPI transaction reference '
          'number is $ref.',
      at: t(10, 20),
    );
    IncomingSms neftSms(String utr) => smsOf(
      'An amount of INR 8,709.55 has been credited to XXXXXXX111 on '
      '08/12/2026 towards NEFT by Sender ACME CORP, IFSC TEST0100000, Sender '
      'A/c XXXX8144, TEST BANK, Mumbai, UTR $utr, Total Avail. Bal INR '
      '17,148.17- Canara Bank',
      t(10, 0),
      sender: 'VM-CANBNK-S',
    );
    IncomingEmail neftEmail(String utr) => emailOf(
      from: 'canarabank@canarabank.com',
      subject: 'Incoming NEFT/RTGS Transaction',
      body:
          'An amount of INR 8,709.55 has been credited to XXX111 on 08/12/2026 '
          'towards NEFT by Sender ACME CORP, IFSC TEST0100000, Sender A/c '
          'XXXX8144, TEST BANK, Mumbai, UTR $utr, Total Avail. Bal INR '
          '17148.17- Canara Bank',
      at: t(10, 20),
    );

    test('two UPI references, SMS first: two rows', () async {
      await engine.ingest([upiSms('111111111111')]);
      await engine.ingestEmails([upiEmail('222222222222')]);
      expect(await ledger(), hasLength(2));
    });

    test('two UPI references, email first: two rows', () async {
      await engine.ingestEmails([upiEmail('222222222222')]);
      await engine.ingest([upiSms('111111111111')]);
      expect(await ledger(), hasLength(2));
    });

    test('two NEFT UTRs: two rows', () async {
      await engine.ingest([neftSms('TESTN00000000001')]);
      await engine.ingestEmails([neftEmail('TESTN00000000002')]);
      expect(await ledger(), hasLength(2));
    });

    test('a bank\'s own number next to a UPI reference still merges', () async {
      await engine.ingest([upiSms('111111111111')]);
      await engine.ingestEmails([upiEmail('99887766')]);
      expect((await ledger()).single.channels, {Channel.sms, Channel.email});
    });

    test('a UTR next to a 12-digit reference still merges', () async {
      await engine.ingest([neftSms('TESTN00000000001')]);
      await engine.ingestEmails([neftEmail('111111111111')]);
      expect((await ledger()).single.channels, {Channel.sms, Channel.email});
    });
  });

  test('SMS fields win, email fills null counterparty', () async {
    await engine.ingest([
      smsOf('Rs 499.00 debited from HDFC Bank Card x1234', t(10, 0)),
    ]);
    expect((await ledger()).single.counterparty, isNull);
    await engine.ingestEmails([cardEmail(10, 20)]);
    final entry = (await ledger()).single;
    expect(entry.counterparty, 'SWIGGY');
    expect(entry.occurredAt, t(10, 0));
    expect(entry.bank, 'HDFC');
    expect(entry.channels, {Channel.sms, Channel.email});
  });

  test(
    'a notification fills what an SMS row lacks and keeps its bank',
    () async {
      await engine.ingest([
        smsOf('Rs 499.00 debited from HDFC Bank Card x1234', t(10, 0)),
      ]);
      await engine.ingestNotifications([
        notificationOf(
          title: 'Paid ₹499 to Swiggy',
          text: 'Done',
          at: t(10, 3),
        ),
      ]);
      final entry = (await ledger()).single;
      expect(entry.counterparty, 'Swiggy');
      expect(entry.bank, 'HDFC');
      expect(entry.method, PaymentMethod.card);
    },
  );

  test('an email names the bank of a notification row', () async {
    await engine.ingestNotifications([
      notificationOf(title: 'Paid ₹499 to Swiggy', text: 'Done', at: t(10, 10)),
    ]);
    await engine.ingestEmails([cardEmail(10, 20)]);
    final entry = (await ledger()).single;
    expect(entry.bank, 'HDFC');
    expect(entry.channels, {Channel.notification, Channel.email});
  });

  test(
    'email first then SMS with same reference takes SMS bank and time',
    () async {
      await engine.ingestEmails([
        emailOf(
          from: 'alerts@hdfcbank.net',
          body:
              'Dear Customer,\nRs. 499.00 has been debited from account 1234 to '
              'VPA swiggy@icici on 08-12-26. Your UPI transaction reference '
              'number is 111111111111.',
          at: t(10, 20),
        ),
      ]);
      await engine.ingest([
        smsOf(
          'Sent Rs.499.00\nFrom HDFC Bank A/C x1234\nTo SWIGGY\nOn 08/12/26\nRef 111111111111',
          t(10, 0),
        ),
      ]);
      final entry = (await ledger()).single;
      expect(entry.channels, {Channel.sms, Channel.email});
      expect(entry.bank, 'HDFC');
      expect(entry.occurredAt, t(10, 0));
    },
  );

  test(
    'companion SMS does not overwrite notification time and method',
    () async {
      await engine.ingestNotifications([
        notificationOf(title: 'Paid ₹106 to Ravi', text: 'Done', at: t(10, 0)),
      ]);
      await engine.ingest([
        IncomingSms(
          sender: 'VM-CANBNK',
          body: RawText(
            'An amount of INR 106.00 has been DEBITED to your account XXX111 on '
            '21/02/2026. Total Avail.bal INR 2,703.13.. Dial 1930 to report '
            'cyber fraud- Canara Bank',
          ),
          receivedAt: t(10, 2),
        ),
      ]);
      final entry = (await ledger()).single;
      expect(entry.channels, {Channel.sms, Channel.notification});
      expect(entry.occurredAt, t(10, 0));
      expect(entry.method, PaymentMethod.upi);
    },
  );

  test('email 2 h after SMS+notification row merges', () async {
    await engine.ingest([cardSms(10, 0)]);
    await engine.ingestNotifications([
      notificationOf(title: 'Paid ₹499 to Swiggy', text: 'Done', at: t(10, 5)),
    ]);
    await engine.ingestEmails([cardEmail(12, 0)]);
    expect((await ledger()).single.channels, {
      Channel.sms,
      Channel.notification,
      Channel.email,
    });
  });

  group('a different payee is a different payment (#103)', () {
    IncomingSms cardAt(String shop, int h, int m) => smsOf(
      'Rs.499 spent on HDFC Bank Card x1234 at $shop on '
      '2026-12-08:${(h + 5 + (m + 30) ~/ 60).toString().padLeft(2, '0')}:'
      '${((m + 30) % 60).toString().padLeft(2, '0')}:00.',
      t(h, m),
    );
    IncomingEmail emailAt(String shop, int h, int m) => emailOf(
      body:
          'Rs.499.00 is debited from your HDFC Bank Credit Card ending '
          '1234 towards $shop on 08 Dec, 2026 at 15:30:00.',
      at: t(h, m),
    );
    IncomingSms genericPaid(String to, int h, int m) =>
        smsOf('Rs 499.00 paid to $to from A/c XX1234 on 08-12-26', t(h, m));
    Future<int> spend() async =>
        (await engine.monthSummary(2026, 12)).spend.value;

    test('ZOMATO SMS, then SWIGGY email: two rows, both counted', () async {
      await engine.ingest([cardAt('ZOMATO', 10, 0)]);
      await engine.ingestEmails([emailAt('SWIGGY', 10, 20)]);
      expect(await ledger(), hasLength(2));
      expect(await spend(), 99800);
    });

    test('SWIGGY email, then ZOMATO SMS: two rows, both counted', () async {
      await engine.ingestEmails([emailAt('SWIGGY', 10, 0)]);
      await engine.ingest([cardAt('ZOMATO', 10, 20)]);
      expect(await ledger(), hasLength(2));
      expect(await spend(), 99800);
    });

    test(
      'a generic "paid to ZOMATO" SMS stays apart from a SWIGGY email',
      () async {
        await engine.ingestEmails([emailAt('SWIGGY', 10, 0)]);
        await engine.ingest([genericPaid('ZOMATO', 10, 20)]);
        expect(await ledger(), hasLength(2));
        expect(await spend(), 99800);
      },
    );

    test('ZOMATO SMS, then a SWIGGY notification: two rows', () async {
      await engine.ingest([cardAt('ZOMATO', 10, 0)]);
      await engine.ingestNotifications([
        notificationOf(
          title: 'Paid ₹499 to Swiggy',
          text: 'Done',
          at: t(10, 5),
        ),
      ]);
      expect(await ledger(), hasLength(2));
      expect(await spend(), 99800);
    });

    test('a SWIGGY notification, then a ZOMATO SMS: two rows', () async {
      await engine.ingestNotifications([
        notificationOf(
          title: 'Paid ₹499 to Swiggy',
          text: 'Done',
          at: t(10, 0),
        ),
      ]);
      await engine.ingest([cardAt('ZOMATO', 10, 5)]);
      expect(await ledger(), hasLength(2));
    });

    test('a bank\'s name for an unlisted merchant still merges', () async {
      await engine.ingest([cardAt('BUNDL TECHNOLOGIES', 10, 0)]);
      await engine.ingestEmails([emailAt('Swiggy', 10, 20)]);
      expect(await ledger(), hasLength(1));
      expect(await spend(), 49900);
    });

    test('an alias of the same merchant merges', () async {
      await engine.ingest([cardAt('SWIGGY LIMITED', 10, 0)]);
      await engine.ingestEmails([emailAt('Swiggy', 10, 20)]);
      expect(await ledger(), hasLength(1));
    });

    test('two person names are two payments', () async {
      await engine.ingestEmails([emailAt('RAVI KUMAR', 10, 0)]);
      await engine.ingest([genericPaid('SURESH SINGH', 10, 20)]);
      expect(await ledger(), hasLength(2));
    });

    test('Swiggy and Swiggy Instamart, one order, are one row', () async {
      await engine.ingest([cardAt('SWIGGY', 10, 0)]);
      await engine.ingestEmails([emailAt('Swiggy Instamart', 10, 20)]);
      expect(await ledger(), hasLength(1));
    });

    test('unknown shop names spelled differently still merge', () async {
      await engine.ingest([cardAt('Swigy', 10, 0)]);
      await engine.ingestEmails([emailAt('Zomatoo', 10, 20)]);
      expect(await ledger(), hasLength(1));
    });

    test('SHARMAJI and Sharma Ji Stores still merge', () async {
      await engine.ingest([cardAt('SHARMAJI', 10, 0)]);
      await engine.ingestEmails([emailAt('Sharma Ji Stores', 10, 20)]);
      expect(await ledger(), hasLength(1));
    });

    test('a name and a UPI id that holds it is one payment', () async {
      await engine.ingestEmails([emailAt('Ravi', 10, 0)]);
      await engine.ingest([
        smsOf(
          'Rs 499.00 paid to VPA ravi.k@okbank from A/c XX1234 successful',
          t(10, 20),
        ),
      ]);
      expect(await ledger(), hasLength(1));
    });

    test('a message with no payee still merges', () async {
      await engine.ingestEmails([emailAt('Ravi', 10, 0)]);
      await engine.ingest([
        smsOf('Rs 499.00 debited from A/c XX1234 on 08-12-26', t(10, 20)),
      ]);
      expect(await ledger(), hasLength(1));
    });

    test('a wallet name and the biller it paid are one payment', () async {
      await engine.ingest([cardAt('AMAZON PAY INDIA', 10, 0)]);
      await engine.ingestEmails([emailAt('Airtel', 10, 20)]);
      expect(await ledger(), hasLength(1));
    });

    test('the biller first, then the wallet: one payment', () async {
      await engine.ingestEmails([emailAt('Airtel', 10, 0)]);
      await engine.ingest([cardAt('AMAZON PAY INDIA', 10, 20)]);
      expect(await ledger(), hasLength(1));
    });

    test('GOOGLE PLAY and Netflix are one payment', () async {
      await engine.ingest([cardAt('GOOGLE PLAY', 10, 0)]);
      await engine.ingestEmails([emailAt('Netflix', 10, 20)]);
      expect(await ledger(), hasLength(1));
    });

    test('CRED CLUB and a card bill are one payment', () async {
      await engine.ingest([cardAt('CRED CLUB', 10, 0)]);
      await engine.ingestEmails([emailAt('HDFC Credit Card', 10, 20)]);
      expect(await ledger(), hasLength(1));
    });

    test('District and Zomato are one family', () async {
      await engine.ingest([cardAt('DISTRICT', 10, 0)]);
      await engine.ingestEmails([emailAt('Zomato', 10, 20)]);
      expect(await ledger(), hasLength(1));
    });

    test('one name in two word orders is one person', () async {
      await engine.ingestEmails([emailAt('Rahul Sharma', 10, 0)]);
      await engine.ingest([genericPaid('SHARMA RAHUL', 10, 20)]);
      expect(await ledger(), hasLength(1));
      await engine.ingestEmails([
        emailOf(
          id: 'e2',
          body:
              'Rs.499.00 is debited from your HDFC Bank Credit Card ending '
              '1234 towards Ravi Kumar on 08 Dec, 2026 at 15:30:00.',
          at: t(14, 0),
        ),
      ]);
      await engine.ingest([genericPaid('KUMAR RAVI', 14, 10)]);
      expect(await ledger(), hasLength(2));
    });

    test('a contact name in a notification never splits a payment', () async {
      await engine.ingest([genericPaid('SUNITA DEVI', 10, 0)]);
      await engine.ingestNotifications([
        notificationOf(
          title: 'Paid ₹499 to Ramesh',
          text: 'Done',
          at: t(10, 5),
        ),
      ]);
      expect(await ledger(), hasLength(1));
    });

    test(
      'a notification first, then an SMS with another name: one row',
      () async {
        await engine.ingestNotifications([
          notificationOf(
            title: 'Paid ₹499 to Ramesh',
            text: 'Done',
            at: t(10, 0),
          ),
        ]);
        await engine.ingest([genericPaid('SUNITA DEVI', 10, 5)]);
        expect(await ledger(), hasLength(1));
      },
    );
  });
}
