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
}
