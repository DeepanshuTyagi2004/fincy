import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/domain/counterparty.dart';
import 'package:fincy_engine/src/parse/parser.dart';
import 'package:fincy_engine/src/domain/transaction.dart';
import 'package:fincy_engine/src/parse/strict.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  late FincyEngine engine;
  final at = DateTime.utc(2026, 12, 23, 10);

  setUp(() async => engine = await openTestEngine());
  tearDown(() => engine.close());

  Future<List<LedgerEntry>> ledger() => engine.watchLedger().first;

  final bundle = loadBundle();
  final parser = Parser(bundle);
  final bankIds = {for (final b in bundle.banks) b.id};
  final bankNames = {
    for (final b in bundle.banks) b.name.toLowerCase(),
    for (final b in bundle.banks) parser.rowNameOf(b).toLowerCase(),
  };

  test('an app names a listed bank, or no bank and no bank\'s name', () {
    // An app with no bank merges with any bank, so its name must never be the
    // name a real bank's rows carry.
    for (final a in bundle.notificationApps) {
      if (a.bank == null) {
        expect(bankNames, isNot(contains(a.name.toLowerCase())));
      } else {
        expect(bankIds, contains(a.bank), reason: a.package);
      }
    }
  });

  test('a small credit is read from every listed app', () async {
    for (final (i, a) in bundle.notificationApps.indexed) {
      final report = await engine.ingestNotifications([
        notificationOf(
          key: a.package,
          package: a.package,
          title: 'Money received',
          text: '₹${20 + i} credited to your account from Asha Rao',
          at: at.add(Duration(hours: i)),
        ),
      ]);
      expect(report.parsed, 1, reason: a.package);
    }
    final rows = await ledger();
    expect(rows, hasLength(bundle.notificationApps.length));
    expect(rows.map((e) => e.direction), everyElement(Direction.credit));
    expect(
      rows.where((e) => e.ledgerClass == LedgerClass.needsReview),
      isEmpty,
    );
  });

  for (final (package, sender, body) in [
    (
      'com.Version1',
      'AD-PNBSMS',
      'A/c XX1234 debited for Rs 45.00 thru UPI to Asha Rao. PNB',
    ),
    (
      'com.naviapp',
      'AD-HDFCBK',
      'Rs 45.00 debited from a/c XX1234 to Asha Rao. HDFC Bank',
    ),
  ]) {
    test('$package and the bank SMS are one payment', () async {
      await engine.ingestNotifications([
        notificationOf(
          package: package,
          text: '₹45.00 debited from your account, paid to Asha Rao',
          at: at,
        ),
      ]);
      await engine.ingest([
        smsOf(body, at.add(const Duration(minutes: 1)), sender: sender),
      ]);
      expect(await ledger(), hasLength(1));
    });
  }

  group('an ad or a reminder is never a counted payment', () {
    for (final (package, title, text) in [
      (
        'com.naviapp',
        'Cash loan',
        'Get ₹5,00,000 credited to your bank account in minutes. Apply now',
      ),
      (
        'com.naviapp',
        'EMI due',
        'Your EMI of ₹2,340 will be debited on 5 Jan. Keep your account funded',
      ),
      (
        'com.mobikwik_new',
        'Pre-approved!',
        'Loan of ₹50,000 can be credited to your account today. Check eligibility',
      ),
      (
        'money.jupiter',
        'Rewards',
        'You earned ₹10 cashback. Pay your friends to earn more',
      ),
      (
        'com.freecharge.android',
        'Recharge due',
        'Your ₹299 pack expires tomorrow. Recharge now',
      ),
      (
        'com.freecharge.android',
        'Bill generated',
        'Your Airtel bill of ₹799 is due on 28 Dec',
      ),
      (
        'com.ge.capital.konysbiapp',
        'Statement ready',
        'Total due ₹12,450. Minimum due ₹620. Pay by 5 Jan',
      ),
      (
        'com.creditcard.onecard',
        'Limit increased',
        'Your credit limit is now ₹2,00,000',
      ),
      (
        'com.hdfcbank.android.now',
        'FD offer',
        'Open an FD with ₹5,000 and earn 7.4% interest credited every quarter',
      ),
      (
        'money.super.payments',
        'Payment request',
        'Asha Rao requested ₹200 from you',
      ),
    ]) {
      test('$package: $title', () async {
        await engine.ingestNotifications([
          notificationOf(package: package, title: title, text: text, at: at),
        ]);
        expect(
          (await ledger()).where(
            (e) => e.ledgerClass != LedgerClass.needsReview,
          ),
          isEmpty,
        );
      });
    }
  });

  const gpay = 'com.google.android.apps.nbu.paisa.user';
  const pnbOne = 'com.Version1';
  const bobWorld = 'com.bankofbaroda.bobworlddmb';
  const jkApp = 'com.lcode.jkbmpay';
  const paid = 'You paid ₹45.00 to Asha Rao';
  const bankDebit = '₹45.00 debited from A/c XX1234 to Asha Rao via UPI';

  Future<void> notify(
    String package,
    String text, {
    int seconds = 0,
    String key = '',
    String title = '',
  }) => engine.ingestNotifications([
    notificationOf(
      key: '$package$seconds$key',
      package: package,
      title: title,
      text: text,
      at: at.add(Duration(seconds: seconds)),
    ),
  ]);

  Future<void> bankSms(String body, {int seconds = 60, String? sender}) =>
      engine.ingest([
        smsOf(
          body,
          at.add(Duration(seconds: seconds)),
          sender: sender ?? 'AD-HDFCBK',
        ),
      ]);

  Future<List<LedgerEntry>> counted() async => [
    for (final e in await ledger())
      if (e.ledgerClass != LedgerClass.needsReview) e,
  ];

  Future<void> expectOneCounted([String? bank]) async {
    final rows = await ledger();
    expect(rows, hasLength(1));
    expect(await counted(), hasLength(1));
    if (bank != null) expect(rows.single.bank, bank);
  }

  group('two apps telling of one payment make one row', () {
    for (final (name, first, one, second, two, sender) in [
      ('a UPI app then the bank app', gpay, paid, pnbOne, bankDebit, 'PNBSMS'),
      ('the bank app then a UPI app', pnbOne, bankDebit, gpay, paid, 'PNBSMS'),
      ('two apps that name no bank', 'com.naviapp', paid, gpay, paid, 'HDFCBK'),
      (
        'PayZapp then the HDFC app',
        'com.hdfcbank.payzapp',
        paid,
        'com.hdfcbank.android.now',
        bankDebit,
        'HDFCBK',
      ),
      (
        'the HDFC app then PayZapp',
        'com.hdfcbank.android.now',
        bankDebit,
        'com.hdfcbank.payzapp',
        paid,
        'HDFCBK',
      ),
      (
        'two apps and money received',
        gpay,
        'You received ₹45.00 from Asha Rao',
        pnbOne,
        '₹45.00 credited to your account from Asha Rao',
        'PNBSMS',
      ),
    ]) {
      test('$name, then the bank SMS', () async {
        await notify(first, one);
        await notify(second, two, seconds: 20);
        await expectOneCounted();
        final credit = one.contains('received');
        await bankSms(
          credit
              ? 'Rs 45.00 credited to a/c XX1234 from Asha Rao. Ref 6345'
                    '12345678'
              : 'Rs 45.00 debited from a/c XX1234 to Asha Rao. Ref 6345'
                    '12345678',
          sender: 'AD-$sender',
        );
        await expectOneCounted();
      });
    }

    test('the bank SMS first', () async {
      await bankSms(
        'Rs 45.00 debited from a/c XX1234 to Asha Rao.',
        seconds: 0,
        sender: 'AD-PNBSMS',
      );
      await notify(gpay, paid, seconds: 10);
      await notify(pnbOne, bankDebit, seconds: 20);
      await expectOneCounted();
    });

    test('two notifications of one app stay two payments', () async {
      await notify(gpay, paid);
      await notify(gpay, '₹45.00 paid to Asha Rao', seconds: 20);
      expect(await counted(), hasLength(2));
    });

    test('two payments, each told twice', () async {
      await notify(gpay, paid);
      await notify(pnbOne, bankDebit, seconds: 10);
      await notify(gpay, '$paid again', seconds: 40);
      await notify(pnbOne, bankDebit, seconds: 50);
      expect(await ledger(), hasLength(2));
      expect(await counted(), hasLength(2));
    });

    test('two payees stay two payments', () async {
      await notify(gpay, 'You paid ₹45.00 to asha.rao@okaxis');
      await notify(
        pnbOne,
        '₹45.00 debited from your account to ravi.kumar@ybl',
        seconds: 20,
      );
      expect(await ledger(), hasLength(2));
    });

    test('two people stay two payments', () async {
      await notify(gpay, paid);
      await notify(
        pnbOne,
        '₹45.00 debited from A/c XX1234 to Ravi Kumar',
        seconds: 20,
      );
      expect(await counted(), hasLength(2));
    });

    test('over two minutes apart stay two payments', () async {
      await notify(gpay, paid);
      await notify(pnbOne, bankDebit, seconds: 121);
      expect(await counted(), hasLength(2));
    });
  });

  group("a bank app's alert with no account may be of another bank", () {
    const bobAlert = '₹45.00 debited from your account, paid to Asha Rao';
    const sbiSms = 'Rs 45.00 debited from a/c XX9876 to Asha Rao. SBI';

    test('the app first, then the SMS', () async {
      await notify(bobWorld, bobAlert);
      await bankSms(sbiSms, sender: 'AD-SBIUPI');
      await expectOneCounted('SBI');
    });

    test('the SMS first, then the app', () async {
      await bankSms(sbiSms, sender: 'AD-SBIUPI', seconds: 0);
      await notify(bobWorld, bobAlert, seconds: 30);
      await expectOneCounted('SBI');
    });

    test('a UPI app, then the bank app, then the SMS', () async {
      await notify(gpay, paid);
      await notify(bobWorld, bobAlert, seconds: 10);
      await bankSms(sbiSms, sender: 'AD-SBIUPI');
      await expectOneCounted('SBI');
    });

    test('an email that names the account', () async {
      await notify(bobWorld, bobAlert);
      await engine.ingestEmails([
        emailOf(
          from: 'alerts@alerts.sbi.bank.in',
          body:
              'Rs 45.00 debited from your a/c XX9876 to Asha Rao on '
              '23-12-26.',
          at: at.add(const Duration(minutes: 1)),
        ),
      ]);
      await expectOneCounted('SBI');
    });

    test('a statement of the other bank has the payment already', () async {
      await notify(bobWorld, bobAlert);
      final preview = await engine.previewStatement(
        StatementReading(
          bankId: 'sbi',
          accountLast4: '9876',
          from: at,
          to: at,
          rows: [
            StatementRow(
              day: DateTime.utc(2026, 12, 23),
              amount: const Paise(4500),
              direction: Direction.debit,
              balance: const Paise(100000),
              payee: CounterpartyName.tryFrom('ASHA RAO'),
              reference: null,
              positionInDay: 0,
            ),
          ],
          unreadable: 0,
        ),
        bank: 'SBI',
        accountLast4: '9876',
      );
      expect(preview.toAdd, 0);
    });

    test('another app that names the account', () async {
      await notify(bobWorld, bobAlert);
      await notify(pnbOne, bankDebit, seconds: 20);
      await expectOneCounted('PNB');
    });
  });

  group('a held row a clear message joins', () {
    const held = 'Rs 45.00 debited from A/c XX1234 via UPI';
    const sms =
        'Rs 45.00 debited from a/c XX1234 to Asha Rao. Ref 634512345678';

    test('counts once the SMS names the payee', () async {
      await notify(jkApp, held);
      expect(await counted(), isEmpty);
      await bankSms(sms, sender: 'AD-JKBANK');
      await expectOneCounted();
    });

    test('counts when an unclear alert is followed by the SMS', () async {
      await notify(
        jkApp,
        'Hooray! Rs 45.00 debited from A/c XX1234 to Asha '
        'Rao. Scratch and see',
      );
      expect(await counted(), isEmpty);
      await bankSms(sms, sender: 'AD-JKBANK');
      await expectOneCounted();
    });

    test('stays held when the user answered about it', () async {
      await notify(jkApp, held);
      final row = (await ledger()).single;
      await engine.database.customStatement(
        'INSERT INTO user_decisions (txn_id, kind, value, decided_at) '
        "VALUES (${row.id}, 'x', 'y', 0)",
      );
      await bankSms(sms, sender: 'AD-JKBANK');
      expect(await counted(), isEmpty);
    });

    test('stays held when a rescan held a clear reading', () async {
      await notify(gpay, paid);
      await engine.database.customStatement(
        "UPDATE transactions SET ledger_class = 'needsReview'",
      );
      await bankSms(sms, sender: 'AD-JKBANK');
      expect(await counted(), isEmpty);
    });
  });

  test('a long run of dates or words is judged in a moment', () {
    final facts = TransactionFacts(
      amount: const Paise(500),
      direction: Direction.debit,
      occurredAt: at,
      bank: 'Google Pay',
      method: PaymentMethod.upi,
    );
    final watch = Stopwatch()..start();
    for (final word in ['12-', 'on 12-12-26 ', '1 ', 'bank ', '. ', 'asha ']) {
      for (final length in [120, 50000]) {
        final text =
            'You paid ₹5 to Asha on ${word * (length ~/ word.length)}!x';
        expect(isPlainAlert(text, facts, ['HDFC Bank']), isFalse);
      }
    }
    expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
  });

  group('a strict app', () {
    for (final (package, text) in [
      (
        'com.sbi.upi',
        'Request for ₹200 received from asha@okaxis. Approve to pay',
      ),
      ('com.naviapp', '₹50,000 credited to Rahul in 5 minutes! You are next'),
      (
        'com.naviapp',
        'Asha from Delhi received ₹500 from Navi. Pay now to win yours',
      ),
      (
        'in.jfs.jiofinance',
        'Get ₹2,00,000 transferred to your account from Jio Finance today',
      ),
      ('com.popclub.android', 'You received ₹50 worth POPcoins from Myntra'),
      (
        'in.gokiwi.kiwitpap',
        '₹120 credited to your Kiwi rewards from KFC spends',
      ),
      (
        'money.super.payments',
        'You sent ₹200 to Asha Rao last month. Pay again',
      ),
      (
        'com.ge.capital.konysbiapp',
        'Convert your purchase of Rs. 5,000 at Croma to Flexipay EMI',
      ),
      ('com.creditcard.onecard', 'Convert ₹5,000 spent at Amazon to EMI'),
    ]) {
      test('does not count "$text"', () async {
        await notify(package, text);
        expect(await counted(), isEmpty);
      });
    }

    test('small alerts count, on every app', () async {
      // The IST day each message arrives, as an alert quotes it.
      String day(int i) {
        final ist = at.add(Duration(hours: i, minutes: 330));
        return '${ist.day}-${ist.month}-${ist.year}';
      }

      final shapes = <String Function(int, int)>[
        (a, r) => '₹$a debited from your account to Asha Rao',
        (a, r) => '₹$a credited to your account from Asha Rao',
        (a, r) => '₹$a.00 debited from your account, paid to Asha Rao',
        (a, r) => 'Rs $a debited from A/c XX1234 to Asha Rao via UPI. Ref $r',
        (a, r) => 'You paid ₹$a to Asha Rao',
        (a, r) => 'You sent ₹$a to Asha Rao. UPI Ref No $r',
        (a, r) => 'You received ₹$a from Asha Rao on ${day(r % 100000)}',
        (a, r) => 'Paid ₹$a to Asha Rao. Avl Bal Rs 1,234.50',
        (a, r) => 'Received ₹$a from Asha Rao',
        (a, r) => 'Asha Rao paid you ₹$a',
        (a, r) => 'Asha Rao sent you ₹$a.',
      ];
      var i = 0;
      final sent = <String>[];
      final batch = <IncomingNotification>[];
      for (final a in bundle.notificationApps) {
        for (final shape in shapes) {
          final text = shape(20 + i, 634500000000 + i);
          sent.add('${a.package}: $text');
          batch.add(
            notificationOf(
              key: '$i',
              package: a.package,
              text: text,
              at: at.add(Duration(hours: i)),
            ),
          );
          i++;
        }
      }
      await engine.ingestNotifications(batch);
      final rows = await ledger();
      expect(rows, hasLength(sent.length));
      for (final r in rows) {
        final line = sent[r.amount.value ~/ 100 - 20];
        final credit = RegExp('credited|eceived|you ₹').hasMatch(line);
        expect(
          r.direction,
          credit ? Direction.credit : Direction.debit,
          reason: line,
        );
      }
      expect([
        for (final r in rows)
          if (r.ledgerClass == LedgerClass.needsReview)
            sent[r.amount.value ~/ 100 - 20],
      ], isEmpty);
    });
  });

  const phonePe = 'com.phonepe.app';
  const hdfcApp = 'com.hdfcbank.android.now';

  group('two named payees join only when they agree', () {
    test('two shops through two apps stay two payments', () async {
      await notify(gpay, 'You paid ₹50.00 to Sharma Tea Stall');
      await notify(phonePe, 'Paid ₹50 to Gupta Medicals', seconds: 60);
      expect(await counted(), hasLength(2));
    });

    test('three credits from three people through three apps', () async {
      await notify(gpay, 'You received ₹100 from Zubeda Lakdawala');
      await notify(phonePe, 'Received ₹100 from Tenzin Wangmo', seconds: 20);
      await notify(
        'net.one97.paytm',
        'Received ₹100 from Lobsang Dorje',
        seconds: 40,
      );
      expect(await counted(), hasLength(3));
    });

    test('one shop spelt two ways is one payment', () async {
      await notify(gpay, 'You paid ₹50.00 to Sharma Tea Stall');
      await notify(phonePe, 'Paid ₹50 to SHARMA STALL', seconds: 30);
      await expectOneCounted();
    });

    test('a UPI id against a name cannot be compared', () async {
      await notify(gpay, 'You paid ₹50.00 to sharma.tea@okaxis');
      await notify(phonePe, 'Paid ₹50 to Gupta Medicals', seconds: 30);
      await expectOneCounted();
    });

    test('a bank app and another bank SMS naming two shops', () async {
      await notify(
        hdfcApp,
        '₹50.00 debited from your account to Sharma Tea Stall',
      );
      await bankSms(
        'Rs 50.00 debited from a/c XX9876 to Gupta Medicals. SBI',
        seconds: 600,
        sender: 'AD-SBIUPI',
      );
      expect(await counted(), hasLength(2));
    });

    test('another bank SMS first, then the bank app', () async {
      await bankSms(
        'Rs 50.00 debited from a/c XX9876 to Gupta Medicals. SBI',
        seconds: 0,
        sender: 'AD-SBIUPI',
      );
      await notify(
        hdfcApp,
        '₹50.00 debited from your account to Sharma Tea Stall',
        seconds: 600,
      );
      expect(await counted(), hasLength(2));
    });
  });

  group('a bank app that posts late', () {
    Future<void> g() => notify(gpay, paid);
    Future<void> s() => bankSms(
      'Rs 45.00 debited from a/c XX1234 to Asha Rao.',
      seconds: 5,
      sender: 'AD-PNBSMS',
    );
    Future<void> p() => notify(pnbOne, bankDebit, seconds: 180);
    for (final (name, order) in [
      ('app, SMS, bank app', [g, s, p]),
      ('app, bank app, SMS', [g, p, s]),
      ('SMS, app, bank app', [s, g, p]),
      ('SMS, bank app, app', [s, p, g]),
      ('bank app, app, SMS', [p, g, s]),
      ('bank app, SMS, app', [p, s, g]),
    ]) {
      test('counts once: $name', () async {
        for (final step in order) {
          await step();
        }
        expect(await counted(), hasLength(1));
      });
    }

    test('a UPI app 3 minutes after the bank app and SMS', () async {
      await notify(pnbOne, bankDebit);
      await bankSms(
        'Rs 45.00 debited from a/c XX1234 to Asha Rao.',
        seconds: 5,
        sender: 'AD-PNBSMS',
      );
      await notify(gpay, paid, seconds: 180);
      expect(await counted(), hasLength(1));
    });

    test('a held second row counts once its own SMS comes', () async {
      await p();
      await g();
      await s();
      await bankSms(
        'Rs 45.00 debited from a/c XX1234 to Asha Rao. Ref 634512345678',
        seconds: 185,
        sender: 'AD-PNBSMS',
      );
      expect(await counted(), hasLength(2));
    });
  });

  group("a statement and a bank app's alert with no account", () {
    StatementReading reading(
      String bank,
      String? payee, {
      String account = '9876',
      String? reference,
    }) => StatementReading(
      bankId: bank.toLowerCase(),
      accountLast4: account,
      from: at,
      to: at,
      rows: [
        StatementRow(
          day: DateTime.utc(2026, 12, 23),
          amount: const Paise(50000),
          direction: Direction.debit,
          balance: const Paise(100000),
          payee: payee == null ? null : CounterpartyName.tryFrom(payee),
          reference: reference,
          positionInDay: 0,
        ),
      ],
      unreadable: 0,
    );
    Future<StatementPreview> statement(String bank, String? payee) =>
        engine.previewStatement(
          reading(bank, payee),
          bank: bank,
          accountLast4: '9876',
        );
    Future<int> import(
      String payee, {
      String bank = 'SBI',
      String account = '9876',
      String? reference,
    }) => engine.importStatement(
      reading(bank, payee, account: account, reference: reference),
      bank: bank,
      accountLast4: account,
    );

    const alert = '₹500.00 debited from your account to Sharma Tea Stall';

    test("another bank's line to another shop is added", () async {
      await notify(hdfcApp, alert);
      expect((await statement('SBI', 'GUPTA MEDICALS')).toAdd, 1);
      expect((await statement('SBI', null)).toAdd, 1);
      expect((await statement('SBI', 'SHARMA TEA')).toAdd, 0);
    });

    test("another bank's line for a held alert makes it count", () async {
      await notify(hdfcApp, 'Hooray! $alert');
      expect(await counted(), isEmpty);
      expect(await import('SHARMA TEA'), 0);
      expect(await ledger(), hasLength(1));
      expect((await counted()).single.ledgerClass, LedgerClass.spend);
    });

    test('one alert stands for one line, of one account', () async {
      await notify(hdfcApp, alert);
      expect(await import('SHARMA TEA'), 0);
      final row = (await counted()).single;
      expect((row.bank, row.accountLast4), ('SBI', '9876'));
      // The same statement again adds nothing.
      expect(await import('SHARMA TEA'), 0);
      expect(await ledger(), hasLength(1));
      // The same payment from two more accounts is two more payments.
      expect(await import('SHARMA TEA', bank: 'HDFC Bank', account: '1234'), 1);
      expect(await import('SHARMA TEA', account: '5555'), 1);
      expect(await counted(), hasLength(3));
    });

    test("the SMS of the statement's bank joins the alert's row", () async {
      await notify(hdfcApp, alert);
      expect(await import('SHARMA TEA'), 0);
      await bankSms(
        'Rs 500.00 debited from a/c XX9876 to Sharma Tea Stall.',
        sender: 'AD-SBIUPI',
      );
      expect(await ledger(), hasLength(1));
    });

    test('two references are two payments', () async {
      await notify(hdfcApp, '$alert. UPI Ref 634512345678');
      expect(await import('SHARMA TEA', reference: '634512345679'), 1);
      expect(await counted(), hasLength(2));
    });

    test('one reference, or none on the alert, is one payment', () async {
      await notify(hdfcApp, '$alert. UPI Ref 634512345678');
      expect(await import('SHARMA TEA', reference: '634512345678'), 0);
      expect(await counted(), hasLength(1));
    });

    test('an alert the user answered about stays as it is', () async {
      await notify(hdfcApp, 'Hooray! $alert');
      final row = (await ledger()).single;
      await engine.database.customStatement(
        'INSERT INTO user_decisions (txn_id, kind, value, decided_at) '
        "VALUES (${row.id}, 'x', 'y', 0)",
      );
      expect(await import('SHARMA TEA'), 0);
      expect(await counted(), isEmpty);
    });

    test("the app bank's own line matches as before", () async {
      await notify(hdfcApp, alert);
      expect((await statement('HDFC Bank', 'GUPTA MEDICALS')).toAdd, 0);
    });
  });

  group('a strict notification in doubt is held', () {
    for (final (title, body) in [
      ('Pay Asha Rao again?', 'You paid ₹200 to Asha Rao on 23-11-26'),
      ('', 'You paid ₹200 to Asha Rao yesterday'),
      ('', 'You sent ₹200 to Asha Rao 5 days ago'),
      ('', 'You received ₹500 from Asha Rao request'),
      ('Payment processing', 'You paid ₹200 to Asha Rao'),
      ('Personal loan', '₹50,000 credited to your account by Navi instantly'),
      ('', 'Received ₹500 from Navi Loan this festive season'),
      ('', 'You paid ₹200 to Asha Rao tomorrow'),
      ('', 'You paid ₹200 to Asha Rao last week'),
      ('', 'You sent ₹200 to Asha Rao, pending'),
      ('', 'You paid ₹200 to Asha Rao. Pay again'),
      ('', 'You received ₹500 from Asha Rao reward'),
      ('', '₹500 credited to your account from Navi Rewards'),
      ('Reminder', 'You paid ₹200 to Asha Rao'),
      ('Offer', 'You received ₹500 from Navi'),
      ('Monthly summary', 'You paid ₹2,000 to Asha Rao'),
      ('', 'You paid ₹200 to Asha Rao on 01-12-2026'),
      ('', 'You paid ₹200 to Asha Rao on 25 Dec'),
      ('', 'You paid ₹200 to Asha Rao - win at HDFC Bank'),
      ('', 'Paid ₹200 to Asha Rao in November'),
      ('', 'You received ₹500 from Asha Rao, accept now'),
      ('Collect request', 'Received ₹500 from Asha Rao'),
    ]) {
      test('"$title": "$body"', () async {
        await notify('com.naviapp', body, title: title);
        expect(await counted(), isEmpty);
      });
    }

    for (final (title, body) in [
      ('', 'You paid ₹200 to Asha Rao on 23-12-26'),
      ('', 'You paid ₹200 to Asha Rao on 22 Dec 2026'),
      ('Payment successful', 'You paid ₹200 to Asha Rao'),
      ('Money received', 'Asha Rao paid you ₹200'),
      ('Navi', 'Paid ₹200 to Asha Rao'),
      ('₹200 paid', 'You paid ₹200 to Asha Rao'),
    ]) {
      test('a plain one counts: "$title": "$body"', () async {
        await notify('com.naviapp', body, title: title);
        expect(await counted(), hasLength(1));
      });
    }
  });

  group('the cross-app table', () {
    const shop = 'You paid ₹50.00 to Sharma Tea Stall';
    const phonePeShop = 'Paid ₹50 to Sharma Tea Stall';
    var mails = 0;
    Future<void> mail(
      String body, {
      required int seconds,
      String from = 'alerts@hdfcbank.net',
    }) => engine.ingestEmails([
      emailOf(
        id: 'table${mails++}',
        from: from,
        body: body,
        at: at.add(Duration(seconds: seconds)),
      ),
    ]);

    /// Every order of [steps], each on a fresh ledger.
    void everyOrder(
      String name,
      Map<String, Future<void> Function()> steps,
      Future<void> Function() verify,
    ) {
      Iterable<List<String>> orders(List<String> of) sync* {
        if (of.isEmpty) yield [];
        for (final first in of) {
          for (final rest in orders([...of]..remove(first))) {
            yield [first, ...rest];
          }
        }
      }

      for (final order in orders(steps.keys.toList())) {
        test('$name: ${order.join(', ')}', () async {
          for (final step in order) {
            await steps[step]!();
          }
          await verify();
        });
      }
    }

    Future<void> two() async => expect(await counted(), hasLength(2));
    Future<void> one() async => expect(await counted(), hasLength(1));

    everyOrder('a second app 4 minutes after an email', {
      'Google Pay': () => notify(gpay, shop),
      'email': () => mail(
        'Rs 50.00 debited from account XX1234 to Sharma Tea Stall on '
        '23-12-2026.',
        seconds: 1,
      ),
      'PhonePe': () => notify(phonePe, phonePeShop, seconds: 240),
    }, two);

    everyOrder('a second app 10 minutes after an SMS', {
      'Google Pay': () => notify(gpay, shop),
      'SMS': () => bankSms(
        'Rs 50.00 debited from a/c XX1234 to Sharma Tea Stall.',
        seconds: 1,
      ),
      'PhonePe': () => notify(phonePe, phonePeShop, seconds: 600),
    }, two);

    everyOrder('two payments 5 hours apart and an email with no payee', {
      'Google Pay': () => notify(gpay, shop),
      'PhonePe': () => notify(phonePe, phonePeShop, seconds: 18000),
      'email': () => mail(
        'Rs 50.00 debited from account XX1234 on 23-12-2026.',
        seconds: 9000,
      ),
    }, two);

    for (final (name, send) in [
      (
        'an EMI offer',
        () => mail(
          'Rs 50 debited from your account XX1234. Convert it to EMI today.',
          seconds: 60,
          from: 'offers@dbs.com',
        ),
      ),
      (
        'an SMS from an unlisted sender',
        () => bankSms(
          'Rs 50.00 debited from a/c XX1234 to Sharma Tea Stall.',
          seconds: 60,
          sender: 'AD-ZZQBNK',
        ),
      ),
    ]) {
      test('$name holds and relabels no counted row', () async {
        await notify(gpay, shop);
        await notify(phonePe, phonePeShop, seconds: 7200);
        await send();
        final rows = await counted();
        expect(rows, hasLength(2));
        expect(rows.map((e) => e.bank), everyElement(isNot(contains('DBS'))));
        expect(rows.map((e) => e.bank), everyElement(isNot(contains('ZZQ'))));
      });
    }

    test('a legal name beside a brand, 5 seconds apart', () async {
      await notify(gpay, 'You paid ₹50.00 to Swiggy');
      await notify(
        pnbOne,
        '₹50.00 debited from your account to BUNDL TECHNOLOGIES',
        seconds: 5,
      );
      expect(await counted(), hasLength(1));
      expect(await ledger(), hasLength(2));
    });

    everyOrder("a contact's name beside the legal one", {
      'Google Pay': () => notify(gpay, 'You paid ₹50.00 to Mummy'),
      'PNB ONE': () => notify(
        pnbOne,
        '₹50.00 debited from A/c XX1234 to SUNITA DEVI via UPI',
        seconds: 20,
      ),
      'SMS': () => bankSms(
        'Rs 50.00 debited from a/c XX1234 to SUNITA DEVI.',
        seconds: 5,
        sender: 'AD-PNBSMS',
      ),
    }, one);

    test('two payees of one kind of app stay two payments', () async {
      await notify(gpay, 'You paid ₹50.00 to Mummy');
      await notify(phonePe, 'Paid ₹50 to SUNITA DEVI', seconds: 20);
      expect(await counted(), hasLength(2));
    });

    test('a held twin counts when the other row cannot be it', () async {
      await notify(gpay, 'You paid ₹50.00 to Swiggy');
      await notify(
        pnbOne,
        '₹50.00 debited from your account to BUNDL TECHNOLOGIES',
        seconds: 5,
      );
      await bankSms(
        'Rs 50.00 debited from a/c XX1234 to Zomato Ltd.',
        seconds: 10,
        sender: 'AD-PNBSMS',
      );
      expect(await counted(), hasLength(2));
      expect(await ledger(), hasLength(2));
    });

    for (final (name, message) in [
      (
        'an SMS',
        () => bankSms(
          'Rs 50.00 debited from a/c XX1234 to Sharma Tea Stall.',
          seconds: 5,
        ),
      ),
      (
        'an email',
        () => mail(
          'Rs 50.00 debited from account XX1234 to Sharma Tea Stall on '
          '23-12-2026.',
          seconds: 5,
        ),
      ),
    ]) {
      everyOrder('two shops through two apps, and $name of the first', {
        'Google Pay': () => notify(gpay, shop),
        'message': message,
        'PhonePe': () =>
            notify(phonePe, 'Paid ₹50 to Gupta Medicals', seconds: 60),
      }, two);
    }

    test('a shop only the bank app names is a possible twin', () async {
      await notify(gpay, shop);
      await bankSms(
        'Rs 50.00 debited from a/c XX1234 to Sharma Tea Stall.',
        seconds: 5,
      );
      await notify(
        hdfcApp,
        '₹50.00 debited from your account to Gupta Medicals',
        seconds: 60,
      );
      expect(await counted(), hasLength(1));
      expect(await ledger(), hasLength(2));
    });

    for (final account in ['your account', 'A/c XX1234']) {
      everyOrder("a contact's name and a late alert on $account", {
        'Google Pay': () => notify(gpay, 'You paid ₹50.00 to Mummy'),
        'SMS': () => bankSms(
          'Rs 50.00 debited from a/c XX1234 to SUNITA DEVI.',
          seconds: 5,
          sender: 'AD-PNBSMS',
        ),
        'PNB ONE': () => notify(
          pnbOne,
          '₹50.00 debited from $account to SUNITA DEVI via UPI',
          seconds: 180,
        ),
      }, one);
    }

    for (final payee in ['Swiggy', 'Ravi Kumar', 'Gupta Medicals']) {
      Future<void> app() => notify(gpay, 'You paid ₹50.00 to $payee');
      Future<void> sms() =>
          bankSms('Rs 50.00 debited from a/c XX1234 to ASHA RAO.', seconds: 65);
      Future<void> late() => notify(
        hdfcApp,
        '₹50.00 debited from A/c XX1234 to ASHA RAO via UPI',
        seconds: 400,
      );
      for (final (name, order) in [
        ('SMS, HDFC app, Google Pay', [sms, late, app]),
        ('HDFC app, SMS, Google Pay', [late, sms, app]),
        ('Google Pay, HDFC app, SMS', [app, late, sms]),
        ('HDFC app, Google Pay, SMS', [late, app, sms]),
      ]) {
        test('$payee is no contact\'s name for Asha Rao: $name', () async {
          for (final step in order) {
            await step();
          }
          await two();
        });
      }
    }

    test('a bank SMS with no payee vouches for one person only', () async {
      await notify(gpay, 'You paid ₹50.00 to Ravi Kumar');
      await bankSms('Rs 50.00 debited from a/c XX1234.', seconds: 100);
      await notify(
        hdfcApp,
        '₹50.00 debited from A/c XX1234 to ASHA RAO via UPI',
        seconds: 805,
      );
      expect(await counted(), hasLength(2));
    });

    group("a bank's app and message naming two payees of one account", () {
      Future<void> sms() => bankSms(
        'Rs 50.00 debited from a/c XX1234 to SUNITA DEVI.',
        seconds: 40,
      );
      Future<void> email() => mail(
        'Rs 50.00 debited from account XX1234 to SUNITA DEVI on 23-12-2026.',
        seconds: 40,
      );
      Future<void> app() => notify(
        hdfcApp,
        '₹50.00 debited from A/c XX1234 to Sharma Tea Stall via UPI',
        seconds: 860,
      );
      Future<void> oneAndOneHeld() async {
        expect(await counted(), hasLength(1));
        expect(await ledger(), hasLength(2));
      }

      everyOrder('an SMS', {'SMS': sms, 'HDFC app': app}, oneAndOneHeld);
      everyOrder('an email', {'email': email, 'HDFC app': app}, oneAndOneHeld);
      everyOrder(
        'a UPI app agrees with the bank app',
        {
          'SMS': sms,
          'Google Pay': () => notify(gpay, shop, seconds: 809),
          'HDFC app': app,
        },
        () async {
          await two();
          expect(await ledger(), hasLength(2));
        },
      );

      test('the row whose payee agrees is taken', () async {
        await sms();
        await notify(gpay, shop, seconds: 950);
        await app();
        await two();
        expect(await ledger(), hasLength(2));
      });
    });

    everyOrder('a bank app and another bank naming two payees', {
      'Google Pay': () => notify(gpay, shop),
      'SMS': () => bankSms(
        'Rs 50.00 debited from a/c XX9876 to Sharma Tea Stall.',
        seconds: 5,
        sender: 'AD-SBIUPI',
      ),
      'HDFC app': () => notify(
        hdfcApp,
        '₹50.00 debited from your account to Gupta Medicals',
        seconds: 60,
      ),
    }, two);

    everyOrder('one bank app and two shops through two apps', {
      'PNB ONE': () => notify(
        pnbOne,
        '₹50.00 debited from A/c XX1234 to BUNDL TECHNOLOGIES via UPI',
      ),
      'PhonePe': () => notify(phonePe, 'Paid ₹50 to Swiggy', seconds: 5),
      'Google Pay': () => notify(gpay, shop, seconds: 30),
    }, two);

    group('a message with no payee still names the bank', () {
      Future<void> hdfcRow() async {
        final row = (await counted()).single;
        expect(row.bank, 'HDFC');
        expect(row.counterparty, 'Asha Rao');
        expect(await ledger(), hasLength(1));
      }

      Future<void> app() => notify(gpay, 'You paid ₹50.00 to Asha Rao');
      everyOrder('an SMS', {
        'Google Pay': app,
        'SMS': () => bankSms('Rs 50.00 debited from a/c XX1234.', seconds: 5),
      }, hdfcRow);
      everyOrder('an email', {
        'Google Pay': app,
        'email': () =>
            mail('Rs 50.00 debited from account XX1234.', seconds: 5),
      }, hdfcRow);
    });

    everyOrder(
      'an unlisted SMS is no other bank of a bank app',
      {
        'HDFC app': () =>
            notify(hdfcApp, '₹50.00 debited from your account to Asha Rao'),
        'unlisted SMS': () => bankSms(
          'Rs 50.00 debited from a/c XX4321 to Asha Rao.',
          seconds: 5,
          sender: 'AD-ZZQBNK',
        ),
        'HDFC SMS': () => bankSms(
          'Rs 50.00 debited from a/c XX1234 to Asha Rao.',
          seconds: 10,
        ),
      },
      () async {
        expect((await counted()).single.bank, 'HDFC');
        expect(await ledger(), hasLength(2));
      },
    );

    group('a possible twin the user confirmed', () {
      Future<void> confirmed() async {
        await notify(gpay, 'You paid ₹50.00 to Swiggy');
        await notify(
          pnbOne,
          '₹50.00 debited from your account to BUNDL TECHNOLOGIES',
          seconds: 5,
        );
        final held = (await ledger()).singleWhere(
          (e) => e.ledgerClass == LedgerClass.needsReview,
        );
        await engine.confirmLooksRight(held.id);
        expect(await counted(), hasLength(2));
      }

      for (final payee in [' to BUNDL TECHNOLOGIES', ' to Swiggy', '']) {
        test('takes its own SMS "$payee" and leaves the other', () async {
          await confirmed();
          await bankSms(
            'Rs 50.00 debited from a/c XX1234$payee.',
            seconds: 10,
            sender: 'AD-PNBSMS',
          );
          expect(await counted(), hasLength(2));
          await bankSms(
            'Rs 50.00 debited from a/c XX9876 to Swiggy.',
            seconds: 20,
            sender: 'AD-SBIUPI',
          );
          expect(await counted(), hasLength(2));
          // A bare SMS that fits both waits in a row of its own.
          expect(await ledger(), hasLength(payee.isEmpty ? 3 : 2));
        });
      }
    });

    test('two references stay two payments beside a bare SMS', () async {
      await notify(
        'in.org.npci.upiapp',
        'Paid ₹50.00 to Asha Rao. UPI Ref 634512345678',
      );
      await notify(
        hdfcApp,
        '₹50.00 debited from A/c XX1234 to Asha Rao. UPI Ref 634512345679',
        seconds: 20,
      );
      await two();
      await bankSms('Rs 50.00 debited from a/c XX1234 to Asha Rao.');
      await two();
    });

    group('a bank app and a statement of another bank', () {
      Future<void> import(String payee) async {
        final reading = StatementReading(
          bankId: 'sbi',
          accountLast4: '9876',
          from: at,
          to: at,
          rows: [
            StatementRow(
              day: DateTime.utc(2026, 12, 23),
              amount: const Paise(50000),
              direction: Direction.debit,
              balance: const Paise(100000),
              payee: CounterpartyName.tryFrom(payee),
              reference: null,
              positionInDay: 0,
            ),
          ],
          unreadable: 0,
        );
        await engine.importStatement(
          reading,
          bank: 'SBI',
          accountLast4: '9876',
        );
      }

      Future<void> alert(String payee) => notify(
        hdfcApp,
        '₹500.00 debited from your account to $payee',
        seconds: 86400,
      );

      everyOrder('a shop against a UPI id', {
        'statement': () => import('GUPTA MEDICALS'),
        'app': () => alert('sharma.tea@ybl'),
      }, two);

      everyOrder('one payee', {
        'statement': () => import('SHARMA TEA'),
        'app': () => alert('Sharma Tea Stall'),
      }, one);
    });
  });

  group('a title a strict app may write', () {
    for (final (title, body) in [
      ('Amount Debited', 'You paid ₹200 to Asha Rao'),
      ('Debit alert on A/c XX1234', 'You paid ₹200 to Asha Rao'),
      ('Dear Customer', 'You paid ₹200 to Asha Rao'),
      ('Fund Transfer', 'You paid ₹200 to Asha Rao'),
      ('Payment to Asha Rao', 'You paid ₹200 to Asha Rao'),
      ('Asha Rao', 'You paid ₹200 to Asha Rao'),
      ('', 'You paid ₹50 to Amazon Pay'),
    ]) {
      test('"$title": "$body" counts', () async {
        await notify('com.naviapp', body, title: title);
        expect(await counted(), hasLength(1));
      });
    }
  });

  test(
    'an alert that is all in the title counts, a doubtful one does not',
    () async {
      await notify('com.naviapp', '', title: 'You paid ₹45 to Asha Rao');
      await notify(
        'com.naviapp',
        '',
        title: 'You paid ₹70 to Asha Rao yesterday',
        seconds: 5,
      );
      expect((await counted()).single.amount.value, 4500);
    },
  );
}
