import 'package:fincy_engine/fincy_engine.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  late FincyEngine engine;
  final at = DateTime.utc(2026, 12, 8, 10, 20);

  setUp(() async => engine = await openTestEngine());
  tearDown(() => engine.close());

  Future<List<LedgerEntry>> ledger() => engine.watchLedger().first;

  group('every bundled notification template reads its sample', () {
    for (final f in loadNotificationFixtures()) {
      test(f['name'] as String, () async {
        final expect_ = f['expect'] as Map<String, Object?>;
        final report = await engine.ingestNotifications([
          notificationFromFixture(f),
        ]);
        expect(report.parsed, 1);
        final entry = (await ledger()).single;
        expect(entry.amount.value, expect_['amount']);
        expect(entry.direction.name, expect_['direction']);
        expect(entry.bank, expect_['bank']);
        expect(entry.counterparty, expect_['counterparty']);
        expect(entry.method, PaymentMethod.upi);
        expect(entry.channels, {Channel.notification});
        expect(entry.unsure, isFalse);
        expect(await storedTemplateIds(engine), [expect_['template']]);
      });
    }
  });

  test('slice credit notification becomes a counted credit', () async {
    final f = loadNotificationFixtures().firstWhere(
      (f) => f['name'] == 'slice_notif_received',
    );
    final report = await engine.ingestNotifications([
      notificationFromFixture(f),
    ]);
    expect(report.parsed, 1);
    final entry = (await ledger()).single;
    expect(entry.direction, Direction.credit);
    expect(entry.amount.value, 48000);
    expect(entry.ledgerClass, isNot(LedgerClass.needsReview));
  });

  test('parses Google Pay paid notification', () async {
    await engine.ingestNotifications([
      notificationOf(
        title: 'Paid ₹499 to Swiggy',
        text: 'Payment successful',
        at: at,
      ),
    ]);
    final entry = (await ledger()).single;
    expect(entry.amount.value, 49900);
    expect(entry.direction, Direction.debit);
    expect(entry.counterparty, 'Swiggy');
    expect(entry.ledgerClass, LedgerClass.spend);
    expect(entry.occurredAt, at);
  });

  test('ignores package not in notificationApps', () async {
    final report = await engine.ingestNotifications([
      notificationOf(
        package: 'com.whatsapp',
        title: 'Paid ₹499 to Swiggy',
        text: 'Payment successful',
        at: at,
      ),
    ]);
    expect(report.nonFinancial, 1);
    expect(await ledger(), isEmpty);
  });

  test('OTP notification rejected', () async {
    final report = await engine.ingestNotifications([
      notificationOf(
        title: 'Verification',
        text: '482913 is your OTP for a payment of ₹499',
        at: at,
      ),
    ]);
    expect(report.nonFinancial, 1);
    expect(await ledger(), isEmpty);
  });

  test('chatter without a payment is not read', () async {
    final report = await engine.ingestNotifications([
      notificationOf(title: 'New offer', text: 'Win rewards today', at: at),
    ]);
    expect(report.nonFinancial, 1);
  });

  test('same key twice, or the same text reposted, is a duplicate', () async {
    final n = notificationOf(title: 'Paid ₹80 to Chai', text: 'Done', at: at);
    final repost = notificationOf(
      key: 'k2',
      title: 'Paid ₹80 to Chai',
      text: 'Done',
      at: at.add(const Duration(seconds: 30)),
    );
    final first = await engine.ingestNotifications([n]);
    final second = await engine.ingestNotifications([n, repost]);
    expect(first.parsed, 1);
    expect(second.duplicates, 2);
    expect(await ledger(), hasLength(1));
  });

  test(
    'a bank app notification the templates miss is read as unsure',
    () async {
      await engine.ingestNotifications([
        notificationOf(
          package: 'com.snapwork.hdfc',
          title: 'HDFC Bank',
          text: 'Rs 640.00 debited from a/c XX1234 at CAFE',
          at: at,
        ),
      ]);
      final entry = (await ledger()).single;
      expect(entry.bank, 'HDFC');
      expect(entry.unsure, isTrue);
    },
  );

  test(
    'a non-bank app notification the templates miss is read as unsure',
    () async {
      await engine.ingestNotifications([
        notificationOf(
          package: 'com.dreamplug.androidapp',
          title: 'CRED',
          text: 'Rs 640.00 debited to your bill',
          at: at,
        ),
      ]);
      final entry = (await ledger()).single;
      expect(entry.bank, 'CRED');
      expect(entry.unsure, isTrue);
    },
  );

  test('same key two payments hours apart are two rows', () async {
    for (final h in [10, 13]) {
      await engine.ingestNotifications([
        notificationOf(
          title: 'Paid ₹499 to Swiggy',
          text: 'Done',
          at: DateTime.utc(2026, 12, 8, h),
        ),
      ]);
    }
    expect(await ledger(), hasLength(2));
  });

  test('same key same text re-posted within a minute is a duplicate', () async {
    for (final s in [0, 40]) {
      await engine.ingestNotifications([
        notificationOf(
          title: 'Paid ₹499 to Swiggy',
          text: 'Done',
          at: DateTime.utc(2026, 12, 8, 10, 0, s),
        ),
      ]);
    }
    expect(await ledger(), hasLength(1));
  });

  group('payment-app notifications that are not a completed payment', () {
    const gpay = 'com.google.android.apps.nbu.paisa.user';
    const phonepe = 'com.phonepe.app';
    const paytm = 'net.one97.paytm';
    const hdfc = 'com.snapwork.hdfc';
    final ignored = <String, (String, String, String)>{
      'otp': (phonepe, 'PhonePe', '482913 is your OTP to pay ₹500'),
      'bill due title': (
        gpay,
        'Due date for Andhra Pradesh electricity',
        '₹821.00 due on Nov 21, 2026.',
      ),
      'collect request': (gpay, '', 'Asha Rao requested ₹200 from you'),
      'collect request on PhonePe': (
        phonepe,
        'Payment request',
        'Asha Rao requested ₹200 from you',
      ),
      'cashback': (
        phonepe,
        'Cashback',
        'You received cashback of ₹50 on your payment',
      ),
      'reward credited': (
        paytm,
        'Rewards',
        'Cashback of ₹25 credited to your Paytm wallet',
      ),
      'offer': (gpay, 'Offer', 'Get ₹100 off. Sent to you as a reward offer'),
      'failed': (
        gpay,
        'Payment Failed',
        'Payment of ₹500 to Cafe Mocha failed. Amount will not be deducted.',
      ),
      'failed on PhonePe': (
        phonepe,
        '',
        'Payment of ₹500 to Cafe Mocha failed. Money will not be deducted.',
      ),
      'pending': (
        phonepe,
        'Payment pending',
        'Your payment of ₹500 to Cafe Mocha is pending',
      ),
      'initiated': (
        phonepe,
        'Payment initiated',
        'Payment of ₹500 to Cafe Mocha initiated',
      ),
      'processing': (
        paytm,
        'Processing',
        'Your payment of ₹500 to Cafe Mocha is being processed',
      ),
      'refund initiated': (
        gpay,
        'Refund initiated',
        'Refund of ₹299.00 from Cafe Mocha initiated. It will be credited in 3-5 days.',
      ),
      'balance check': (
        hdfc,
        'Balance',
        'Your available balance is ₹12,000.00',
      ),
      'circle without amount': (
        phonepe,
        'Payment successful!',
        'Asha Rao has paid Meera Stores.',
      ),
    };
    for (final e in ignored.entries) {
      test('${e.key} makes no row', () async {
        final (package, title, text) = e.value;
        final report = await engine.ingestNotifications([
          notificationOf(package: package, title: title, text: text, at: at),
        ]);
        expect(report.parsed, 0);
        expect(await ledger(), isEmpty);
      });
    }
  });

  test('CRED card bill payment is a card payment, not spend', () async {
    final report = await engine.ingestNotifications([
      notificationOf(
        package: 'com.dreamplug.androidapp',
        title: 'CRED',
        text: 'paid ₹5,000 to HDFC Bank credit card. payment successful',
        at: at,
      ),
    ]);
    expect(report.parsed, 1);
    final entry = (await ledger()).single;
    expect(entry.amount.value, 500000);
    expect(entry.counterparty, 'HDFC Bank');
    expect(entry.method, PaymentMethod.card);
    expect(entry.ledgerClass, LedgerClass.transfer);
    expect(await storedTemplateIds(engine), ['cred_notif_card_bill']);
  });

  test('CRED UPI payment is read', () async {
    await engine.ingestNotifications([
      notificationOf(
        package: 'com.dreamplug.androidapp',
        title: '',
        text: '₹650 paid to Cafe Mocha via CRED UPI',
        at: at,
      ),
    ]);
    final entry = (await ledger()).single;
    expect(entry.amount.value, 65000);
    expect(entry.direction, Direction.debit);
    expect(entry.counterparty, 'Cafe Mocha');
  });

  test('notification templates never read an SMS or an email', () async {
    await engine.ingest([
      smsOf('Asha Rao sent ₹300 to you.', at, sender: 'VM-PHONEPE'),
      smsOf('Received ₹50 from Asha Rao on Paytm', at, sender: 'VM-PAYTM'),
      smsOf('Paid ₹10 to Asha Rao', at, sender: 'AD-HDFCBK'),
    ]);
    await engine.ingestEmails([
      emailOf(body: 'Asha Rao sent you ₹240.00.', at: at),
      emailOf(id: 'm2', body: 'Payment of ₹962 to BILLER successful', at: at),
    ]);
    // The generic reader may read these (it reads `₹`), but never as a
    // notification template, and never as a counted row: no account ending.
    final ids = await storedTemplateIds(engine);
    expect(
      ids.whereType<String>().where((id) => id.contains('_notif_')),
      isEmpty,
    );
    expect(
      (await ledger()).map((e) => e.ledgerClass),
      everyElement(LedgerClass.needsReview),
    );
  });
}
