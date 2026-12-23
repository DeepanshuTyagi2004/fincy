import 'package:drift/native.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/domain/counterparty.dart';
import 'package:test/test.dart';

import 'history_archive.dart';
import 'support.dart';

/// One withdrawal told by a message naming the debit card and by another
/// naming the account is one payment in the totals.
void main() {
  Future<FincyEngine> open() async {
    final engine = await FincyEngine.open(
      executor: NativeDatabase.memory(),
      parserBundleJson: bundleJson(),
      merchantsJson: merchantsJson(),
      shopWordsJson: shopWordsJson(),
      fingerprintKey: List<int>.generate(32, (i) => i),
    );
    addTearDown(engine.close);
    return engine;
  }

  final at = DateTime.utc(2026, 12, 3, 13);

  IncomingSms sms(String sender, String body, {int minute = 0}) => IncomingSms(
    sender: sender,
    body: RawText(body),
    receivedAt: at.add(Duration(minutes: minute)),
    inboxId: minute + 1,
  );

  IncomingEmail email(String from, String body) => IncomingEmail(
    messageId: 'm1',
    from: from,
    subject: RawText('Alert'),
    body: RawText(body),
    receivedAt: at.add(const Duration(minutes: 1)),
  );

  Future<Paise> spend(FincyEngine engine) async =>
      (await engine.monthSummary(2026, 12)).spend;

  const cardSms =
      'Cash taken: Rs.3000 withdrawn from HDFC Bank Card x1190 at an ATM in '
      'PUNE, 03-12-26';
  const accountSms =
      'Rs.3000 withdrawn from A/c XX7781 at HDFC ATM on 03-12-26. '
      'Avl Bal Rs.8200';
  const cardMail =
      'Thank you for using your HDFC Bank Debit Card ending 1190 for ATM '
      'withdrawal for Rs 3000.00 in PUNE at MAIN ROAD on 03-12-2026 '
      '18:31:35.';
  const accountMail =
      'Rs 3,000.00 withdrawn from your HDFC Bank A/c XX7781 at ATM on '
      '03-12-26.';

  for (final (name, first, mail) in [
    ('card SMS, account email', cardSms, accountMail),
    ('account SMS, card email', accountSms, cardMail),
    ('card SMS, card email of another ending', cardSms, accountMail),
  ]) {
    test('$name counts once', () async {
      final engine = await open();
      await engine.ingest([sms('VM-HDFCBK', first)]);
      await engine.ingestEmails([email('alerts@hdfcbank.net', mail)]);
      expect(await spend(engine), const Paise(300000));
    });

    test('$name, the email first, counts once', () async {
      final engine = await open();
      await engine.ingestEmails([email('alerts@hdfcbank.net', mail)]);
      await engine.ingest([sms('VM-HDFCBK', first)]);
      expect(await spend(engine), const Paise(300000));
    });
  }

  test('two withdrawals with two references both count', () async {
    final engine = await open();
    await engine.ingest([sms('VM-HDFCBK', '$cardSms Ref 700000000501')]);
    await engine.ingestEmails([
      email('alerts@hdfcbank.net', '$accountMail UPI Ref 700000000502'),
    ]);
    expect(await spend(engine), const Paise(600000));
  });

  test('two purchases under two accounts, no card, both count', () async {
    final engine = await open();
    await engine.ingest([
      sms(
        'VM-HDFCBK',
        'Rs 310 debited from A/c XX1111 to SAMPLE STORE via UPI.',
      ),
    ]);
    await engine.ingestEmails([
      email(
        'alerts@hdfcbank.net',
        'Rs 310.00 debited from A/c XX2222 to OTHER MART via UPI.',
      ),
    ]);
    expect(await spend(engine), const Paise(62000));
  });

  test('a held card withdrawal does not count beside its email after a '
      'rescan', () async {
    final archive = FakeArchive([(id: 1, sms: sms('VM-HDFCBK', cardSms))]);
    final engine = await open();
    await engine.ingestEmails([email('alerts@hdfcbank.net', accountMail)]);
    await engine.backfill(archive).drain<void>();
    // As the version before stored it: no cash stamp, held for review.
    await engine.database.customStatement(
      "UPDATE source_events SET template_id = 'generic' WHERE channel = 'sms'",
    );
    expect(await spend(engine), const Paise(300000));
    await engine.rescan(archive).drain<void>();
    expect(await spend(engine), const Paise(300000));
  });

  test('cash by a bank card joins the statement of its account', () async {
    final engine = await open();
    await engine.ingest([sms('VM-HDFCBK', cardSms)]);
    final day = DateTime.utc(2026, 12, 3);
    await engine.importStatement(
      StatementReading(
        bankId: 'hdfc',
        accountLast4: '7781',
        from: day,
        to: day,
        unreadable: 0,
        rows: [
          StatementRow(
            day: day,
            amount: const Paise(300000),
            direction: Direction.debit,
            balance: const Paise(820000),
            payee: null,
            reference: null,
            positionInDay: 0,
          ),
        ],
      ),
      bank: 'HDFC Bank',
      accountLast4: '7781',
    );
    expect(await spend(engine), const Paise(300000));
  });

  Future<void> importRow(
    FincyEngine engine, {
    required String account,
    String bankId = 'hdfc',
    String bank = 'HDFC Bank',
    String? payee,
    String? reference,
  }) {
    final day = DateTime.utc(2026, 12, 3);
    return engine.importStatement(
      StatementReading(
        bankId: bankId,
        accountLast4: account,
        from: day,
        to: day,
        unreadable: 0,
        rows: [
          StatementRow(
            day: day,
            amount: const Paise(300000),
            direction: Direction.debit,
            balance: const Paise(820000),
            payee: payee == null ? null : CounterpartyName.tryFrom(payee),
            reference: reference,
            positionInDay: 0,
          ),
        ],
      ),
      bank: bank,
      accountLast4: account,
    );
  }

  const iciciCardSms =
      'INR 3,000.00 withdrawn at ICICI Bank ATM by Debit Card XX1190 on '
      '03-Dec-26.';
  const pnbAccountSms =
      'A/c XX0012 debited Rs.3000.00 on 03-12-26 thru ATM. Bal Rs.5100.00 CR';
  const pnbCardToo =
      'A/c XX0012 debited Rs.3000.00 on 03-12-26 thru card XX9239 at PNB ATM. '
      'Bal Rs.5100.00 CR';
  for (final statementFirst in [false, true]) {
    for (final (name, sender, body, bankId, bank, account, payee, ref, total)
        in [
          (
            'a card shop', 'VM-HDFCBK', cardSms, 'hdfc', 'HDFC Bank', '2210', //
            'SWIGGY', null, 600000,
          ),
          (
            'a UPI shop', 'VM-HDFCBK', cardSms, 'hdfc', 'HDFC Bank', '7781', //
            'KIRANA STORE', null, 600000,
          ),
          (
            'a UPI reference', 'VM-HDFCBK', cardSms, 'hdfc', 'HDFC Bank', //
            '7781', null, '700000000611', 600000,
          ),
          (
            'a card shop, ICICI', 'VM-ICICIT', iciciCardSms, 'icici', //
            'ICICI Bank', '2210', 'SWIGGY', null, 600000,
          ),
          (
            "another account's bill", 'VM-PNBSMS', pnbAccountSms, 'pnb', //
            'Punjab National Bank', '7777', 'LIC', null, 600000,
          ),
          (
            "another account's cash", 'VM-PNBSMS', pnbCardToo, 'pnb', //
            'Punjab National Bank', '7777', null, null, 600000,
          ),
          (
            'its own row, named as cash', 'VM-HDFCBK', cardSms, 'hdfc', //
            'HDFC Bank', '7781', 'ATM WDL PUNE', null, 300000,
          ),
          (
            'its own row, named as cash with a reference', 'VM-HDFCBK', //
            cardSms, 'hdfc', 'HDFC Bank', '7781', 'ATM WDL PUNE', //
            '700000000612', 300000,
          ),
          (
            'a shop with cash in its name', 'VM-HDFCBK', cardSms, 'hdfc', //
            'HDFC Bank', '7781', 'CASH AND CARRY', '700000000613', 600000,
          ),
          (
            'a UPI payment naming an ATM', 'VM-HDFCBK', cardSms, 'hdfc', //
            'HDFC Bank', '7781', 'UPI-ATM REPAIRS', '700000000614', 600000,
          ),
          (
            'its own row, no name', 'VM-ICICIT', iciciCardSms, 'icici', //
            'ICICI Bank', '7781', null, null, 300000,
          ),
          (
            "its own account's row", 'VM-PNBSMS', pnbCardToo, 'pnb', //
            'Punjab National Bank', '0012', null, null, 300000,
          ),
        ]) {
      test('cash and a statement with $name, statement first: '
          '$statementFirst', () async {
        final engine = await open();
        Future<void> statement() => importRow(
          engine,
          account: account,
          bankId: bankId,
          bank: bank,
          payee: payee,
          reference: ref,
        );
        if (statementFirst) await statement();
        await engine.ingest([sms(sender, body)]);
        if (!statementFirst) await statement();
        expect(await spend(engine), Paise(total));
      });
    }
  }

  for (final (name, first, mail) in [
    (
      'a UPI payment from the account',
      cardSms,
      'Rs.3000.00 is debited from your HDFC Bank A/c XX7781 to VPA '
          'blinkit@ybl on 03-12-26. UPI Ref 700000000601',
    ),
    (
      'a UPI payment from the same account',
      accountSms,
      'Rs.3000.00 is debited from your HDFC Bank A/c XX7781 to VPA '
          'blinkit@ybl on 03-12-26. UPI Ref 700000000602',
    ),
    (
      'a credit card spend',
      cardSms,
      'Rs.3000.00 spent on your HDFC Bank Credit Card XX2210 at SWIGGY on '
          '03-12-26.',
    ),
    (
      "another account's cash",
      accountSms,
      'Rs 3,000.00 withdrawn from your HDFC Bank A/c XX5555 at ATM on '
          '03-12-26.',
    ),
    (
      'a UPI payment beside a debit card purchase',
      'Rs.3000 spent on HDFC Bank Debit Card XX1190 at DMART on 03-12-26.',
      'Rs.3000.00 is debited from your HDFC Bank A/c XX7781 by UPI on '
          '03-12-26. UPI Ref 700000000603',
    ),
  ]) {
    for (final mailFirst in [false, true]) {
      test('$name is another payment, email first: $mailFirst', () async {
        final engine = await open();
        Future<void> read() async => engine.ingest([sms('VM-HDFCBK', first)]);
        if (!mailFirst) await read();
        await engine.ingestEmails([email('alerts@hdfcbank.net', mail)]);
        if (mailFirst) await read();
        expect(await spend(engine), const Paise(600000));
      });
    }
  }

  test('two held withdrawals of one amount count after a rescan, as in a '
      'fresh import', () async {
    final archive = FakeArchive([
      (id: 1, sms: sms('VM-HDFCBK', accountSms)),
      (
        id: 3,
        sms: sms(
          'VM-HDFCBK',
          accountSms.replaceFirst('8200', '5200'),
          minute: 2,
        ),
      ),
    ]);
    final engine = await open();
    await engine.backfill(archive).drain<void>();
    expect(await spend(engine), const Paise(600000));
    // As an older version stored them: no cash stamp, held for review.
    await engine.database.customStatement(
      "UPDATE source_events SET template_id = 'generic'",
    );
    await engine.database.customStatement(
      "UPDATE transactions SET ledger_class = 'needsReview'",
    );
    await engine.rescan(archive).drain<void>();
    expect(await spend(engine), const Paise(600000));
  });

  test("a held guess beside the bank's own alert stays held after a "
      'rescan', () async {
    final archive = FakeArchive([
      (
        id: 1,
        sms: sms(
          'VM-HDFCBK',
          'Sent Rs.3000.00\nFrom HDFC Bank A/C *7781\nTo SAMPLE STORE\n'
              'On 03/12/26\nRef 700000000605\nNot You?\nCall 18002586161',
        ),
      ),
      (
        id: 5,
        sms: sms(
          'VM-HDFCBK',
          'Rs 3000 debited from A/c XX7781 to OTHER MART on 03-12-26.',
          minute: 4,
        ),
      ),
    ]);
    final engine = await open();
    await engine.backfill(archive).drain<void>();
    expect(await spend(engine), const Paise(300000));
    // The older version read another payee, so the rescan refreshes it.
    await engine.database.customStatement(
      "UPDATE source_events SET counterparty = 'X' WHERE template_id = "
      "'generic'",
    );
    await engine.rescan(archive).drain<void>();
    expect(await spend(engine), const Paise(300000));
    expect((await engine.monthSummary(2026, 12)).needsReview, 1);
  });

  test("a held debit of another person stays held after two rescans", () async {
    final archive = FakeArchive([
      (
        id: 1,
        sms: sms(
          'VM-HDFCBK',
          'Rs 900 debited from MOHAN S a/c XX8890 and credited to a/c XX7781 '
              'on 03-12-26 Ref 700000000604',
        ),
      ),
    ]);
    final engine = await open();
    await engine.backfill(archive).drain<void>();
    for (var i = 0; i < 2; i++) {
      await engine.rescan(archive).drain<void>();
      expect(await spend(engine), const Paise(0));
      expect((await engine.monthSummary(2026, 12)).needsReview, 1);
    }
  });

  for (final statementFirst in [false, true]) {
    test('an EMI for a loan account joins the statement of the paying one, '
        'statement first: $statementFirst', () async {
      final engine = await open();
      final day = DateTime.utc(2026, 12, 3);
      Future<void> statement() => engine.importStatement(
        StatementReading(
          bankId: 'hdfc',
          accountLast4: '1234',
          from: day,
          to: day,
          unreadable: 0,
          rows: [
            StatementRow(
              day: day,
              amount: const Paise(500000),
              direction: Direction.debit,
              balance: const Paise(820000),
              payee: null,
              reference: null,
              positionInDay: 0,
            ),
          ],
        ),
        bank: 'HDFC Bank',
        accountLast4: '1234',
      );
      if (statementFirst) await statement();
      await engine.ingest([
        sms(
          'VM-HDFCBK',
          'EMI for Loan a/c 401012345678 of Rs 5,000.00 has been debited from '
              'your A/c XX1234 on 03-12-26. Ref 633812996035',
        ),
      ]);
      if (!statementFirst) await statement();
      expect(await spend(engine), const Paise(500000));
    });
  }

  test('50 KB of one word is read in a moment', () async {
    final engine = await open();
    final watch = Stopwatch()..start();
    for (final word in ['withdrawn ', 'a/c XX12 ', 'your account ']) {
      await engine.ingest([
        sms(
          'VM-HDFCBK',
          'Rs 5 debited from A/c XX1234 and credited to a/c XX77 '
              '${word * (50000 ~/ word.length)}',
        ),
      ]);
    }
    expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
  });
}
