import 'package:drift/native.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/parse/generic.dart';
import 'package:test/test.dart';

import 'history_archive.dart';
import 'support.dart';

/// Guesses from senders the bank list does not know, and the user's "not a
/// payment" decision.
void main() {
  late FincyEngine engine;
  final at = DateTime.utc(2026, 12, 5, 10);

  setUp(() async {
    engine = await FincyEngine.open(
      executor: NativeDatabase.memory(),
      parserBundleJson: bundleJson(),
      merchantsJson: merchantsJson(),
      shopWordsJson: shopWordsJson(),
      fingerprintKey: List<int>.generate(32, (i) => i),
    );
  });
  tearDown(() => engine.close());

  IncomingSms sms(String sender, String body, {DateTime? when, int? inboxId}) =>
      IncomingSms(
        sender: sender,
        body: RawText(body),
        receivedAt: when ?? at,
        inboxId: inboxId,
      );

  Future<List<LedgerEntry>> ledger() => engine.watchLedger().first;
  Future<MonthSummary> summary() => engine.monthSummary(2026, 12);

  group('generic payee', () {
    String? payee(String body) => readGeneric(
      body,
      bundle: loadBundle(),
      bank: 'k',
      receivedAt: at,
    )!.counterparty?.value;

    test('ends at a dot that starts the next sentence', () {
      expect(
        payee('Rs 50 debited from A/c XX1234 to JOHN DOE.Avl Bal Rs 100'),
        'JOHN DOE',
      );
      expect(
        payee('Rs 50 debited from A/c XX1234 to JOHN DOE.UPI Ref 1234'),
        'JOHN DOE',
      );
    });

    test('a batch id or a bank signature is never a payee', () {
      for (final phrase in ['Salary-SBI', 'BATCHID:1234']) {
        expect(payeeNameFrom(phrase), isNull, reason: phrase);
      }
      expect(payeeNameFrom('Youva Stores')?.value, 'Youva Stores');
    });

    test('a VPA with a dot is not a payee name', () {
      expect(payee('Rs 50 debited from A/c XX1234 to ravi.k@okaxis'), isNull);
    });
  });

  group('generic account mask', () {
    test('a bare consumer or policy number is not an account', () {
      expect(hasAccountMask('received payment for A/c No 1234567'), isFalse);
      expect(hasAccountMask('policy account no. 123456789 debited'), isFalse);
      expect(hasAccountMask('from A/c XX1234'), isTrue);
      expect(hasAccountMask('card ending 1234'), isTrue);
      expect(hasAccountMask('A/c no 123456'), isTrue);
    });

    test('a UPI id is read into its own field, not the payee', () {
      final vpa = readGeneric(
        'Rs 50 debited from A/c XX1234 to VPA Shop.One@YBL on 05-12-26',
        bundle: loadBundle(),
        bank: 'k',
        receivedAt: at,
      )!;
      expect(vpa.upiId?.value, 'shop.one@ybl');
      expect(vpa.counterparty, isNull);
      final id = readGeneric(
        'Rs 50 credited to A/c XX1234 from UPI ID a-b@okaxis',
        bundle: loadBundle(),
        bank: 'k',
        receivedAt: at,
      )!;
      expect(id.upiId?.value, 'a-b@okaxis');
      expect(id.counterparty, isNull);
      final named = readGeneric(
        'Rs 50 debited from A/c XX1234 to ACME STORE UPI ID acme@ybl',
        bundle: loadBundle(),
        bank: 'k',
        receivedAt: at,
      )!;
      expect(named.counterparty?.value, 'ACME STORE');
      expect(named.upiId?.value, 'acme@ybl');
      // A VPA with a shape UpiId rejects is dropped, not kept as a payee.
      final bad = readGeneric(
        'Rs 50 debited from A/c XX1234 to VPA x@1',
        bundle: loadBundle(),
        bank: 'k',
        receivedAt: at,
      )!;
      expect(bad.upiId, isNull);
      expect(bad.counterparty, isNull);
    });
  });

  group('a guess from an unlisted sender', () {
    final biller = sms(
      'AD-ZZBANK',
      'Rs 75.00 debited from A/c XX1111 to TEA STALL on 05-12-26. '
          'UPI Ref 400000000099',
    );

    test('waits in review, out of the totals, until looks-right', () async {
      await engine.ingest([biller]);
      var row = (await ledger()).single;
      expect(row.ledgerClass, LedgerClass.needsReview);
      expect(row.direction, Direction.debit);
      expect(row.unsure, isTrue);
      var month = await summary();
      expect((month.spend, month.income), (const Paise(0), const Paise(0)));
      expect((month.needsReview, month.unsure), (1, 1));
      // The count is the unsure list's rows: a held guess is unsure too.
      expect(
        (await ledger()).where((e) => e.showsUnsure),
        hasLength(month.unsure),
      );

      await engine.confirmLooksRight(row.id);
      row = (await ledger()).single;
      expect(row.ledgerClass, LedgerClass.spend);
      expect(row.unsure, isFalse);
      month = await summary();
      expect(
        (month.spend, month.needsReview, month.unsure),
        (const Paise(7500), 0, 0),
      );
    });

    test('a credit counts as income once confirmed', () async {
      await engine.ingest([
        sms('AD-ZZBANK', 'Rs 90.00 credited to A/c XX1111 from ASHA RAO'),
      ]);
      final row = (await ledger()).single;
      expect(row.ledgerClass, LedgerClass.needsReview);
      expect((await summary()).income, const Paise(0));
      await engine.confirmLooksRight(row.id);
      expect((await summary()).income, const Paise(9000));
    });

    test('a biller message and the bank text count the bank row only', () async {
      await engine.ingest([
        sms(
          'JD-CAMSPL',
          'Rs 5000.00 debited from A/c XX1234 towards SIP on 05-12-26',
        ),
        sms(
          'AD-HDFCBK',
          'Spent Rs.5000 On HDFC Bank Card 1234 At SIPCO On '
              '2026-12-05:15:15:00. Not You? To Block+Reissue Call 18002586161.',
        ),
      ]);
      final month = await summary();
      expect(month.spend, const Paise(500000));
      expect(month.needsReview, 1);
      expect(
        (await ledger()).where((e) => e.ledgerClass == LedgerClass.spend),
        hasLength(1),
      );
    });

    test('the bank text for the same payment promotes the row', () async {
      await engine.ingest([
        sms(
          'AD-ZZBANK',
          'Rs 106.00 debited from A/c XX2111 to RAVI KUMAR. '
              'UPI Ref 400000000001',
        ),
      ]);
      expect((await summary()).spend, const Paise(0));
      await engine.ingest([
        sms(
          'VMCANBNK',
          'Rs.106.00 paid thru A/C XX2111 on 05-12-26 15:36:02 to RAVI KUMAR, '
              'UPI Ref 400000000001. If not done, SMS BLOCKUPI to 9000000000.'
              '-Canara Bank',
        ),
      ]);
      final rows = await ledger();
      expect(rows, hasLength(1));
      expect(rows.single.ledgerClass, LedgerClass.spend);
      expect(rows.single.unsure, isFalse);
      expect((await summary()).spend, const Paise(10600));
    });

    test('a held guess never pairs as a transfer', () async {
      await engine.ingest([
        sms('AD-ZZBANK', 'Rs 500.00 debited from A/c XX1111 to TEA STALL'),
        sms('AD-HDFCBK', 'Rs 500.00 credited to A/c XX2222 from ASHA RAO'),
      ]);
      final rows = await ledger();
      final credit = rows.firstWhere((e) => e.direction == Direction.credit);
      final held = rows.firstWhere((e) => e.direction == Direction.debit);
      expect(credit.ledgerClass, LedgerClass.income);
      expect(credit.transfer, isNull);
      expect(held.ledgerClass, LedgerClass.needsReview);
      expect(held.transfer, isNull);
      expect((await summary()).income, const Paise(50000));
    });

    test('an excluded row never pairs as a transfer', () async {
      await engine.ingest([
        sms('AD-HDFCBK', 'Rs 500.00 debited from A/c XX1111 towards ASHA'),
        sms('AD-HDFCBK', 'Rs 500.00 credited to A/c XX2222 from ASHA RAO'),
      ]);
      expect((await ledger()).every((e) => e.transfer != null), isTrue);
      final debit = (await ledger()).firstWhere(
        (e) => e.direction == Direction.debit,
      );
      await engine.setExcluded(debit.id, excluded: true);
      final credit = (await ledger()).firstWhere(
        (e) => e.direction == Direction.credit,
      );
      expect(credit.transfer, isNull);
      expect(credit.ledgerClass, LedgerClass.income);
    });

    test('a known bank generic read still counts, unsure', () async {
      await engine.ingest([
        sms('AD-HDFCBK', 'Rs 75.00 debited from A/c XX1111 towards ODDITY'),
      ]);
      final row = (await ledger()).single;
      expect(row.ledgerClass, LedgerClass.spend);
      expect(row.unsure, isTrue);
    });

    test('a money text with no account mask is not read', () async {
      await engine.ingest([
        sms('VM-BESCOM', 'received payment of Rs.1,234 for A/c No 1234567'),
      ]);
      expect(await ledger(), isEmpty);
      expect(await engine.unreadSenderCount(), 0);
    });

    test(
      'the unread-sender counter counts a read guess, also on rescan',
      () async {
        await engine.ingest([biller]);
        expect(await engine.unreadSenderCount(), 1);
        final archive = FakeArchive([
          (
            id: 1,
            sms: sms(
              'AD-NEWBNK',
              'Rs 12.00 debited from A/c XX2222 to SHOP',
              inboxId: 1,
            ),
          ),
        ]);
        await engine.rescan(archive).drain<void>();
        expect(await engine.unreadSenderCount(), 2);
        await engine.rescan(archive).drain<void>();
        expect(await engine.unreadSenderCount(), 2);
      },
    );
  });

  group('not a payment', () {
    final debit = sms(
      'AD-HDFCBK',
      'Rs 75.00 debited from A/c XX1111 towards ODDITY',
    );

    test('takes the row out of spend, review and unsure, and undoes', () async {
      await engine.ingest([debit]);
      final id = (await ledger()).single.id;
      expect((await summary()).spend, const Paise(7500));

      await engine.setExcluded(id, excluded: true);
      var row = (await ledger()).single;
      expect(row.excluded, isTrue);
      expect(row.ledgerClass, LedgerClass.needsReview);
      expect(row.unsure, isFalse);
      var month = await summary();
      expect(
        (month.spend, month.needsReview, month.unsure),
        (const Paise(0), 0, 0),
      );

      // It survives a later import and a reclassify.
      await engine.ingest([
        sms('AD-HDFCBK', 'Rs 10.00 debited from A/c XX1111 towards ELSE'),
      ]);
      await engine.reclassify();
      expect((await ledger()).firstWhere((e) => e.id == id).excluded, isTrue);

      await engine.setExcluded(id, excluded: false);
      row = (await ledger()).firstWhere((e) => e.id == id);
      expect(row.excluded, isFalse);
      expect(row.ledgerClass, LedgerClass.spend);
      expect(row.unsure, isTrue);
      month = await summary();
      expect(month.spend, const Paise(8500));
    });

    test('beats a transfer decision; undoing it twice is fine', () async {
      await engine.ingest([debit]);
      final id = (await ledger()).single.id;
      await engine.setTransfer(id, isTransfer: true);
      await engine.setExcluded(id, excluded: true);
      expect((await ledger()).single.ledgerClass, LedgerClass.needsReview);
      await engine.setExcluded(id, excluded: false);
      await engine.setExcluded(id, excluded: false);
      expect((await ledger()).single.ledgerClass, LedgerClass.transfer);
    });

    test('a category can be set on a row with no payee', () async {
      await engine.ingest([
        sms('AD-HDFCBK', 'Rs 75.00 debited from A/c XX1111 on 05-12-26'),
      ]);
      final row = (await ledger()).single;
      expect(row.counterparty, isNull);
      expect(row.upiId, isNull);
      await engine.setCategory(row.id, 'health');
      final fixed = (await ledger()).single;
      expect(fixed.category, 'health');
      expect(fixed.categorySource, CategorySource.userTxn);
    });
  });

  test('the detailed SMS gives a companion row its own time', () async {
    final detailedAt = DateTime.utc(2026, 2, 21, 13, 36, 2);
    await engine.ingest([
      sms(
        'VM-CANBNK',
        'An amount of INR 106.00 has been DEBITED to your account XXX111 on '
            '21/02/2026. Total Avail.bal INR 2,703.13.. Dial 1930 to report cyber '
            'fraud- Canara Bank',
        when: detailedAt.add(const Duration(minutes: 3)),
      ),
      sms(
        'VMCANBNK',
        'Rs.106.00 paid thru A/C XX2111 on 21-2-26 19:06:02 to RAVI KUMAR, '
            'UPI Ref 400000000001. If not done, SMS BLOCKUPI to 9000000000.'
            '-Canara Bank',
        when: detailedAt,
      ),
    ]);
    final row = (await ledger()).single;
    expect(row.occurredAt, detailedAt);
    expect(row.counterparty, 'RAVI KUMAR');
  });

  test('the two messages of an own-account transfer still pair', () async {
    await engine.ingest([
      sms(
        'VM-CUBLTD',
        'Own transfer note from City Union: your a/c no. XXXXXXXXXXX4411 is '
            'debited for Rs.111.00 and credited to a/c no. XXXXXXXXXXX9922 '
            '(UPI Ref no 700000000101)',
      ),
      sms(
        'VM-CUBLTD',
        'Own transfer note from City Union: your a/c no. XXXXXXXXXXX9922 is '
            'credited for Rs.111.00 and debited from a/c no. XXXXXXXXXXX4411 '
            '(UPI Ref no 700000000101)',
      ),
    ]);
    final rows = await ledger();
    expect(rows.map((r) => r.direction), {Direction.debit, Direction.credit});
    expect(rows.map((r) => r.ledgerClass), everyElement(LedgerClass.transfer));
    expect((await summary()).spend, const Paise(0));
    expect((await summary()).income, const Paise(0));
  });

  group('a generic reading counts only when clear (#166)', () {
    Future<LedgerEntry> only(String body) async {
      await engine.ingest([sms('AD-KOTAKB', body)]);
      return (await ledger()).single;
    }

    test('one direction, an account and a payee: counts', () async {
      final row = await only('Rs 300.00 debited from A/c XX7777 to RAVI KUMAR');
      expect(row.ledgerClass, LedgerClass.spend);
      expect(row.unsure, isTrue);
      expect((await summary()).spend, const Paise(30000));
    });

    test('an account and a reference, no payee: counts', () async {
      final row = await only(
        'Rs 300.00 debited from A/c XX7777. UPI Ref 634512345678',
      );
      expect(row.ledgerClass, LedgerClass.spend);
    });

    test('no account: held in review', () async {
      final row = await only('Rs 300.00 paid to RAVI KUMAR via UPI');
      expect(row.ledgerClass, LedgerClass.needsReview);
      expect(row.unsure, isTrue);
      expect((await summary()).spend, const Paise(0));
      expect((await summary()).needsReview, 1);
    });

    test('no payee and no reference: held in review', () async {
      final row = await only('Rs 300.00 debited from your A/c XX7777');
      expect(row.ledgerClass, LedgerClass.needsReview);
    });

    test('both directions: held in review', () async {
      final row = await only(
        'Rs 300.00: A/c XX7777 debited, A/c XX8888 credited',
      );
      expect(row.direction, Direction.unknown);
      expect(row.ledgerClass, LedgerClass.needsReview);
    });

    test('counts once the user says it looks right', () async {
      final row = await only('Rs 300.00 debited from your A/c XX7777');
      await engine.confirmLooksRight(row.id);
      await engine.reclassify();
      expect((await ledger()).single.ledgerClass, LedgerClass.spend);
      expect((await summary()).spend, const Paise(30000));
    });

    test('a row an older bundle counted is held on reclassify', () async {
      final row = await only('Rs 300.00 debited from your A/c XX7777');
      await engine.database.customStatement(
        "UPDATE transactions SET ledger_class = 'spend' WHERE id = ${row.id}",
      );
      await engine.reclassify();
      expect((await ledger()).single.ledgerClass, LedgerClass.needsReview);
    });

    test('a row the user already decided keeps counting', () async {
      final row = await only('Rs 300.00 debited from your A/c XX7777');
      await engine.database.customStatement(
        "UPDATE transactions SET ledger_class = 'spend' WHERE id = ${row.id}",
      );
      await engine.setCategory(row.id, 'food');
      await engine.reclassify();
      expect((await ledger()).single.ledgerClass, LedgerClass.spend);
    });

    test('a template alert on another channel makes it count', () async {
      await engine.ingest([
        sms('AD-HDFCBK', 'Rs 300.00 paid to RAVI KUMAR via UPI'),
      ]);
      expect((await ledger()).single.ledgerClass, LedgerClass.needsReview);
      await engine.ingestNotifications([
        notificationOf(
          title: 'Paid ₹300 to RAVI KUMAR',
          text: 'Payment successful',
          at: at.add(const Duration(minutes: 1)),
        ),
      ]);
      expect((await ledger()).single.ledgerClass, LedgerClass.spend);
    });
  });
}
