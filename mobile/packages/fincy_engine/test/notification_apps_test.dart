import 'package:fincy_engine/fincy_engine.dart';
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
              payee: null,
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
      final shapes = <String Function(int, int)>[
        (a, r) => '₹$a debited from your account to Asha Rao',
        (a, r) => '₹$a credited to your account from Asha Rao',
        (a, r) => '₹$a.00 debited from your account, paid to Asha Rao',
        (a, r) => 'Rs $a debited from A/c XX1234 to Asha Rao via UPI. Ref $r',
        (a, r) => 'You paid ₹$a to Asha Rao',
        (a, r) => 'You sent ₹$a to Asha Rao. UPI Ref No $r',
        (a, r) => 'You received ₹$a from Asha Rao on 23-12-26',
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
}
