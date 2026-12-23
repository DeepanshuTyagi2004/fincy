import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/parse/parser.dart';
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
        'com.myairtelapp',
        'Recharge due',
        'Your ₹299 pack expires tomorrow. Recharge now',
      ),
      (
        'com.myairtelapp',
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
}
