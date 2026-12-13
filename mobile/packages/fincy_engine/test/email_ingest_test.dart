import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  late FincyEngine engine;
  final at = DateTime.utc(2026, 12, 8, 10, 20);

  setUp(() async => engine = await openTestEngine());
  tearDown(() => engine.close());

  Future<List<LedgerEntry>> ledger() => engine.watchLedger().first;

  group('every bundled email template reads its sample', () {
    for (final f in loadEmailFixtures()) {
      test(f['name'] as String, () async {
        final expect_ = f['expect'] as Map<String, Object?>;
        final report = await engine.ingestEmails([emailFromFixture(f)]);
        expect(report.parsed, 1);
        final entry = (await ledger()).single;
        expect(entry.amount.value, expect_['amount']);
        expect(entry.direction.name, expect_['direction']);
        expect(entry.method.name, expect_['method']);
        expect(entry.bank, expect_['bank']);
        expect(entry.accountLast4, expect_['account']);
        expect(entry.counterparty, expect_['counterparty']);
        expect(entry.upiId, expect_['upi']);
        expect(entry.channels, {Channel.email});
        expect(entry.unsure, isFalse);
        expect(await storedTemplateIds(engine), [expect_['template']]);
        final ref = await engine.database
            .customSelect('SELECT reference FROM source_events')
            .getSingle();
        expect(ref.read<String?>('reference'), expect_['ref']);
      });
    }
  });

  group('slice mail never takes the wrong text as the payee', () {
    const lead =
        'Hi NAME, \u20b940 debited from your slice account xx1234 via UPI.';
    const tail =
        'Best, Team slice Digital safety tips '
        'To talk to us, drop an email to help@slice.bank.in';
    final bad = [
      'NAME',
      'pay.ee@okaxis',
      '123456789012',
      '08-Dec-26',
      'Best',
      'Team slice',
      'Digital safety tips',
      'reply',
      'report',
      'terms',
      'this email',
      'unsubscribe',
      'us at',
      'your',
      'our support',
      'help@',
    ];
    final bodies = {
      'no name at all':
          '$lead Transaction date 08-Dec-26 RRN 123456789012 $tail',
      'upi id after To': '$lead\nTo: pay.ee@okaxis\nRRN: 123456789012\n$tail',
      'date after To': '$lead\nTo 08-Dec-26\nRRN 123456789012\n$tail',
      'ref after To': '$lead\nTo: 123456789012\n$tail',
      'reply to': '$lead Please reply to this email for help. $tail',
      'reply to lines': '$lead\nPlease reply to this email for help.\n$tail',
      'call to': '$lead Call to report fraud $tail',
      'subject to': '$lead Subject to terms $tail',
      'ref past the footer':
          '$lead Call to report fraud $tail\n\nOffer ref 998877665544',
      'call to then RRN line':
          '$lead Call to report fraud\nRRN: 123456789012\n$tail',
      'subject to then Transaction line':
          '$lead Subject to terms\nTransaction ID 123456789012\n$tail',
      'reply to then UPI Ref line':
          '$lead\nreply to this email if not you\nUPI Ref 123456789012\n$tail',
      'footer line starting To':
          '$lead\nTo report fraud call us\nRRN 123456789012\n$tail',
      'footer line starting To with colon-less ref':
          '$lead\nTo unsubscribe click here\nUTR 123456789012',
      'boilerplate only': '$lead $tail',
      'write to us at': '$lead write to us at help@sliceit.com',
      'copy sent to your email':
          '$lead A copy has been sent to your email abc@gmail.com',
      'reach out to us at phone':
          '$lead Reach out to us at 080 4832 9999 or help@sliceit.com',
      'reach out to our support team':
          '$lead Reach out to our support team  now',
      'add money to your account':
          '$lead Add money to your account  today',
    };
    final credits = {
      'credit hear from us at':
          'Hi NAME, \u20b940 credited to your slice account xx1234 via UPI. '
          'Hear from us at help@sliceit.com',
      'credit reversal from your app':
          'Hi NAME, \u20b940 credited to your slice account xx1234 via UPI. '
          'Request a reversal from your app  today',
    };
    bodies.addAll(credits);
    bodies.forEach((name, body) {
      test(name, () async {
        await engine.ingestEmails([
          emailOf(from: 'noreply@slice.bank.in', body: body, at: at),
        ]);
        for (final e in await ledger()) {
          for (final b in bad) {
            expect(e.counterparty ?? '', isNot(contains(b)));
          }
          expect(e.counterparty ?? '', isNot(contains('talk')));
        }
      });
    });
  });

  test(
    'slice mail with no payee label has no payee and no footer ref',
    () async {
      const body =
          'Hi NAME, \u20b940 debited from your slice account xx1234 via UPI. '
          'Call to report fraud Best, Team slice Digital safety tips\n\n'
          'Offer ref 998877665544';
      await engine.ingestEmails([
        emailOf(from: 'noreply@slice.bank.in', body: body, at: at),
      ]);
      final entry = (await ledger()).single;
      expect(entry.counterparty, isNull);
      expect(entry.unsure, isFalse);
      expect(await storedTemplateIds(engine), ['slice_email_upi_debit']);
      final ref = await engine.database
          .customSelect('SELECT reference FROM source_events')
          .getSingle();
      expect(ref.read<String?>('reference'), isNull);
    },
  );

  test('parses HDFC UPI debit email', () async {
    final fixture = loadEmailFixtures().firstWhere(
      (f) => f['name'] == 'hdfc_email_upi_debit_old_2',
    );
    await engine.ingestEmails([emailFromFixture(fixture)]);
    final entry = (await ledger()).single;
    expect(entry.amount.value, 49900);
    expect(entry.accountLast4, '1234');
    expect(entry.upiId, 'swiggy@icici');
    expect(entry.ledgerClass, LedgerClass.spend);
    expect(entry.channels, {Channel.email});
    expect(entry.occurredAt, DateTime.utc(2026, 12, 8, 4, 30));
  });

  test('skips non-bank sender', () async {
    final report = await engine.ingestEmails([
      emailOf(
        from: 'news@shop.example',
        body: 'Rs 500.00 debited from your account XX1234',
        at: at,
      ),
      // A subdomain is not the bank's domain.
      emailOf(
        id: 'm2',
        from: 'x@evil-alerts.sbi.co.in',
        body: 'Rs 500.00 debited from your account XX1234',
        at: at,
      ),
    ]);
    expect(report.nonFinancial, 2);
    expect(report.parsed, 0);
    expect(await ledger(), isEmpty);
    expect(await storedTemplateIds(engine), isEmpty);
  });

  test('old and new bank domains are read, their promos are not', () async {
    final query = await engine.emailSenderQuery();
    for (final d in [
      '@hdfc.bank.in',
      '@sbi.bank.in',
      '@icici.bank.in',
      '@axis.bank.in',
      '@kotak.bank.in',
    ]) {
      expect(query, contains(d));
    }
    final report = await engine.ingestEmails([
      emailOf(
        id: 'pay',
        from: 'alerts@axis.bank.in',
        body: 'Rs 640.00 debited from your account XX1234 at CAFE',
        at: at,
      ),
      emailOf(
        id: 'promo',
        from: 'offers@axis.bank.in',
        subject: 'Festive offers',
        body: 'Enjoy 5% cashback up to Rs 500 on shopping. Offer ends soon.',
        at: at,
      ),
    ]);
    expect(report.parsed, 1);
    expect(report.nonFinancial, 1);
    expect((await ledger()).single.bank, 'AXIS');
  });

  test('user-added sender read by generic reader is unsure', () async {
    await engine.addEmailSender('Billing@MyBank.example');
    final report = await engine.ingestEmails([
      emailOf(
        from: 'billing@mybank.example',
        body: 'Rs 500.00 debited from your account XX4321 to CAFE ONE.',
        at: at,
      ),
    ]);
    expect(report.parsed, 1);
    final entry = (await ledger()).single;
    expect(entry.unsure, isTrue);
    expect(entry.amount.value, 50000);
    expect(entry.bank, 'Email');
    expect(entry.ledgerClass, LedgerClass.spend);
    expect(await storedTemplateIds(engine), [genericTemplateId]);
  });

  test('same messageId twice is a duplicate', () async {
    final fixture = loadEmailFixtures().first;
    final first = await engine.ingestEmails([emailFromFixture(fixture)]);
    final again = await engine.ingestEmails([emailFromFixture(fixture)]);
    expect(first.parsed, 1);
    expect(again.duplicates, 1);
    expect(again.parsed, 0);
    expect(await ledger(), hasLength(1));
  });

  group('mail that is not a payment creates no row', () {
    for (final f in loadEmailRejects()) {
      test(f['name'] as String, () async {
        final report = await engine.ingestEmails([emailFromFixture(f)]);
        expect(report.parsed, 0);
        expect(await ledger(), isEmpty);
      });
    }
  });

  test('email templates do not read SMS', () async {
    final cases = {
      'hdfc_email_cc_purchase': 'AD-HDFCBK',
      'axis_email_upi_debit': 'AD-AXISBK',
      'icici_email_cc_purchase': 'AD-ICICIT',
    };
    for (final f in loadEmailFixtures()) {
      final sender = cases[f['name']];
      if (sender == null) continue;
      final id = f['name'] as String;
      await engine.ingest([
        smsFromFixture({
          ...f,
          'sender': sender,
        }, body: '${f['subject']}\n${f['body']}'),
      ]);
      expect(await storedTemplateIds(engine), isNot(contains(id)));
    }
  });

  test('OTP, promo and wordless bank emails are not payments', () async {
    final report = await engine.ingestEmails([
      emailOf(
        id: 'a',
        body: '482913 is your OTP for a payment of Rs 500.00',
        at: at,
      ),
      emailOf(id: 'b', body: 'Your statement is ready to view', at: at),
      emailOf(
        id: 'c',
        body: 'Payment of Rs 500.00 could not be debited. It failed.',
        at: at,
      ),
    ]);
    expect(report.nonFinancial, 3);
    expect(await ledger(), isEmpty);
  });

  test(
    'bank email no template reads falls back to the generic reader',
    () async {
      await engine.ingestEmails([
        emailOf(
          body: 'Rs 640.00 debited from your account XX1234 at CAFE',
          at: at,
        ),
      ]);
      final entry = (await ledger()).single;
      expect(entry.bank, 'HDFC');
      expect(entry.unsure, isTrue);
    },
  );

  test(
    'email sender list: bundled and user addresses, lower-case, once',
    () async {
      final bundled = await engine.emailSenderQuery();
      expect(bundled, contains('@hdfcbank.net'));
      expect(bundled, contains('@alerts.sbi.co.in'));
      await engine.addEmailSender(' Alerts@HDFCBank.net ');
      await engine.addEmailSender('me@mybank.example');
      await engine.addEmailSender('ME@mybank.example');
      final all = await engine.emailSenderQuery();
      expect(all.where((a) => a == 'alerts@hdfcbank.net'), hasLength(1));
      expect(all.where((a) => a == 'me@mybank.example'), hasLength(1));
      expect(all.every((a) => a == a.toLowerCase()), isTrue);
      expect(await engine.watchUserEmailSenders().first, [
        'alerts@hdfcbank.net',
        'me@mybank.example',
      ]);
      await engine.removeEmailSender('ME@mybank.example');
      expect(await engine.watchUserEmailSenders().first, [
        'alerts@hdfcbank.net',
      ]);
    },
  );

  test('addEmailSender rejects what is not an address', () async {
    for (final bad in ['', 'nobody', 'a@b', 'a b@c.d', '@c.d', 'a@@c.d']) {
      expect(
        () => engine.addEmailSender(bad),
        throwsArgumentError,
        reason: bad,
      );
    }
    expect(await engine.watchUserEmailSenders().first, isEmpty);
  });

  test(
    'deleteEmailOnlyTransactions removes email rows, keeps merged ones',
    () async {
      final fixtures = loadEmailFixtures();
      final emailOnly = fixtures.firstWhere(
        (f) => f['name'] == 'hdfc_email_upi_debit_old_2',
      );
      final cardEmail = emailOf(
        id: 'card',
        body:
            'Rs.1299.00 is debited from your HDFC Bank Credit Card ending 4321 '
            'towards AMAZON PAY on 08 Dec, 2026 at 10:15:00.',
        at: DateTime.utc(2026, 12, 8, 4, 30),
      );
      await engine.ingestEmails([emailFromFixture(emailOnly)]);
      // An SMS and the email for the same card payment: one row, two channels.
      await engine.ingest([
        smsOf(
          'Rs.1299 spent on HDFC Bank Card x4321 at AMAZON PAY on 2026-12-08:09:50:00.',
          DateTime.utc(2026, 12, 8, 4, 20),
        ),
      ]);
      await engine.ingestEmails([cardEmail]);
      expect(await ledger(), hasLength(2));

      expect(await engine.deleteEmailOnlyTransactions(), 1);

      final left = await ledger();
      expect(left.single.channels, {Channel.sms, Channel.email});
      expect(await engine.deleteEmailOnlyTransactions(), 0);
      // The deleted email can be read again after a relink.
      final again = await engine.ingestEmails([emailFromFixture(emailOnly)]);
      expect(again.parsed, 1);
    },
  );

  Future<int> emailEventCount() async =>
      (await engine.database
              .customSelect(
                "SELECT COUNT(*) AS n FROM source_events WHERE channel = 'email'",
              )
              .getSingle())
          .read<int>('n');

  test('unlinking forgets email events that no transaction uses', () async {
    final fixtures = loadEmailFixtures();
    final emailOnly = fixtures.firstWhere(
      (f) => f['name'] == 'hdfc_email_upi_debit_old_2',
    );
    await engine.ingestEmails([
      emailFromFixture(emailOnly),
      // A bank sender, a payment word, nothing a template reads: unknown.
      emailOf(
        id: 'odd',
        body:
            'UPI Payment of Rs. 105 to ACME has failed. Any debited amount has been refunded to A/c XX4321.',
        at: at,
      ),
    ]);
    await engine.ingest([
      smsOf(
        'Rs.77 spent on HDFC Bank Card x4321 at CAFE on 2026-12-08:09:50:00.',
        DateTime.utc(2026, 12, 8, 4, 20),
      ),
    ]);
    expect(await emailEventCount(), greaterThan(1));

    await engine.deleteEmailOnlyTransactions();

    expect(await emailEventCount(), 0);
    expect(await ledger(), hasLength(1));
    final again = await engine.ingestEmails([emailFromFixture(emailOnly)]);
    expect(again.parsed, 1);
  });

  test(
    'unlinking but keeping the rows forgets only unused email events',
    () async {
      final emailOnly = loadEmailFixtures().firstWhere(
        (f) => f['name'] == 'hdfc_email_upi_debit_old_2',
      );
      await engine.ingestEmails([
        emailFromFixture(emailOnly, id: 'kept'),
        emailOf(
          id: 'odd',
          body:
              'UPI Payment of Rs. 105 to ACME has failed. Any debited amount has been refunded to A/c XX4321.',
          at: at,
        ),
      ]);
      expect(await engine.knownEmailIds(['kept', 'odd']), {'kept', 'odd'});

      await engine.deleteUnusedEmailEvents();

      expect(await engine.knownEmailIds(['kept', 'odd']), {'kept'});
      expect(await ledger(), hasLength(1));
    },
  );

  test('knownEmailIds lists the ids already read, only email ones', () async {
    final fixtures = loadEmailFixtures();
    await engine.ingestEmails([
      emailFromFixture(fixtures[0], id: 'a'),
      emailFromFixture(fixtures[1], id: 'b'),
    ]);
    await engine.ingest([
      smsOf(
        'Rs.77 spent on HDFC Bank Card x4321 at CAFE on 2026-12-08:09:50:00.',
        DateTime.utc(2026, 12, 8, 4, 20),
      ),
    ]);
    expect(await engine.knownEmailIds(['a', 'b', 'c']), {'a', 'b'});
    expect(await engine.knownEmailIds(const []), isEmpty);
  });

  group('a backfill the app drives', () {
    Future<int> unclassified() async =>
        (await engine.database
                .customSelect(
                  'SELECT COUNT(*) AS n FROM transactions t '
                  'LEFT JOIN txn_classification c ON c.txn_id = t.id '
                  'WHERE c.txn_id IS NULL',
                )
                .getSingle())
            .read<int>('n');

    test('is unsettled from its first written row to its end, and classifies '
        'once at the end', () async {
      final seen = <bool>[];
      final sub = engine.watchSettled().listen(seen.add);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      engine.beginExternalRun();
      // Nothing written yet: the totals on screen are still the real ones.
      expect(await engine.isSettled(), isTrue);
      await engine.ingestEmails([
        emailFromFixture(loadEmailFixtures().first),
      ], classify: false);
      expect(await unclassified(), 1);
      expect(await engine.isSettled(), isFalse);
      expect((await engine.monthSummary(2026, 12)).settled, isFalse);
      await engine.endExternalRun();
      expect(await unclassified(), 0);
      expect(await engine.isSettled(), isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await sub.cancel();
      expect(seen.first, isTrue);
      expect(seen, contains(false));
      expect(seen.last, isTrue);
    });

    test('a run that writes nothing new never unsettles the ledger', () async {
      final mail = emailFromFixture(loadEmailFixtures().first, id: 'm1');
      await engine.ingestEmails([mail]);
      final seen = <bool>[];
      final sub = engine.watchSettled().listen(seen.add);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      engine.beginExternalRun();
      // The same mail again (an earlier run read it) and a non-bank one.
      await engine.ingestEmails([
        mail,
        IncomingEmail(
          messageId: 'm2',
          from: 'news@example.com',
          subject: RawText('Weekly digest'),
          body: RawText('Nothing about money here.'),
          receivedAt: DateTime.utc(2026, 12, 8, 4),
        ),
      ], classify: false);
      expect(await engine.isSettled(), isTrue);
      await engine.endExternalRun();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await sub.cancel();
      expect(seen, isNot(contains(false)));
    });

    test('stays unsettled while any run is going', () async {
      engine.beginExternalRun();
      engine.beginExternalRun();
      await engine.ingestEmails([
        emailFromFixture(loadEmailFixtures().first),
      ], classify: false);
      await engine.endExternalRun();
      expect(await engine.isSettled(), isFalse);
      await engine.endExternalRun();
      expect(await engine.isSettled(), isTrue);
    });

    test('a classify that fails at the end still ends the run', () async {
      engine.beginExternalRun();
      await engine.ingestEmails([
        emailFromFixture(loadEmailFixtures().first),
      ], classify: false);
      await engine.database.customStatement(
        'CREATE TRIGGER no_class BEFORE INSERT ON txn_classification '
        "BEGIN SELECT RAISE(ABORT, 'classify broke'); END",
      );
      await expectLater(engine.endExternalRun(), throwsA(anything));
      await engine.database.customStatement('DROP TRIGGER no_class');
      // The next read classifies what the run left.
      await engine.monthSummary(2026, 12);
      expect(await unclassified(), 0);
      expect(await engine.isSettled(), isTrue);
    });
  });

  group('mail read as not a payment is remembered by id only', () {
    Future<void> readPromo() => engine.ingestEmails([
      emailOf(
        id: 'promo',
        from: 'news@example.com',
        subject: 'Big sale',
        body: 'Everything is half price this week',
        at: at,
      ),
    ]);

    test('a non-bank email id is known after ingest', () async {
      await readPromo();
      expect(await engine.knownEmailIds(['promo', 'other']), {'promo'});
      expect(await ledger(), isEmpty);
    });

    test('reading it twice keeps one row and stores only the id', () async {
      await readPromo();
      await readPromo();
      final rows = await engine.database
          .customSelect('SELECT * FROM seen_emails')
          .get();
      expect(rows, hasLength(1));
      expect(rows.single.data['message_id'], 'promo');
      expect(rows.single.data.keys, {'message_id', 'bundle_version'});
    });

    test('a non-financial mail from a bank sender is remembered', () async {
      await engine.ingestEmails([
        emailOf(id: 'otp', body: 'Your OTP is 123456, do not share it', at: at),
      ]);
      expect(await engine.knownEmailIds(['otp']), {'otp'});
    });

    test('an SMS or notification leaves it alone', () async {
      await engine.ingest([smsOf('Hello from a friend', at)]);
      await engine.ingestNotifications([
        notificationOf(
          package: 'com.example.unknown',
          text: 'Rs 5 spent',
          at: at,
        ),
      ]);
      final rows = await engine.database
          .customSelect('SELECT * FROM seen_emails')
          .get();
      expect(rows, isEmpty);
    });

    test('a newer bundle version does not trust the seen id', () async {
      final dir = Directory.systemTemp.createTempSync('seen');
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File('${dir.path}/db.sqlite');
      Future<FincyEngine> openAt(int delta) {
        final bundle = jsonDecode(bundleJson()) as Map<String, Object?>;
        bundle['version'] = (bundle['version']! as int) + delta;
        return FincyEngine.open(
          executor: NativeDatabase(file),
          parserBundleJson: jsonEncode(bundle),
          merchantsJson: merchantsJson(),
          shopWordsJson: shopWordsJson(),
          fingerprintKey: List<int>.generate(32, (i) => i),
        );
      }

      final older = await openAt(0);
      await older.ingestEmails([
        emailOf(id: 'promo', from: 'news@example.com', body: 'Sale', at: at),
      ]);
      expect(await older.knownEmailIds(['promo']), {'promo'});
      await older.close();
      final newer = await openAt(1);
      addTearDown(newer.close);
      expect(await newer.knownEmailIds(['promo']), isEmpty);
      await newer.ingestEmails([
        emailOf(id: 'promo', from: 'news@example.com', body: 'Sale', at: at),
      ]);
      expect(await newer.knownEmailIds(['promo']), {'promo'});
    });

    test(
      'a mail no template reads is known until the bundle changes',
      () async {
        await engine.ingestEmails([
          emailOf(
            id: 'odd',
            body: 'Rs 99 moved somehow from your a/c xx1234 today',
            at: at,
          ),
        ]);
        expect(await engine.knownEmailIds(['odd']), {'odd'});
      },
    );

    test('a newer bundle reads a mail the older one could not', () async {
      final dir = Directory.systemTemp.createTempSync('unknown');
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File('${dir.path}/db.sqlite');
      final card = loadEmailFixtures().firstWhere(
        (f) => f['name'] == 'slice_email_card_upi_spent',
      );
      // The generic reader refuses "upcoming"; a template does not, so only
      // the bundle with the template reads this mail.
      final mail = emailOf(
        id: 'c',
        from: card['from'] as String,
        subject: card['subject'] as String,
        body: '${card['body']}\nUpcoming offers on UPI',
        at: DateTime.parse(card['receivedAt'] as String),
      );
      Future<FincyEngine> openAt(int delta, {bool withTemplate = true}) {
        final bundle = jsonDecode(bundleJson()) as Map<String, Object?>;
        bundle['version'] = (bundle['version']! as int) + delta;
        if (!withTemplate) {
          (bundle['templates']! as List<Object?>).removeWhere(
            (t) => (t! as Map<String, Object?>)['id'] == card['name'],
          );
        }
        return FincyEngine.open(
          executor: NativeDatabase(file),
          parserBundleJson: jsonEncode(bundle),
          merchantsJson: merchantsJson(),
          shopWordsJson: shopWordsJson(),
          fingerprintKey: List<int>.generate(32, (i) => i),
        );
      }

      final older = await openAt(0, withTemplate: false);
      final first = await older.ingestEmails([mail]);
      expect(first.unknown, 1);
      expect(await older.knownEmailIds(['c']), {'c'});
      await older.close();

      final newer = await openAt(1);
      addTearDown(newer.close);
      expect(await newer.knownEmailIds(['c']), isEmpty);
      final again = await newer.ingestEmails([mail]);
      expect(again.parsed, 1);
      final entry = (await newer.watchLedger().first).single;
      expect(entry.amount.value, 14600);
      expect(await newer.knownEmailIds(['c']), {'c'});
      final events = await newer.database
          .customSelect('SELECT outcome FROM source_events')
          .get();
      expect([for (final e in events) e.read<String>('outcome')], ['parsed']);
    });

    test(
      'the mailbox needs a full read until this bundle has read it',
      () async {
        expect(await engine.emailNeedsRescan(), isTrue);
        await engine.markEmailRescanned();
        expect(await engine.emailNeedsRescan(), isFalse);
      },
    );

    test('addEmailSender clears them', () async {
      await readPromo();
      await engine.addEmailSender('news@example.com');
      expect(await engine.knownEmailIds(['promo']), isEmpty);
    });

    test('deleteUnusedEmailEvents clears them', () async {
      await readPromo();
      await engine.deleteUnusedEmailEvents();
      expect(await engine.knownEmailIds(['promo']), isEmpty);
    });

    test('deleteEmailOnlyTransactions clears them', () async {
      await readPromo();
      await engine.deleteEmailOnlyTransactions();
      expect(await engine.knownEmailIds(['promo']), isEmpty);
    });

    test('wipe clears them', () async {
      await readPromo();
      await engine.wipe();
      expect(await engine.knownEmailIds(['promo']), isEmpty);
    });
  });
}
