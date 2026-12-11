import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/scan/scan_match.dart';
import 'package:fincy_engine/src/store/database.dart';
import 'package:test/test.dart';

import 'support.dart';

UpiQr _qr({
  String pa = 'demo.shop@okbank',
  String? pn = 'Demo Store',
  String? mc = '5411',
  Paise? amount,
}) => UpiQr(
  uri: 'upi://pay?pa=$pa',
  payeeAddress: pa,
  payeeName: pn,
  mcc: mc,
  amount: amount,
);

void main() {
  late FincyEngine engine;
  late FincyDatabase db;

  setUp(() async {
    engine = await FincyEngine.open(
      executor: NativeDatabase.memory(),
      parserBundleJson: bundleJson(),
      merchantsJson: merchantsJson(),
      shopWordsJson: shopWordsJson(),
      fingerprintKey: List<int>.generate(32, (i) => i),
    );
    db = engine.database;
  });
  tearDown(() => engine.close());

  Future<int> payment({
    required DateTime at,
    int paise = 25000,
    String? upiId,
    String? counterparty,
    String ledgerClass = 'spend',
    String direction = 'debit',
  }) => db
      .into(db.transactions)
      .insert(
        TransactionsCompanion.insert(
          amountPaise: paise,
          direction: direction,
          ledgerClass: ledgerClass,
          occurredAt: at,
          bank: 'HDFC',
          method: 'upi',
          upiId: Value(upiId),
          counterparty: Value(counterparty),
        ),
      );

  Future<LedgerEntry> entry(int id) async =>
      (await engine.watchLedger().first).singleWhere((e) => e.id == id);

  Future<void> record(UpiQr qr) async {
    await engine.recordScan(qr);
    await engine.reclassify();
  }

  DateTime soon(int minutes) =>
      DateTime.now().toUtc().add(Duration(minutes: minutes));

  group('top spends group like the list', () {
    test(
      'a scan-named payee groups with the same name, as the list does',
      () async {
        final a = await payment(at: soon(2), upiId: 'demo.shop@okbank');
        final b = await payment(at: soon(3), counterparty: 'Demo Store');
        await record(_qr());
        final top = await engine.topSpends(
          DateTime.now().toUtc().subtract(const Duration(days: 1)),
          DateTime.now().toUtc().add(const Duration(hours: 1)),
        );
        expect(top, hasLength(1));
        expect(top.single.count, 2);
        expect(top.single.payee, 'Demo Store');
        final keys = {
          for (final e in await engine.watchLedger().first)
            if (e.id == a || e.id == b)
              spendGroupKey(
                merchantId: e.merchantId,
                counterparty: e.counterparty,
                upiId: e.upiId,
              ),
        };
        expect(keys, {top.single.key});
      },
    );
  });

  group('matching in classifyAll', () {
    test('a UPI id match gives the MCC category, payee and UPI id', () async {
      final id = await payment(at: soon(2), upiId: 'demo.shop@okbank');
      await record(_qr(pa: 'Demo.Shop@OkBank'));
      final e = await entry(id);
      expect(e.category, 'groceries');
      expect(e.categorySource, CategorySource.scan);
      expect(e.counterparty, 'Demo Store');
      expect(e.upiId, 'demo.shop@okbank');
      expect((await db.select(db.scanIntents).get()).single.matchedTxnId, id);
    });

    test('mc 0000 gives no category but still fills the payee', () async {
      final id = await payment(at: soon(2), upiId: 'demo.shop@okbank');
      await record(_qr(mc: '0000'));
      final e = await entry(id);
      expect(e.categorySource, CategorySource.none);
      expect(e.category, 'other');
      expect(e.counterparty, 'Demo Store');
    });

    test('a scan with no mc and no name still matches by UPI id', () async {
      final id = await payment(at: soon(2), upiId: 'demo.shop@okbank');
      await record(_qr(mc: null, pn: null));
      final e = await entry(id);
      expect(e.categorySource, CategorySource.none);
      expect(e.counterparty, isNull);
      expect((await db.select(db.scanIntents).get()).single.matchedTxnId, id);
    });

    test('the message keeps its own payee and UPI id', () async {
      final id = await payment(
        at: soon(2),
        upiId: 'demo.shop@okbank',
        counterparty: 'DEMO STORE PVT',
      );
      await record(_qr(pn: 'Other Name'));
      final e = await entry(id);
      expect(e.counterparty, 'DEMO STORE PVT');
      expect(e.upiId, 'demo.shop@okbank');
      expect(e.categorySource, CategorySource.scan);
    });

    test('a name match needs the amount to agree when am is known', () async {
      final wrong = await payment(
        at: soon(2),
        counterparty: 'demo store',
        paise: 10000,
      );
      await record(_qr(amount: const Paise(25000)));
      expect((await entry(wrong)).categorySource, CategorySource.none);
      final right = await payment(
        at: soon(3),
        counterparty: 'DEMO STORE PVT LTD',
        paise: 25000,
      );
      await engine.reclassify();
      expect((await entry(right)).categorySource, CategorySource.scan);
    });

    test('a name match without a known amount needs no amount', () async {
      final id = await payment(at: soon(2), counterparty: 'Demo Store');
      await record(_qr());
      final e = await entry(id);
      expect(e.category, 'groceries');
      expect(e.upiId, 'demo.shop@okbank');
    });

    test('a different name or UPI id does not match', () async {
      final id = await payment(
        at: soon(2),
        counterparty: 'Someone Else',
        upiId: 'other@okbank',
      );
      await record(_qr());
      expect((await entry(id)).categorySource, CategorySource.none);
      final bare = await payment(at: soon(3));
      await engine.reclassify();
      expect((await entry(bare)).categorySource, CategorySource.none);
    });

    test(
      'the scan beats the directory, and 0000 leaves the directory',
      () async {
        final id = await payment(at: soon(2), counterparty: 'SWIGGY');
        await engine.reclassify();
        expect((await entry(id)).categorySource, CategorySource.merchant);
        await record(_qr(pn: 'Swiggy', mc: '5411'));
        final e = await entry(id);
        expect(e.categorySource, CategorySource.scan);
        expect(e.category, 'groceries');
        expect(e.merchantName, isNotNull);
        await db.delete(db.scanIntents).go();
        await record(_qr(pn: 'Swiggy', mc: '0000'));
        expect((await entry(id)).categorySource, CategorySource.merchant);
      },
    );

    test('a user category and a payee rule still win', () async {
      final id = await payment(at: soon(2), upiId: 'demo.shop@okbank');
      await record(_qr());
      await engine.setCategory(id, 'health');
      var e = await entry(id);
      expect(
        (e.category, e.categorySource),
        ('health', CategorySource.userTxn),
      );
      expect(e.counterparty, 'Demo Store');
      final other = await payment(at: soon(5), upiId: 'rule.me@okbank');
      await engine.upsertRule('rule.me@okbank', 'food');
      await record(_qr(pa: 'rule.me@okbank'));
      e = await entry(other);
      expect((e.category, e.categorySource), ('food', CategorySource.userRule));
    });

    test('a transfer, a held guess and an excluded row do not match', () async {
      final transfer = await payment(at: soon(2), upiId: 'demo.shop@okbank');
      await engine.setTransfer(transfer, isTransfer: true);
      final held = await payment(
        at: soon(3),
        upiId: 'demo.shop@okbank',
        ledgerClass: 'needsReview',
      );
      final excluded = await payment(at: soon(4), upiId: 'demo.shop@okbank');
      await engine.setExcluded(excluded, excluded: true);
      final credit = await payment(
        at: soon(5),
        upiId: 'demo.shop@okbank',
        ledgerClass: 'income',
        direction: 'credit',
      );
      await record(_qr());
      expect((await entry(transfer)).categorySource, CategorySource.transfer);
      expect((await entry(held)).categorySource, CategorySource.none);
      expect((await entry(excluded)).categorySource, CategorySource.none);
      expect((await entry(credit)).categorySource, CategorySource.none);
      expect(
        (await db.select(db.scanIntents).get()).single.matchedTxnId,
        isNull,
      );
    });

    test(
      'a payment before the scan or after 30 minutes is not matched',
      () async {
        final before = await payment(at: soon(-10), upiId: 'demo.shop@okbank');
        final late = await payment(at: soon(40), upiId: 'demo.shop@okbank');
        await record(_qr());
        expect((await entry(before)).categorySource, CategorySource.none);
        expect((await entry(late)).categorySource, CategorySource.none);
      },
    );

    test(
      'the nearest payment after the scan wins and one scan takes one',
      () async {
        final far = await payment(at: soon(20), upiId: 'demo.shop@okbank');
        final near = await payment(at: soon(5), upiId: 'demo.shop@okbank');
        await record(_qr());
        expect((await entry(near)).categorySource, CategorySource.scan);
        expect((await entry(far)).categorySource, CategorySource.none);
      },
    );

    test('wipe clears the scans', () async {
      await record(_qr());
      expect(await db.select(db.scanIntents).get(), hasLength(1));
      await engine.wipe();
      expect(await db.select(db.scanIntents).get(), isEmpty);
    });
  });

  group('late messages and retention', () {
    Future<void> storedScan(Duration age, {int? matched}) => db
        .into(db.scanIntents)
        .insert(
          ScanIntentsCompanion.insert(
            pa: 'demo.shop@okbank',
            mc: const Value('5411'),
            scannedAt: DateTime.now().toUtc().subtract(age),
            matchedTxnId: Value(matched),
          ),
        );

    test('a payment read 5 hours after the scan still matches', () async {
      final scanned = DateTime.now().toUtc().subtract(const Duration(hours: 5));
      final id = await payment(
        at: scanned.add(const Duration(minutes: 10)),
        upiId: 'demo.shop@okbank',
      );
      await storedScan(const Duration(hours: 5));
      await engine.reclassify();
      expect((await entry(id)).categorySource, CategorySource.scan);
    });

    test('a payment made long after the scan does not match', () async {
      final scanned = DateTime.now().toUtc().subtract(const Duration(hours: 5));
      final id = await payment(
        at: scanned.add(const Duration(hours: 3)),
        upiId: 'demo.shop@okbank',
      );
      await storedScan(const Duration(hours: 5));
      await engine.reclassify();
      expect((await entry(id)).categorySource, CategorySource.none);
    });

    test('recordScan only stores; the next reclassify matches', () async {
      final id = await payment(at: soon(2), upiId: 'demo.shop@okbank');
      await engine.recordScan(_qr());
      expect((await entry(id)).categorySource, CategorySource.none);
      expect(
        (await db.select(db.scanIntents).get()).single.matchedTxnId,
        isNull,
      );
      await engine.reclassify();
      expect((await entry(id)).categorySource, CategorySource.scan);
    });

    test('a matched scan keeps its payment after 3 hours', () async {
      final scanned = DateTime.now().toUtc().subtract(const Duration(hours: 3));
      final id = await payment(
        at: scanned.add(const Duration(minutes: 5)),
        upiId: 'demo.shop@okbank',
      );
      await storedScan(const Duration(hours: 3), matched: id);
      await engine.reclassify();
      expect((await entry(id)).categorySource, CategorySource.scan);
    });

    test('a match is dropped when its payment stops being spend', () async {
      final id = await payment(at: soon(2), upiId: 'demo.shop@okbank');
      await record(_qr());
      await engine.setTransfer(id, isTransfer: true);
      expect(
        (await db.select(db.scanIntents).get()).single.matchedTxnId,
        isNull,
      );
    });

    test('unmatched rows older than 90 days are deleted', () async {
      await storedScan(const Duration(days: 91));
      await storedScan(const Duration(days: 89));
      await engine.reclassify();
      expect(await db.select(db.scanIntents).get(), hasLength(1));
    });

    test('a matched row older than 90 days stays with its payment', () async {
      final scanned = DateTime.now().toUtc().subtract(const Duration(days: 91));
      final id = await payment(
        at: scanned.add(const Duration(minutes: 5)),
        upiId: 'demo.shop@okbank',
      );
      await db
          .into(db.scanIntents)
          .insert(
            ScanIntentsCompanion.insert(
              pa: 'demo.shop@okbank',
              pn: const Value('Demo Store'),
              mc: const Value('5411'),
              scannedAt: scanned,
              matchedTxnId: Value(id),
            ),
          );
      await engine.reclassify();
      final e = await entry(id);
      expect(await db.select(db.scanIntents).get(), hasLength(1));
      expect(e.categorySource, CategorySource.scan);
      expect(e.counterparty, 'Demo Store');
    });
  });

  group('matchScans', () {
    final t0 = DateTime.utc(2026, 12, 7, 10);
    ScanIntent scan(int id, DateTime at) =>
        ScanIntent(id: id, payeeAddress: 'a@b.c', scannedAt: at);
    ScanCandidate pay(int id, DateTime at) =>
        ScanCandidate(id: id, amount: const Paise(100), at: at, upiId: 'a@b.c');

    test('two scans each take one payment, oldest scan first', () {
      final m = matchScans(
        [scan(2, t0.add(const Duration(minutes: 1))), scan(1, t0)],
        [
          pay(10, t0.add(const Duration(minutes: 2))),
          pay(11, t0.add(const Duration(minutes: 3))),
        ],
      );
      expect(m, {1: 10, 2: 11});
    });

    test('a payment up to 60 s before the scan matches, 61 s does not', () {
      final scans = [scan(1, t0)];
      expect(
        matchScans(scans, [pay(10, t0.subtract(const Duration(seconds: 60)))]),
        {1: 10},
      );
      expect(
        matchScans(scans, [pay(10, t0.subtract(const Duration(seconds: 61)))]),
        isEmpty,
      );
    });

    test('a name under 3 characters never matches by prefix', () {
      ScanCandidate named(String n) => ScanCandidate(
        id: 10,
        amount: const Paise(100),
        at: t0.add(const Duration(minutes: 1)),
        counterparty: n,
      );
      ScanIntent scanNamed(String n) =>
          ScanIntent(id: 1, payeeAddress: 'a@b.c', payeeName: n, scannedAt: t0);
      expect(matchScans([scanNamed('Ab')], [named('Abhishek')]), isEmpty);
      expect(matchScans([scanNamed('Abhishek')], [named('Ab')]), isEmpty);
      expect(matchScans([scanNamed('Abh')], [named('Abhishek')]), {1: 10});
    });

    test('equal times go to the lower id', () {
      final m = matchScans(
        [scan(1, t0)],
        [
          pay(12, t0.add(const Duration(minutes: 2))),
          pay(11, t0.add(const Duration(minutes: 2))),
        ],
      );
      expect(m, {1: 11});
    });

    test('equal scan times go to the lower scan id', () {
      final m = matchScans(
        [scan(2, t0), scan(1, t0)],
        [pay(10, t0.add(const Duration(minutes: 2)))],
      );
      expect(m, {1: 10});
    });
  });
}
