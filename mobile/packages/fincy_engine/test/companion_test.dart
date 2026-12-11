import 'package:drift/native.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:test/test.dart';

import 'history_archive.dart';
import 'support.dart';

void main() {
  final key = List<int>.generate(32, (i) => i);
  late FincyEngine engine;

  setUp(() async {
    engine = await FincyEngine.open(
      executor: NativeDatabase.memory(),
      parserBundleJson: bundleJson(),
      merchantsJson: merchantsJson(),
      shopWordsJson: shopWordsJson(),
      fingerprintKey: key,
    );
  });

  tearDown(() => engine.close());

  // The detailed SMS states 21-2-26 19:06:02 IST = 13:36:02Z.
  final detailedAt = DateTime.utc(2026, 2, 21, 13, 36, 2);

  IncomingSms detailed({int? inboxId, DateTime? at, String ref = '1'}) =>
      IncomingSms(
        sender: 'VMCANBNK',
        body: RawText(
          'Rs.106.00 paid thru A/C XX2111 on 21-2-26 19:06:02 to RAVI KUMAR, '
          'UPI Ref 40000000000$ref. If not done, SMS BLOCKUPI to 9000000000.'
          '-Canara Bank',
        ),
        receivedAt: at ?? detailedAt,
        inboxId: inboxId,
      );

  IncomingSms companion({int? inboxId, required DateTime at}) => IncomingSms(
    sender: 'VM-CANBNK',
    body: RawText(
      'An amount of INR 106.00 has been DEBITED to your account XXX111 on '
      '21/02/2026. Total Avail.bal INR 2,703.13.. Dial 1930 to report cyber '
      'fraud- Canara Bank',
    ),
    receivedAt: at,
    inboxId: inboxId,
  );

  Future<List<LedgerEntry>> ledger() => engine.watchLedger().first;

  test('sameAccount matches suffixes of at least 3 digits', () {
    expect(sameAccount('111', '2111'), isTrue);
    expect(sameAccount('2111', '111'), isTrue);
    expect(sameAccount('2111', '2111'), isTrue);
    expect(sameAccount('11', '2111'), isFalse);
    expect(sameAccount('111', '3111'), isTrue);
    expect(sameAccount('773', '2111'), isFalse);
    expect(sameAccount(null, '2111'), isFalse);
    expect(sameAccount('2111', null), isFalse);
    expect(sameAccount('ab1', 'ab1'), isFalse);
  });

  test('a companion SMS after the detailed one adds no transaction', () async {
    await engine.ingest([detailed()]);
    final report = await engine.ingest([
      companion(at: detailedAt.add(const Duration(seconds: 30))),
    ]);
    expect(report.parsed, 1);
    final rows = await ledger();
    expect(rows, hasLength(1));
    expect(rows.single.counterparty, 'RAVI KUMAR');
    expect(rows.single.accountLast4, '2111');
  });

  test('a detailed SMS after the companion one fills in the facts', () async {
    await engine.ingest([
      companion(at: detailedAt.subtract(const Duration(seconds: 20))),
      detailed(),
    ]);
    final rows = await ledger();
    expect(rows, hasLength(1));
    expect(rows.single.counterparty, 'RAVI KUMAR');
    expect(rows.single.accountLast4, '2111');
    expect(rows.single.method, PaymentMethod.upi);
    final ref = await engine.database
        .customSelect('SELECT reference FROM transactions')
        .getSingle();
    expect(ref.read<String>('reference'), '400000000001');
  });

  test('companions 11 minutes apart stay two payments', () async {
    await engine.ingest([
      detailed(),
      companion(at: detailedAt.add(const Duration(minutes: 11))),
    ]);
    expect(await ledger(), hasLength(2));
  });

  test(
    'two detailed SMS with the same amount never merge on time alone',
    () async {
      await engine.ingest([
        detailed(),
        detailed(at: detailedAt.add(const Duration(minutes: 1)), ref: '2'),
      ]);
      expect(await ledger(), hasLength(2));
    },
  );

  test('two companions with the same amount stay two payments', () async {
    await engine.ingest([
      companion(at: detailedAt),
      companion(at: detailedAt.add(const Duration(minutes: 5))),
    ]);
    expect(await ledger(), hasLength(2));
  });

  test(
    'a second companion after a merged pair stays its own payment',
    () async {
      await engine.ingest([
        detailed(),
        companion(at: detailedAt.add(const Duration(seconds: 30))),
        companion(at: detailedAt.add(const Duration(minutes: 5))),
      ]);
      expect(await ledger(), hasLength(2));
    },
  );

  test('a companion for another account stays its own payment', () async {
    final other = IncomingSms(
      sender: 'VM-CANBNK',
      body: RawText(
        'An amount of INR 106.00 has been DEBITED to your account XXX999 on '
        '21/02/2026. Total Avail.bal INR 2,703.13.. Dial 1930 to report '
        'cyber fraud- Canara Bank',
      ),
      receivedAt: detailedAt.add(const Duration(seconds: 30)),
    );
    await engine.ingest([detailed(), other]);
    expect(await ledger(), hasLength(2));
  });

  test('backfill newest first merges a pair split across pages', () async {
    final archive = FakeArchive([
      (id: 1, sms: detailed(inboxId: 1)),
      (
        id: 2,
        sms: companion(
          inboxId: 2,
          at: detailedAt.add(const Duration(seconds: 30)),
        ),
      ),
    ]);
    await engine.backfill(archive, pageLimit: 1).drain<void>();
    final rows = await ledger();
    expect(rows, hasLength(1));
    expect(rows.single.counterparty, 'RAVI KUMAR');
    expect(rows.single.accountLast4, '2111');
  });

  test(
    'a verb-bearing message from an unknown sender counts once per code',
    () async {
      IncomingSms from(String body) => IncomingSms(
        sender: 'AD-ZZBANK',
        body: RawText(body),
        receivedAt: DateTime.utc(2026, 12, 5, 10),
      );
      await engine.ingest([
        from('Rs 75.00 debited from A/c XX1234 towards your loan'),
        from('Rs 80.00 debited from A/c XX1234 towards your fee'),
        from('Hello there, no money here'),
      ]);
      expect(await engine.unreadSenderCount(), 1);
      final stat = await engine.database
          .customSelect(
            "SELECT count FROM ingest_stats WHERE kind = 'unread:ZZBANK'",
          )
          .getSingle();
      expect(stat.read<int>('count'), 2);
    },
  );

  test('seenBankIds lists banks found in the inbox', () async {
    final fixtures = loadFixtures();
    IncomingSms of(String name) =>
        smsFromFixture(fixtures.firstWhere((f) => f['name'] == name));
    await engine.ingest([of('hdfc_upi_sent'), of('canara_upi_paid')]);
    await engine.ingest([
      IncomingSms(
        sender: 'JD620016',
        body: RawText('hello'),
        receivedAt: DateTime.utc(2026, 12, 5),
      ),
    ]);
    expect(await engine.seenBankIds(), {'hdfc', 'canara'});
  });
}
